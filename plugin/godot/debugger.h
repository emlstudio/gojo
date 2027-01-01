#pragma once
#include "instance.h"

#include <godot_cpp/variant/string_name.hpp>

namespace gojo {

// The Mojo methods running now, for Godot's debugger. Known only while there are breakpoints, because
// only then the scripts are built with calls that tell.
struct RunningMethod {
    godot::String path, name;
    int line = 0;
    GojoInstance *instance = nullptr;  // or null, if it isn't a script's method
};

int running_methods();
// The newest is 0.
RunningMethod running_method(int level);
// Has every breakpoint looked up again. Call between frames, and when a script library closes.
void forget_breakpoints();
// The variables of running_method(0) while the game is stopped at a breakpoint. Nothing knows those of the others.
const std::vector<std::pair<godot::String, godot::Variant>> &running_variables();
// Forgets the methods after the first `count`, which a mistake has ended.
void methods_ended(int count);
// Stops the game at a mistake in a method, if it runs in Godot's debugger.
void stop_at_mistake(const RunningMethod &where, const godot::String &message);
// Why the game is stopped.
godot::String reason_to_stop();

}  // namespace gojo
