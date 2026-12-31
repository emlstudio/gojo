#pragma once
#include "gojo_abi.h"

#include <godot_cpp/variant/variant.hpp>
#include <vector>

namespace gojo {

struct Field {
    int index;
    godot::StringName name;
    godot::Variant::Type type;
    godot::Variant default_value;
    bool hidden;

    uint32_t usage() const;
};

struct ScriptInfo {
    int index;
    godot::String path;  // relative to res://
    godot::StringName name, base;
    std::vector<Field> fields;

    const Field *find(const godot::StringName &field) const;
};

// What a build contains, as written by gojo_describe.
struct Description {
    std::vector<ScriptInfo> scripts;

    bool load(const godot::String &file, godot::String &error);
    const ScriptInfo *find(const godot::String &path) const;
};

// The value as the wanted type, or nil if it doesn't convert. Whole numbers and floats convert both ways.
godot::Variant converted(const godot::Variant &value, godot::Variant::Type type);
godot::Variant to_variant(const GojoValue &value);

}  // namespace gojo
