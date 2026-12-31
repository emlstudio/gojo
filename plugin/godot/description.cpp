#include "description.h"

#include <godot_cpp/classes/file_access.hpp>
#include <godot_cpp/classes/global_constants.hpp>
#include <godot_cpp/classes/json.hpp>

#include <set>

using namespace godot;

namespace gojo {

uint32_t Field::usage() const {
    uint32_t usage = hidden || !type.shown() ? PROPERTY_USAGE_SCRIPT_VARIABLE : PROPERTY_USAGE_DEFAULT | PROPERTY_USAGE_SCRIPT_VARIABLE;
    return type.any ? usage | PROPERTY_USAGE_NIL_IS_VARIANT : usage;
}

Variant Field::own_default() const {
    return !built ? Variant()
            : type.type == Variant::ARRAY ? Variant(Array(default_value).duplicate(true))
            : type.type == Variant::DICTIONARY ? Variant(Dictionary(default_value).duplicate(true))
                                               : default_value;
}

static bool has_known_default(const GojoType &type) {
    return type.element ? has_known_default(*type.element) : !type.any && type.type != Variant::DICTIONARY && type.type != Variant::CALLABLE;
}

bool Field::known_default() const { return has_known_default(type); }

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
            GojoType type = gojo_type(f["type"]);
            script.fields.push_back({ int(f["index"]), StringName(String(f["name"])), type, from_json(f["default"], type), bool(f["hidden"]) });
        }
        Array methods = d["methods"];
        for (int j = 0; j < methods.size(); j++) {
            Dictionary m = methods[j];
            String name = m["name"];
            static const std::set<String> callbacks = { "ready", "process", "physics_process", "input", "unhandled_input", "gui_input", "draw", "enter_tree", "exit_tree" };
            bool callback = callbacks.count(name);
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
