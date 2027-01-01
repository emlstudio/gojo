#include "description.h"

#include <godot_cpp/classes/multiplayer_api.hpp>
#include <godot_cpp/classes/file_access.hpp>
#include <godot_cpp/classes/global_constants.hpp>
#include <godot_cpp/classes/json.hpp>
#include <godot_cpp/classes/project_settings.hpp>

#include <set>

using namespace godot;

namespace gojo {

uint32_t Field::usage() const {
    uint32_t usage = storage ? PROPERTY_USAGE_NO_EDITOR | PROPERTY_USAGE_SCRIPT_VARIABLE
            : hidden || !type.shown() ? PROPERTY_USAGE_SCRIPT_VARIABLE : PROPERTY_USAGE_DEFAULT | PROPERTY_USAGE_SCRIPT_VARIABLE;
    return type.any ? usage | PROPERTY_USAGE_NIL_IS_VARIANT : usage;
}

// The hint string of a List, which says what is in it as type/hint:hint_string.
static String hint_in_list(const GojoType &list, int hint, const String &text) {
    String of = String::num_int64(list.element->type);
    return list.element->element ? of + "/" + String::num_int64(PROPERTY_HINT_TYPE_STRING) + ":" + hint_in_list(*list.element, hint, text)
                                 : of + "/" + String::num_int64(hint) + ":" + text;
}

static bool is_global_class(const String &name) {
    TypedArray<Dictionary> classes = ProjectSettings::get_singleton()->get_global_class_list();
    for (int i = 0; i < classes.size(); i++) {
        if (String(Dictionary(classes[i])["class"]) == name) {
            return true;
        }
    }
    return false;
}

std::vector<PropertyInfo> properties(const std::vector<Field> &fields) {
    std::vector<PropertyInfo> list;
    for (const Field &f : fields) {
        PropertyInfo p;
        for (const auto &[usage, name] : f.headings) {
            p.name = name;
            p.usage = uint32_t(usage);
            list.push_back(p);
        }
        p.type = f.type.type;
        p.name = f.name;
        p.class_name = f.type.class_name;
        p.usage = f.usage();
        int hint = f.hint;
        String text = f.hint_string;
        if (!f.of_script.is_empty() && is_global_class(f.of_script)) {
            const GojoType *inside = &f.type;
            while (inside->element) {
                inside = inside->element.get();
            }
            hint = inside->hint();
            text = f.of_script;
        }
        p.hint = hint == PROPERTY_HINT_NONE ? f.type.hint() : f.type.element ? PROPERTY_HINT_TYPE_STRING : PropertyHint(hint);
        p.hint_string = hint == PROPERTY_HINT_NONE ? f.type.hint_string() : f.type.element ? hint_in_list(f.type, hint, text) : text;
        list.push_back(p);
    }
    return list;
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
            bool callback = m.get("callback", false) || callbacks.count(name);  // builds of an older Gojo don't say
            Method method{ j, StringName(name), StringName(callback ? "_" + name : name), types_in(m), gojo_type(m["returns"]), int(m["line"]) };
            Array rpc = m.get("rpc", Array());
            if (rpc.size() == 4) {
                method.rpc = { true, int(rpc[0]) == MultiplayerAPI::RPC_MODE_ANY_PEER, bool(rpc[1]), int(rpc[2]), int(rpc[3]) };
            }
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
