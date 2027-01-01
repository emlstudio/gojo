#include "debugger.h"

#include "gojo_abi.h"
#include "language.h"
#include "values.h"

#include <godot_cpp/classes/engine.hpp>
#include <godot_cpp/classes/engine_debugger.hpp>

#include <pthread.h>

#include <cstring>
#include <deque>
#include <memory>
#include <unordered_map>

using namespace godot;

namespace gojo {

// Asking Godot about a breakpoint is slow for something that happens on every line, so each line asks
// only once per frame.
struct File {
    uint32_t asked = 0;  // when `path` was made and `ask` filled
    StringName path;
    int64_t last = 0;  // the last line that has asked
    std::unique_ptr<uint8_t[]> ask{ new uint8_t[GOJO_MOST_LINES] };
};
struct Entered : GojoHere {
    File *file;
    const char *name;
    int64_t name_length;
    const void *script;
};
static std::unordered_map<const void *, File> files;  // by the address of the path in the library
static std::deque<Entered> entered;  // which doesn't move them
static uint32_t now = 1;
static bool debugging = false;  // as of when Godot last called a script
static bool stepping = false;
static const uint8_t never[GOJO_MOST_LINES] = {};

static const uint8_t *always() {
    static const auto *all = static_cast<const uint8_t *>(memset(new uint8_t[GOJO_MOST_LINES], 1, GOJO_MOST_LINES));
    return all;
}

void forget_breakpoints() { now++; }

// Set while the game is stopped at a mistake. Only pointers, because Godot isn't there yet when this loads.
static const String *mistake = nullptr;
static const RunningMethod *mistaken = nullptr;
static bool only_mistaken = false;  // without breakpoints nothing else is known

static std::vector<std::pair<String, Variant>> variables;  // empty unless the game is stopped

const std::vector<std::pair<String, Variant>> &running_variables() { return variables; }

int running_methods() { return only_mistaken ? 1 : int(entered.size()); }

RunningMethod running_method(int level) {
    if (level < 0 || level >= running_methods()) {
        return {};
    }
    if (only_mistaken) {
        return *mistaken;
    }
    const Entered &e = entered[entered.size() - 1 - size_t(level)];
    return { e.file->path, String::utf8(e.name, int(e.name_length)), int(e.line), e.script ? GojoInstance::running_with(e.script) : nullptr };
}

void methods_ended(int count) {
    while (int(entered.size()) > count) {
        entered.pop_back();
        EngineDebugger *debugger = EngineDebugger::get_singleton();
        if (stepping && debugger->get_depth() >= 0) {
            debugger->set_depth(debugger->get_depth() - 1);
        }
    }
}

String reason_to_stop() { return mistake ? *mistake : String("Breakpoint"); }

// Breakpoints may have changed while the game was stopped, and the next lines may be for stepping.
static void go_on();

void stop_at_mistake(const RunningMethod &where, const String &message) {
    EngineDebugger *debugger = EngineDebugger::get_singleton();
    if (Engine::get_singleton()->is_editor_hint() || !debugger->is_active()) {
        return;
    }
    mistake = &message;
    mistaken = &where;
    only_mistaken = entered.empty() || entered.back().file->path != StringName(where.path);
    debugger->script_debug(GojoLanguage::get(), true, true);
    mistake = nullptr;
    mistaken = nullptr;
    only_mistaken = false;
    go_on();
}

static void ask_again(File &file) {
    if (file.asked != now) {
        memset(file.ask.get(), 1, size_t(file.asked ? file.last + 1 : GOJO_MOST_LINES));
        file.asked = now;
        file.last = 0;
    }
}

static File &file_at(const char *path, int64_t length) {
    File &file = files[path];
    if (file.asked != now) {  // another library may have another path here
        file.path = "res://" + String::utf8(path, int(length));
        ask_again(file);
    }
    return file;
}

static void go_on() {
    forget_breakpoints();
    stepping = EngineDebugger::get_singleton()->get_lines_left() > 0;
    for (Entered &e : entered) {
        ask_again(*e.file);
        e.ask = stepping ? always() : e.file->ask.get();
    }
}

}  // namespace gojo

using namespace gojo;

// Godot's debugger only knows the main thread's methods here.
GojoHere *gojo_host_enter(const char *path, int64_t path_length, const char *name, int64_t name_length, const void *script) {
    bool main = pthread_main_np();
    EngineDebugger *debugger = main ? EngineDebugger::get_singleton() : nullptr;
    if (main && entered.empty()) {
        debugging = !Engine::get_singleton()->is_editor_hint() && debugger->is_active();
        stepping = debugging && debugger->get_lines_left() > 0;
    }
    if (!main || !debugging) {
        static thread_local GojoHere nowhere;
        nowhere.ask = never;
        return &nowhere;
    }
    File &file = file_at(path, path_length);
    entered.push_back({ { stepping ? always() : file.ask.get(), 0 }, &file, name, name_length, script });
    // As GDScript does it: `next` waits until no method is running that wasn't before, `out` for one less.
    if (stepping && debugger->get_depth() >= 0) {
        debugger->set_depth(debugger->get_depth() + 1);
    }
    return &entered.back();
}

void gojo_host_leave(GojoHere *here) {
    if (!pthread_main_np() || entered.empty() || here != &entered.back()) {
        return;
    }
    entered.pop_back();
    EngineDebugger *debugger = EngineDebugger::get_singleton();
    if (stepping && debugger->get_depth() >= 0) {
        debugger->set_depth(debugger->get_depth() - 1);
    }
}

uint8_t gojo_host_line(GojoHere *here) {
    if (!pthread_main_np() || entered.empty() || here != &entered.back()) {
        return 0;
    }
    File &file = *entered.back().file;
    EngineDebugger *debugger = EngineDebugger::get_singleton();
    bool stop = false;
    if (stepping) {
        int32_t left = debugger->get_lines_left();
        if (left > 0 && debugger->get_depth() <= 0) {
            debugger->set_lines_left(--left);
            stop = left == 0;
        }
    }
    ask_again(file);
    if (file.ask[size_t(here->line)]) {
        bool breakpoint = debugger->is_breakpoint(int32_t(here->line), file.path);
        file.ask[size_t(here->line)] = breakpoint;
        file.last = std::max(file.last, here->line);
        stop = stop || breakpoint;
    }
    return stop;
}

void gojo_host_local(const char *names, int64_t names_length, int64_t index, const GojoValue *value) {
    variables.push_back({ String::utf8(names, int(names_length)).get_slice(",", int(index)), to_variant(*value) });
}

void gojo_host_stop(GojoHere *) {
    EngineDebugger::get_singleton()->script_debug(GojoLanguage::get(), true, false);
    variables.clear();
    go_on();
}
