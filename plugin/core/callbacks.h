#pragma once
#include <string>
#include <vector>

// A method that Godot itself calls, on nodes and resources of some class. Scripts write it without
// the _ that Godot's own name has.
struct Callback {
    std::string name;
    std::vector<std::string> parameters;  // delta: Float64
    std::string returns;                  // or empty

    // def process(mut self, delta: Float64)
    std::string signature() const;
};

// Those for a class, with the classes it inherits; its own come first.
std::vector<Callback> callbacks_of(const std::string &class_name);
