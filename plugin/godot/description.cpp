#include "description.h"

#include <godot_cpp/classes/class_db_singleton.hpp>
#include <godot_cpp/classes/file_access.hpp>
#include <godot_cpp/classes/global_constants.hpp>
#include <godot_cpp/classes/json.hpp>

#include <cmath>

using namespace godot;

namespace gojo {

uint32_t Field::usage() const {
    // The Inspector can choose nodes and resources, but nothing else that is an object.
    bool shown = !hidden && (type.type != Variant::OBJECT || hint() != PROPERTY_HINT_NONE);
    return shown ? PROPERTY_USAGE_DEFAULT | PROPERTY_USAGE_SCRIPT_VARIABLE : PROPERTY_USAGE_SCRIPT_VARIABLE;
}

PropertyHint Field::hint() const {
    ClassDBSingleton *classes = ClassDBSingleton::get_singleton();
    return type.type != Variant::OBJECT                               ? PROPERTY_HINT_NONE
            : classes->is_parent_class(type.class_name, "Node")     ? PROPERTY_HINT_NODE_TYPE
            : classes->is_parent_class(type.class_name, "Resource") ? PROPERTY_HINT_RESOURCE_TYPE
                                                                    : PROPERTY_HINT_NONE;
}

const Field *ScriptInfo::find(const StringName &field) const {
    for (const Field &f : fields) {
        if (f.name == field) {
            return &f;
        }
    }
    return nullptr;
}

const Method *ScriptInfo::find_method(const StringName &method) const {
    for (const Method &m : methods) {
        if (m.name == method || m.godot_name == method) {
            return &m;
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

static std::vector<GojoType> types_in(const Dictionary &d) {
    Array names = d["types"];
    std::vector<GojoType> types;
    for (int i = 0; i < names.size(); i++) {
        types.push_back(gojo_type(names[i]));
    }
    return types;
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
        ScriptInfo script{ i, d["path"], StringName(String(d["name"])), StringName(String(d["base"])), {}, {}, {} };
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
            script.fields.push_back({ int(f["index"]), StringName(String(f["name"])), { type, StringName(String(f.get("class", ""))) }, converted(value, type), bool(f["hidden"]) });
        }
        Array methods = d["methods"];
        for (int j = 0; j < methods.size(); j++) {
            Dictionary m = methods[j];
            String name = m["name"];
            bool callback = name == "ready" || name == "process" || name == "physics_process" || name == "unhandled_input" || name == "draw";
            Method method{ j, StringName(name), StringName(callback ? "_" + name : name), types_in(m), gojo_type(m["returns"]), int(m["line"]) };
            script.methods.push_back(method);
        }
        Array signals = d["signals"];
        for (int j = 0; j < signals.size(); j++) {
            Dictionary s = signals[j];
            script.signals.push_back({ StringName(String(s["name"])), types_in(s) });
        }
        scripts.push_back(script);
    }
    return true;
}

}  // namespace gojo
