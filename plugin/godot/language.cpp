#include "language.h"

#include "complete.h"
#include "editor_plugin.h"
#include "highlight.h"
#include "host.h"
#include "script.h"
#include "stage.h"

#include <godot_cpp/classes/class_db_singleton.hpp>
#include <godot_cpp/classes/engine.hpp>
#include <godot_cpp/classes/file_access.hpp>
#include <godot_cpp/core/class_db.hpp>

#include <algorithm>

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

PackedStringArray GojoLanguage::_get_reserved_words() const {
    PackedStringArray words;
    for (const auto *list : { &mojo_keywords(), &mojo_control_flow() }) {
        for (const std::string &word : *list) {
            words.push_back(word.c_str());
        }
    }
    return words;
}

bool GojoLanguage::_is_control_flow_keyword(const String &keyword) const {
    const std::vector<std::string> &words = mojo_control_flow();
    return std::find(words.begin(), words.end(), keyword.utf8().get_data()) != words.end();
}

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

// What scripts can use, read when it is first needed.
static const Api &script_api() {
    static const Api api = [] {
        Api made;
        const String folder = "res://addons/gojo/mojo/";
        for (const char *file : { "godot/generated/classes.mojo", "godot/values.mojo", "godot/host.mojo", "godot/script.mojo", "std_api.txt" }) {
            read_api(made, FileAccess::get_file_as_string(folder + String(file)).utf8().get_data());
        }
        return made;
    }();
    return api;
}

Dictionary GojoLanguage::_complete_code(const String &code, const String &, Object *) const {
    // Godot marks the caret with this character, and the argument being typed in a hint too.
    const String mark = String::chr(0xFFFF);
    Array options;
    String hint;
    int64_t caret = code.find(mark);
    if (caret >= 0) {
        CharString before = code.substr(0, caret).utf8();
        std::string text = std::string(before.get_data()) + code.substr(caret + 1).utf8().get_data();
        Completion found = complete(script_api(), text, size_t(before.length()));
        for (const Suggestion &s : found.suggestions) {
            // In the order of Suggestion::Kind.
            static const CodeCompletionKind kinds[] = { CODE_COMPLETION_KIND_CLASS, CODE_COMPLETION_KIND_FUNCTION, CODE_COMPLETION_KIND_VARIABLE,
                CODE_COMPLETION_KIND_MEMBER, CODE_COMPLETION_KIND_CONSTANT, CODE_COMPLETION_KIND_PLAIN_TEXT };
            Dictionary option;
            option["kind"] = kinds[s.kind];
            option["display"] = String::utf8(s.name.c_str());
            option["insert_text"] = String::utf8(s.insert.c_str());
            option["font_color"] = Color(1, 1, 1);
            option["icon"] = Variant();
            option["default_value"] = Variant();
            option["location"] = s.kind == Suggestion::Variable ? LOCATION_LOCAL : LOCATION_OTHER;
            options.push_back(option);
        }
        if (!found.hint.empty()) {
            hint = String::utf8(found.hint.substr(0, found.argument).c_str()) + mark +
                    String::utf8(found.hint.substr(found.argument, found.argument_end - found.argument).c_str()) + mark +
                    String::utf8(found.hint.substr(found.argument_end).c_str());
        }
    }
    Dictionary result;
    result["result"] = OK;
    result["force"] = false;
    result["call_hint"] = hint;
    result["options"] = options;
    return result;
}

Dictionary GojoLanguage::_lookup_code(const String &, const String &, const String &, Object *) const {
    Dictionary result;
    result["result"] = ERR_UNAVAILABLE;
    result["type"] = 0;
    return result;
}

}  // namespace gojo
