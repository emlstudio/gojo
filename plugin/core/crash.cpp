#include "crash.h"

#include <dlfcn.h>
#include <mach-o/loader.h>
#include <mach-o/nlist.h>
#include <mach/mach.h>
#include <pthread.h>
#include <setjmp.h>
#include <signal.h>
#include <sys/ucontext.h>
#include <unistd.h>

#include <algorithm>
#include <cstdarg>
#include <cstdio>
#include <cstring>
#include <vector>

namespace {

struct Range {
    const void *header;
    uintptr_t start, end;
};

struct Guard {
    jmp_buf back;
    Guard *before;
    bool endless;
};

}  // namespace

static const int SIGNALS[] = { SIGTRAP, SIGILL, SIGSEGV, SIGBUS };
static struct sigaction before_ours[NSIG];
static Range code[16];  // of the open libraries; fixed, because a signal handler reads it
static Guard *guard = nullptr;
static char last_said[4096];
static size_t said_length = 0;

// --- What the library writes

static void hear(const char *text, size_t length) {
    if (!guard || !pthread_main_np()) {
        return;
    }
    if (length >= sizeof(last_said) - said_length) {  // only the newest matters
        said_length = 0;
    }
    length = std::min(length, sizeof(last_said) - 1);
    memcpy(last_said + said_length, text, length);
    said_length += length;
}

static ssize_t heard_write(int file, const void *text, size_t length) {
    hear(static_cast<const char *>(text), length);
    return write(file, text, length);
}

static int heard_fprintf(FILE *file, const char *format, ...) {
    va_list arguments, again;
    va_start(arguments, format);
    va_copy(again, arguments);
    char text[2048];
    int length = vsnprintf(text, sizeof(text), format, again);
    va_end(again);
    hear(text, size_t(std::clamp(length, 0, int(sizeof(text)) - 1)));
    int result = vfprintf(file, format, arguments);
    va_end(arguments);
    return result;
}

static void replace(const section_64 &section, uintptr_t slide, size_t index, void *with) {
    void **slot = reinterpret_cast<void **>(section.addr + slide) + index;
    if (strncmp(section.segname, "__DATA_CONST", 16) == 0) {
        vm_protect(mach_task_self(), vm_address_t(slot), sizeof(void *), false, VM_PROT_READ | VM_PROT_WRITE | VM_PROT_COPY);
    }
    *slot = with;
}

// Has the library call these instead of the functions it was linked with.
static void listen(const mach_header_64 *header) {
    const symtab_command *symbols = nullptr;
    const dysymtab_command *dynamic = nullptr;
    uintptr_t slide = 0, linkedit = 0;  // which may be 0, as a distance
    std::vector<const section_64 *> sections;
    auto *command = reinterpret_cast<const load_command *>(header + 1);
    for (uint32_t i = 0; i < header->ncmds; i++) {
        if (command->cmd == LC_SEGMENT_64) {
            auto *segment = reinterpret_cast<const segment_command_64 *>(command);
            if (strcmp(segment->segname, SEG_TEXT) == 0) {
                slide = uintptr_t(header) - segment->vmaddr;
            } else if (strcmp(segment->segname, SEG_LINKEDIT) == 0) {
                linkedit = segment->vmaddr - segment->fileoff;
            }
            auto *section = reinterpret_cast<const section_64 *>(segment + 1);
            for (uint32_t j = 0; j < segment->nsects; j++) {
                uint32_t type = section[j].flags & SECTION_TYPE;
                if (type == S_LAZY_SYMBOL_POINTERS || type == S_NON_LAZY_SYMBOL_POINTERS) {
                    sections.push_back(&section[j]);
                }
            }
        } else if (command->cmd == LC_SYMTAB) {
            symbols = reinterpret_cast<const symtab_command *>(command);
        } else if (command->cmd == LC_DYSYMTAB) {
            dynamic = reinterpret_cast<const dysymtab_command *>(command);
        }
        command = reinterpret_cast<const load_command *>(reinterpret_cast<const char *>(command) + command->cmdsize);
    }
    if (!symbols || !dynamic) {
        return;
    }
    auto *names = reinterpret_cast<const char *>(linkedit + slide + symbols->stroff);
    auto *table = reinterpret_cast<const nlist_64 *>(linkedit + slide + symbols->symoff);
    auto *indirect = reinterpret_cast<const uint32_t *>(linkedit + slide + dynamic->indirectsymoff);
    for (const section_64 *section : sections) {
        for (size_t i = 0; i < section->size / sizeof(void *); i++) {
            uint32_t symbol = indirect[section->reserved1 + i];
            if (symbol & (INDIRECT_SYMBOL_LOCAL | INDIRECT_SYMBOL_ABS)) {
                continue;
            }
            const char *name = names + table[symbol].n_un.n_strx;
            if (strcmp(name, "_write") == 0) {
                replace(*section, slide, i, reinterpret_cast<void *>(&heard_write));
            } else if (strcmp(name, "_KGEN_CompilerRT_fprintf") == 0) {
                replace(*section, slide, i, reinterpret_cast<void *>(&heard_fprintf));
            }
        }
    }
}

// --- Its traps

// Whether the address is just past the end of the main thread's stack.
static bool stack_is_full(uintptr_t address) {
    uintptr_t top = uintptr_t(pthread_get_stackaddr_np(pthread_self())), size = pthread_get_stacksize_np(pthread_self());
    return address < top - size + 65536 && address > top - size - (16 << 20);
}

// Where the main thread goes on after on_signal.
[[noreturn]] static void go_back() { _longjmp(guard->back, 1); }

static void on_signal(int number, siginfo_t *info, void *context) {
    if (pthread_main_np() && guard) {
        uintptr_t at = uintptr_t(static_cast<ucontext_t *>(context)->uc_mcontext->__ss.__pc);
        bool ours = std::any_of(std::begin(code), std::end(code), [&](const Range &r) { return at >= r.start && at < r.end; });
        bool trap = number == SIGTRAP || number == SIGILL;
        bool endless = !trap && stack_is_full(uintptr_t(info->si_addr));
        if (ours && (trap || endless)) {
            guard->endless = endless;
            // Returning to there, rather than jumping, has the system put its own things right. That way
            // run_safely needn't save them, which would take longer than most calls.
            auto &state = static_cast<ucontext_t *>(context)->uc_mcontext->__ss;
            if (endless) {  // there is no room left at the end; the stack is much longer than this
                arm_thread_state64_set_sp(state, (uintptr_t(guard) - 65536) & ~uintptr_t(15));
            }
            arm_thread_state64_set_pc_fptr(state, &go_back);
            return;
        }
    }
    sigaction(number, &before_ours[number], nullptr);  // it happens again, and then as without Gojo
}

static void catch_signals() {
    static bool done = false;
    if (done) {
        return;
    }
    done = true;
    stack_t now{};
    sigaltstack(nullptr, &now);
    if (now.ss_flags & SS_DISABLE) {  // a full stack has no room for the handler
        static char room[65536];
        stack_t ours{};
        ours.ss_sp = room;
        ours.ss_size = sizeof(room);
        sigaltstack(&ours, nullptr);
    }
    struct sigaction action{};
    action.sa_sigaction = on_signal;
    action.sa_flags = SA_SIGINFO | SA_ONSTACK;
    sigemptyset(&action.sa_mask);
    for (int number : SIGNALS) {
        sigaction(number, &action, &before_ours[number]);
    }
}

static const mach_header_64 *header_of(const void *inside) {
    Dl_info info{};
    return dladdr(inside, &info) ? static_cast<const mach_header_64 *>(info.dli_fbase) : nullptr;
}

void watch_library(const void *inside) {
    const mach_header_64 *header = header_of(inside);
    if (!header) {
        return;
    }
    listen(header);
    auto *command = reinterpret_cast<const load_command *>(header + 1);
    for (uint32_t i = 0; i < header->ncmds; i++) {
        auto *segment = reinterpret_cast<const segment_command_64 *>(command);
        if (command->cmd == LC_SEGMENT_64 && strcmp(segment->segname, SEG_TEXT) == 0) {
            for (Range &range : code) {
                if (!range.header) {
                    range = { header, uintptr_t(header), uintptr_t(header) + segment->vmsize };
                    break;
                }
            }
        }
        command = reinterpret_cast<const load_command *>(reinterpret_cast<const char *>(command) + command->cmdsize);
    }
}

void forget_library(const void *inside) {
    const mach_header_64 *header = header_of(inside);
    for (Range &range : code) {
        if (header && range.header == header) {
            range = {};
        }
    }
}

bool run_safely(void (*f)(void *), void *data, std::string &said) {
    if (!pthread_main_np()) {
        f(data);
        return true;
    }
    catch_signals();
    Guard here;
    here.before = guard;
    here.endless = false;
    said_length = 0;
    if (_setjmp(here.back) == 0) {
        guard = &here;
        f(data);
        guard = here.before;
        return true;
    }
    guard = here.before;
    said = here.endless ? "ABORT: a method that calls itself without end" : std::string(last_said, said_length);
    return false;
}

NotSafely::NotSafely() : before(pthread_main_np() ? guard : nullptr) {
    if (pthread_main_np()) {
        guard = nullptr;
    }
}

NotSafely::~NotSafely() {
    if (pthread_main_np()) {
        guard = static_cast<Guard *>(before);
    }
}
