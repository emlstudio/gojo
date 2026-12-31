#pragma once
#include <set>
#include <string>

// Every word in some Mojo code that could be a name.
std::set<std::string> names_in(const std::string &code);

// Godot's whole API takes the compiler most of a second to load, on every build. This keeps
// the parts of godot/generated/classes.mojo that scripts using these names could need: classes
// that are named, methods that are named, and the classes those mention.
std::string trim_api(const std::string &classes, const std::set<std::string> &names);
