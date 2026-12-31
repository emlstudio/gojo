#include "language.h"

#include "editor_plugin.h"
#include "host.h"
#include "script.h"
#include "stage.h"

#include <godot_cpp/classes/class_db_singleton.hpp>
#include <godot_cpp/classes/engine.hpp>
#include <godot_cpp/core/class_db.hpp>

using namespace godot;

namespace gojo {

static GojoLanguage *singleton = nullptr;

GojoLanguage *GojoLanguage::get() { return singleton; }
GojoLanguage::GojoLanguage() { singleton = this; }
GojoLanguage::~GojoLanguage() { singleton = nullptr; }

static PackedStringArray strings(std::initializer_list<const char *> list) {
    PackedStringArray out;
    for (const char *s : list) {
        out.push_back(s);
    }
    return out;
}

static PackedStringArray control_flow() {
    return strings({ "if", "elif", "else", "for", "while", "break", "continue", "return", "try", "except", "finally", "raise", "with", "pass" });
}

PackedStringArray GojoLanguage::_get_reserved_words() const {
    PackedStringArray words = control_flow();
    words.append_array(strings({ "def", "struct", "trait", "var", "ref", "comptime", "import", "from", "as", "in", "is", "and", "or", "not",
            "out", "mut", "deinit", "raises", "where", "lambda", "self", "Self", "True", "False", "None" }));
    return words;
}

bool GojoLanguage::_is_control_flow_keyword(const String &keyword) const { return control_flow().has(keyword); }
PackedStringArray GojoLanguage::_get_comment_delimiters() const { return strings({ "#" }); }
PackedStringArray GojoLanguage::_get_string_delimiters() const { return strings({ "\"\"\" \"\"\"", "\" \"", "' '" }); }
PackedStringArray GojoLanguage::_get_recognized_extensions() const { return strings({ "mojo" }); }

Ref<Script> GojoLanguage::_make_template(const String &text, const String &class_name, const String &base) const {
    Ref<GojoScript> script;
    script.instantiate();
    script->_set_source_code(fill_template(text, class_name, base));
    return script;
}

String GojoLanguage::fill_template(const String &text, const String &file_name, const String &base) {
    String name = file_name.to_pascal_case();
    // `from godot import *` brings in these names, so a script needs another one.
    bool taken = name == base || name == "Script" || name == "Handle" || ClassDBSingleton::get_singleton()->class_exists(name);
    return text.replace("_CLASS_", taken ? name + "Script" : name).replace("_BASE_", base);
}

void GojoLanguage::_bind_methods() {
    ClassDB::bind_static_method("GojoLanguage", D_METHOD("fill_template", "text", "file_name", "base"), &GojoLanguage::fill_template);
}

TypedArray<Dictionary> GojoLanguage::_get_built_in_templates(const StringName &object) const {
    TypedArray<Dictionary> list;
    if (object == StringName("Node")) {
        Dictionary t;
        t["inherit"] = object;
        t["name"] = "Default";
        t["description"] = "A script with ready and process";
        t["content"] = String(script_template("_CLASS_", "_BASE_").c_str());
        t["id"] = 0;
        t["origin"] = 0;
        list.push_back(t);
    }
    return list;
}

void GojoLanguage::_frame() {
    if (!Engine::get_singleton()->is_editor_hint()) {
        ScriptHost::get()->poll();
    }
}

Object *GojoLanguage::_create_script() const {
    // Godot takes a plain pointer here, so the script needs a reference that outlives this function.
    Ref<GojoScript> script;
    script.instantiate();
    script->reference();
    return script.ptr();
}

Dictionary GojoLanguage::_validate(const String &script, const String &path, bool, bool, bool, bool) const {
    Array errors = Engine::get_singleton()->is_editor_hint() ? GojoEditorPlugin::errors_in(path, script) : Array();
    Dictionary result;
    result["valid"] = errors.is_empty();
    result["errors"] = errors;
    return result;
}

Dictionary GojoLanguage::_complete_code(const String &, const String &, Object *) const {
    Dictionary result;
    result["result"] = ERR_UNAVAILABLE;
    result["force"] = false;
    result["call_hint"] = "";
    result["options"] = Array();
    return result;
}

Dictionary GojoLanguage::_lookup_code(const String &, const String &, const String &, Object *) const {
    Dictionary result;
    result["result"] = ERR_UNAVAILABLE;
    result["type"] = 0;
    return result;
}

}  // namespace gojo
