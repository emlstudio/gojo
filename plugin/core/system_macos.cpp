#ifdef __APPLE__
#include "system.h"

#include <dlfcn.h>
#include <libproc.h>
#include <mach-o/loader.h>
#include <mach-o/nlist.h>
#include <mach/mach.h>
#include <pthread.h>
#include <signal.h>
#include <sys/ucontext.h>

#include <cstring>

bool on_main_thread() { return pthread_main_np(); }

std::string program_of(int process) {
    char path[PROC_PIDPATHINFO_MAXSIZE] = "";
    return process > 0 && proc_pidpath(process, path, sizeof path) > 0 ? path : "";
}

// For any Apple Silicon Mac: without these, an exported game may need this Mac's processor and macOS.
std::vector<std::string> compiler_options() {
    return { "--target-triple", "arm64-apple-macosx13.0.0", "--target-cpu", "apple-m1", "-Xlinker", "-undefined", "-Xlinker", "dynamic_lookup" };
}

void share_functions(const void *) {}  // they always can, with dynamic_lookup

static const mach_header_64 *header_of(const void *inside) {
    Dl_info info{};
    return dladdr(inside, &info) ? static_cast<const mach_header_64 *>(info.dli_fbase) : nullptr;
}

bool find_code(const void *inside, uintptr_t &start, uintptr_t &end) {
    const mach_header_64 *header = header_of(inside);
    if (!header) {
        return false;
    }
    auto *command = reinterpret_cast<const load_command *>(header + 1);
    for (uint32_t i = 0; i < header->ncmds; i++) {
        auto *segment = reinterpret_cast<const segment_command_64 *>(command);
        if (command->cmd == LC_SEGMENT_64 && strcmp(segment->segname, SEG_TEXT) == 0) {
            start = uintptr_t(header);
            end = start + segment->vmsize;
            return true;
        }
        command = reinterpret_cast<const load_command *>(reinterpret_cast<const char *>(command) + command->cmdsize);
    }
    return false;
}

static void replace(const section_64 &section, uintptr_t slide, size_t index, void *with) {
    void **slot = reinterpret_cast<void **>(section.addr + slide) + index;
    if (strncmp(section.segname, "__DATA_CONST", 16) == 0) {
        vm_protect(mach_task_self(), vm_address_t(slot), sizeof(void *), false, VM_PROT_READ | VM_PROT_WRITE | VM_PROT_COPY);
    }
    *slot = with;
}

void replace_call(const void *inside, const char *wanted, void *with) {
    const mach_header_64 *header = header_of(inside);
    if (!header) {
        return;
    }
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
            if (name[0] == '_' && strcmp(name + 1, wanted) == 0) {
                replace(*section, slide, i, with);
            }
        }
    }
}

uintptr_t main_stack_start() { return uintptr_t(pthread_get_stackaddr_np(pthread_self())) - pthread_get_stacksize_np(pthread_self()); }

uintptr_t interrupted_at(const void *context) { return uintptr_t(static_cast<const ucontext_t *>(context)->uc_mcontext->__ss.__pc); }

void go_on_at(void *context, void (*function)(), uintptr_t stack) {
    auto &state = static_cast<ucontext_t *>(context)->uc_mcontext->__ss;
    if (stack) {
        arm_thread_state64_set_sp(state, stack & ~uintptr_t(15));
    }
    arm_thread_state64_set_pc_fptr(state, function);
}
#endif
