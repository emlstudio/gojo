#pragma once
#include "options.h"
#include "values.h"

#include <godot_cpp/classes/global_constants.hpp>
#include <godot_cpp/core/property_info.hpp>
#include <godot_cpp/variant/variant.hpp>
#include <vector>

namespace gojo {

struct Field {
    int index;
    godot::StringName name;
    GojoType type;
    godot::Variant default_value;
    bool hidden;
    bool built = true;  // or else only the script's text has it, and nobody knows its default yet, which is null then

    // From the comments in its script.
    int hint = 0;
    godot::String hint_string;
    bool storage = false;
    godot::String of_script;  // the script in Enemy for EnemyNode, which may be a global class
    std::vector<std::pair<int, godot::String>> headings;

    // How Godot shows and saves it.
    uint32_t usage() const;
    // The default for someone who may change it: a new one, if it is an array or dictionary.
    godot::Variant own_default() const;
    // False for what the description can't hold, such as a dictionary. The default is empty then, whatever __init__ sets.
    bool known_default() const;
};

// What Godot's property lists have for the fields, with the headings between them.
std::vector<godot::PropertyInfo> properties(const std::vector<Field> &fields);

struct Method {
    int index;
    godot::StringName name, godot_name;  // process is _process to Godot
    std::vector<GojoType> types;
    GojoType returns;  // nil if it returns nothing
    int line;
    Rpc rpc;
};

struct SignalInfo {
    godot::StringName name;
    std::vector<GojoType> types;
};

struct ScriptInfo {
    int index;
    godot::String path;  // relative to res://
    godot::StringName name, base;
    std::vector<Field> fields;
    std::vector<Method> methods;
    std::vector<SignalInfo> signals;

    const Field *find(const godot::StringName &field) const;
    // By its own name, or by what Godot calls it: _process for process.
    const Method *find_method(const godot::StringName &method) const;
};

// What a build contains, as written by gojo_describe.
struct Description {
    std::vector<ScriptInfo> scripts;

    bool load(const godot::String &file, godot::String &error);
    const ScriptInfo *find(const godot::String &path) const;
};

}  // namespace gojo
