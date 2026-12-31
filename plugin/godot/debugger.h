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

}  // namespace gojo
