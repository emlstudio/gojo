#pragma once
#include "gojo_abi.h"

#include <godot_cpp/variant/variant.hpp>

namespace gojo {

// A type that can go between Godot and scripts.
struct GojoType {
    godot::Variant::Type type = godot::Variant::NIL;
    godot::StringName class_name;  // of objects

    godot::String name() const;
};

// The type that Mojo code calls `name`.
GojoType gojo_type(const godot::String &name);

// The value as the wanted type, or nil if it doesn't convert. Whole numbers and floats convert both ways.
godot::Variant converted(const godot::Variant &value, godot::Variant::Type type);
// The same for any type. Returns whether it converts; an object may also be null.
bool convert(const godot::Variant &value, const GojoType &type, godot::Variant &out);

// Points into `text`, which has to live as long as the result is used, and so does an object in `value`.
GojoValue to_gojo(const godot::Variant &value, godot::CharString &text);
godot::Variant to_variant(const GojoValue &value);
// The same for a value that is now ours, such as the result of a script's method.
godot::Variant take(const GojoValue &value);

}  // namespace gojo
