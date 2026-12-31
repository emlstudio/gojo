#pragma once
#include "gojo_abi.h"

#include <godot_cpp/classes/global_constants.hpp>
#include <godot_cpp/variant/variant.hpp>

#include <memory>

namespace gojo {

// A type that can go between Godot and scripts.
struct GojoType {
    godot::Variant::Type type = godot::Variant::NIL;
    godot::StringName class_name = {};      // of objects
    bool any = false;                       // a Variant; `type` is nil
    std::shared_ptr<GojoType> element = {};  // of an array that came from a List

    godot::String name() const;
    // How the Inspector shows it, and whether it can at all: of objects, only nodes and resources can be chosen.
    bool shown() const;
    godot::PropertyHint hint() const;
    godot::String hint_string() const;
    // A new array for a List of these.
    godot::Array array() const;
    bool nothing() const { return type == godot::Variant::NIL && !any; }
};

// The type that Mojo code calls `name`.
GojoType gojo_type(const godot::String &name);

// The value as the wanted type, or nil if it doesn't convert. Whole numbers and floats convert both ways.
godot::Variant converted(const godot::Variant &value, godot::Variant::Type type);
// The same for any type. Returns whether it converts; an object may also be null.
bool convert(const godot::Variant &value, const GojoType &type, godot::Variant &out);

// A value that is of the type, for a script. Points into `text`, which has to live as long as the
// result is used, and so does an object in `value`.
GojoValue to_gojo(const godot::Variant &value, const GojoType &type, godot::CharString &text);
// The same, with text and a reference that belong to the script.
GojoValue give(const godot::Variant &value, const GojoType &type);
// What a script passed. A box in it is used up.
godot::Variant to_variant(const GojoValue &value);
// A field's default, from the description.
godot::Variant from_json(const godot::Variant &json, const GojoType &type);
// A new box, or 0 for null.
uint64_t boxed(const godot::Variant &value);
// Between a Variant and the bytes of the type in it, which copy_out constructs.
void copy_out(const godot::Variant &value, godot::Variant::Type type, void *bytes);
godot::Variant copy_in(godot::Variant::Type type, const void *bytes);
// The same for a value whose text and reference are ours too, such as the result of a script's method.
godot::Variant take(const GojoValue &value);

}  // namespace gojo
