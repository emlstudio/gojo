#include "description.h"

#include <godot_cpp/classes/file_access.hpp>
#include <godot_cpp/classes/global_constants.hpp>
#include <godot_cpp/classes/json.hpp>

#include <cmath>

using namespace godot;

namespace gojo {

uint32_t Field::usage() const {
    return hidden ? PROPERTY_USAGE_SCRIPT_VARIABLE : PROPERTY_USAGE_DEFAULT | PROPERTY_USAGE_SCRIPT_VARIABLE;
}

const Field *ScriptInfo::find(const StringName &field) const {
    for (const Field &f : fields) {
        if (f.name == field) {
            return &f;
        }
    }
    return nullptr;
}

const ScriptInfo *Description::find(const String &path) const {
    for (const ScriptInfo &s : scripts) {
        if (s.path == path) {
            return &s;
        }
    }
    return nullptr;
}

// gojo_describe writes numbers that JSON can't hold as text.
static double number(const Variant &value) {
    if (value.get_type() != Variant::STRING) {
        return value;
    }
    String text = value;
    return text == "inf" ? INFINITY : text == "-inf" ? -INFINITY : NAN;
}

bool Description::load(const String &file, String &error) {
    if (!FileAccess::file_exists(file)) {
        error = "can't find " + file;
        return false;
    }
    Variant parsed = JSON::parse_string(FileAccess::get_file_as_string(file));
    if (parsed.get_type() != Variant::DICTIONARY) {
        error = "can't read " + file;
        return false;
    }
    scripts.clear();
    Array list = Dictionary(parsed)["scripts"];
    for (int i = 0; i < list.size(); i++) {
        Dictionary d = list[i];
        ScriptInfo script{ i, d["path"], StringName(String(d["name"])), StringName(String(d["base"])), {} };
        Array fields = d["fields"];
        for (int j = 0; j < fields.size(); j++) {
            Dictionary f = fields[j];
            auto type = Variant::Type(int(f["type"]));
            Variant value = f["default"];
            if (type == Variant::VECTOR2) {
                Array xy = value;
                value = Vector2(number(xy[0]), number(xy[1]));
            } else if (type == Variant::FLOAT) {
                value = number(value);
            }
            script.fields.push_back({ int(f["index"]), StringName(String(f["name"])), type, converted(value, type), bool(f["hidden"]) });
        }
        scripts.push_back(script);
    }
    return true;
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

Variant to_variant(const GojoValue &value) {
    switch (value.type) {
        case GOJO_BOOL: return value.i != 0;
        case GOJO_INT: return value.i;
        case GOJO_FLOAT: return value.f;
        case GOJO_STRING: return String::utf8(value.s, value.length);
        case GOJO_VECTOR2: return Vector2(value.v2[0], value.v2[1]);
        default: return Variant();
    }
}

}  // namespace gojo
