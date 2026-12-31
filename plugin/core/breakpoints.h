#pragma once
#include <string>

// The code of a file with calls added that say which line is about to run, so that Godot's debugger can
// stop there. Each method's body goes in a `with`, which follows what is running. Lines keep their
// numbers where that is possible: blocks such as `if` need a line before them, and the next empty line
// makes up for it.
std::string with_breakpoints(const std::string &path, const std::string &text);
