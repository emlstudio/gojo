#include "values.h"

#include <godot_cpp/core/object.hpp>

using namespace godot;

namespace gojo {

String GojoType::name() const { return type == Variant::OBJECT ? String(class_name) : Variant::get_type_name(type); }

GojoType gojo_type(const String &name) {
    static const std::pair<const char *, Variant::Type> plain[] = { { "", Variant::NIL }, { "Bool", Variant::BOOL }, { "Int", Variant::INT },
        { "Float64", Variant::FLOAT }, { "String", Variant::STRING }, { "Vector2", Variant::VECTOR2 } };
    for (const auto &[mojo_name, type] : plain) {
        if (name == mojo_name) {
            return { type, StringName() };
        }
    }
    return { Variant::OBJECT, StringName(name) };
}

Variant converted(const Variant &value, Variant::Type type) {
    if (value.get_type() == type) {
        return value;
    }
    if (type == Variant::INT && value.get_type() == Variant::FLOAT) {
        return int64_t(double(value));
    }
    if (type == Variant::FLOAT && value.get_type() == Variant::INT) {
        return double(int64_t(value));
    }
    if (type == Variant::STRING && value.get_type() == Variant::STRING_NAME) {
        return String(value);
    }
    return Variant();
}

bool convert(const Variant &value, const GojoType &type, Variant &out) {
    if (type.type != Variant::OBJECT) {
        out = converted(value, type.type);
        return out.get_type() == type.type;
    }
    Object *object = value.get_validated_object();
    out = object ? value : Variant();
    return object ? object->is_class(type.class_name) : value.get_type() == Variant::NIL || value.get_type() == Variant::OBJECT;
}

GojoValue to_gojo(const Variant &value, CharString &text) {
    GojoValue v{};
    v.type = value.get_type();
    switch (value.get_type()) {
        case Variant::BOOL: v.i = bool(value); break;
        case Variant::INT: v.i = value; break;
        case Variant::FLOAT: v.f = value; break;
        case Variant::STRING:
            text = String(value).utf8();
            v.s = text.get_data();
            v.length = int32_t(text.length());
            break;
        case Variant::VECTOR2: {
            Vector2 xy = value;
            v.v2[0] = xy.x;
            v.v2[1] = xy.y;
            break;
        }
        case Variant::OBJECT:
            if (Object *object = value.get_validated_object()) {
                v.i = int64_t(object->get_instance_id());
            }
            break;
        default: v.type = GOJO_NIL;
    }
    return v;
}

Variant to_variant(const GojoValue &value) {
    switch (value.type) {
        case GOJO_BOOL: return value.i != 0;
        case GOJO_INT: return value.i;
        case GOJO_FLOAT: return value.f;
        case GOJO_STRING: return value.length > 0 ? String::utf8(value.s, value.length) : String();
        case GOJO_VECTOR2: return Vector2(value.v2[0], value.v2[1]);
        case GOJO_OBJECT: return value.i ? Variant(ObjectDB::get_instance(uint64_t(value.i))) : Variant();
        default: return Variant();
    }
}

Variant take(const GojoValue &value) {
    Variant out = to_variant(value);
    if (value.type == GOJO_STRING) {
        gojo_host_text_free(value.s);
    } else if (value.type == GOJO_OBJECT && value.i) {
        gojo_host_release(uint64_t(value.i));
    }
    return out;
}

}  // namespace gojo
