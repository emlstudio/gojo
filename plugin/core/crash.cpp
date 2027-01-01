#include "crash.h"

#include "system.h"

#include <setjmp.h>
#include <signal.h>
#include <unistd.h>

#include <algorithm>
#include <cstdarg>
#include <cstdio>
#include <cstring>

namespace {

struct Range {
    uintptr_t start = 0, end = 0;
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
    if (!guard || !on_main_thread()) {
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

// --- Its traps

static uintptr_t stack_start = 0;  // where the main thread's stack is full; a handler can't ask for it

// Whether the address is just past the end of the main thread's stack.
static bool stack_is_full(uintptr_t address) { return address < stack_start + 65536 && address + (16 << 20) > stack_start; }

// Where the main thread goes on after on_signal.
[[noreturn]] static void go_back() { _longjmp(guard->back, 1); }

static void on_signal(int number, siginfo_t *info, void *context) {
    if (on_main_thread() && guard) {
        uintptr_t at = interrupted_at(context);
        bool ours = std::any_of(std::begin(code), std::end(code), [&](const Range &r) { return at >= r.start && at < r.end; });
        bool trap = number == SIGTRAP || number == SIGILL;
        bool endless = !trap && stack_is_full(uintptr_t(info->si_addr));
        if (ours && (trap || endless)) {
            guard->endless = endless;
            // Returning to there, rather than jumping, has the system put its own things right. That way
            // run_safely needn't save them, which would take longer than most calls.
            // With a full stack there is no room left at its end; the stack is much longer than this.
            go_on_at(context, &go_back, endless ? uintptr_t(guard) - 65536 : 0);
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
    stack_start = main_stack_start();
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

void watch_library(const void *inside) {
    Range found;
    if (!find_code(inside, found.start, found.end)) {
        return;
    }
    replace_call(inside, "write", reinterpret_cast<void *>(&heard_write));
    replace_call(inside, "KGEN_CompilerRT_fprintf", reinterpret_cast<void *>(&heard_fprintf));
    for (Range &range : code) {
        if (!range.end) {
            range = found;
            break;
        }
    }
}

void forget_library(const void *inside) {
    for (Range &range : code) {
        if (uintptr_t(inside) >= range.start && uintptr_t(inside) < range.end) {
            range = {};
        }
    }
}

bool run_safely(void (*f)(void *), void *data, std::string &said) {
    if (!on_main_thread()) {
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

NotSafely::NotSafely() : before(on_main_thread() ? guard : nullptr) {
    if (on_main_thread()) {
        guard = nullptr;
    }
}

NotSafely::~NotSafely() {
    if (on_main_thread()) {
        guard = static_cast<Guard *>(before);
    }
}
