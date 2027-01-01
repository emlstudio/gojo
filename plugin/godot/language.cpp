#include "language.h"

#include "build.h"

#include "complete.h"
#include "debugger.h"
#include "editor_plugin.h"
#include "highlight.h"
#include "host.h"
#include "script.h"
#include "stage.h"

#include <godot_cpp/classes/class_db_singleton.hpp>
#include <godot_cpp/classes/editor_interface.hpp>
#include <godot_cpp/classes/engine.hpp>
#include <godot_cpp/classes/project_settings.hpp>
#include <godot_cpp/classes/time.hpp>
#include <godot_cpp/classes/file_access.hpp>
#include <godot_cpp/classes/script_editor.hpp>
#include <godot_cpp/classes/script_editor_base.hpp>
#include <godot_cpp/classes/text_edit.hpp>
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
    bool taken = name == base || name == "Script" || name == "ToolScript" || name == "Handle" || ClassDBSingleton::get_singleton()->class_exists(name);
    return text.replace("_CLASS_", taken ? name + "Script" : name).replace("_BASE_", base);
}

String GojoLanguage::make_handler(const String &name, const PackedStringArray &args, const String &code) {
    static const std::pair<const char *, const char *> renamed[] = { { "bool", "Bool" }, { "int", "Int" }, { "float", "Float64" }, { "StringName", "String" }, { "NodePath", "String" } };
    String signature = "def " + name + "(mut self";
    for (const String &arg : args) {
        String called = arg.get_slice(":", 0), type = arg.get_slice(":", 1);
        const std::vector<std::string> &keywords = mojo_keywords(), &control = mojo_control_flow();
        std::string word = called.utf8().get_data();
        bool taken = std::count(keywords.begin(), keywords.end(), word) || std::count(control.begin(), control.end(), word);
        for (const auto &[godot_name, mojo_name] : renamed) {
            type = type == godot_name ? String(mojo_name) : type;
        }
        signature += ", " + called + (taken ? "_: " : ": ") + type;
    }
    String indent = "    ";
    for (const String &line : code.split("\n")) {
        String text = line.strip_edges(true, false);
        if (!text.is_empty() && text != line) {
            indent = line.substr(0, line.length() - text.length());
            break;
        }
    }
    return indent + signature + "):\n" + indent + indent + "pass\n";
}

Dictionary GojoLanguage::_get_global_class_name(const String &path) const {
    ScriptHead head = script_head(FileAccess::get_file_as_string(path).utf8().get_data());
    Dictionary found;
    if (head.global) {
        found["name"] = String::utf8(head.name.c_str());
        found["base_type"] = String::utf8(head.base.c_str());
        found["icon_path"] = String::utf8(head.icon.c_str());
        found["is_abstract"] = false;
        found["is_tool"] = head.tool;
    }
    return found;
}

int32_t GojoLanguage::find_function(const String &name, const String &code) {
    Api api;
    read_api(api, code.utf8().get_data());
    for (const auto &[type, info] : api.types) {
        for (const Member &m : info.members) {
            if (m.kind == Member::Method && name == m.name.c_str()) {
                return m.line;
            }
        }
    }
    return -1;
}

// Godot opens the script before it asks for this, but doesn't say which one it is.
String GojoLanguage::_make_function(const String &, const String &name, const PackedStringArray &args) const {
    ScriptEditorBase *page = EditorInterface::get_singleton()->get_script_editor()->get_current_editor();
    TextEdit *text = page ? Object::cast_to<TextEdit>(page->get_base_editor()) : nullptr;
    return make_handler(name, args, text ? text->get_text() : String());
}

void GojoLanguage::_bind_methods() {
    ClassDB::bind_static_method("GojoLanguage", D_METHOD("make_handler", "name", "args", "code"), &GojoLanguage::make_handler);
    ClassDB::bind_static_method("GojoLanguage", D_METHOD("find_function", "name", "code"), &GojoLanguage::find_function);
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

String GojoLanguage::_debug_get_error() const { return reason_to_stop(); }
int32_t GojoLanguage::_debug_get_stack_level_count() const { return running_methods(); }
int32_t GojoLanguage::_debug_get_stack_level_line(int32_t level) const { return running_method(level).line; }
String GojoLanguage::_debug_get_stack_level_function(int32_t level) const { return running_method(level).name; }
String GojoLanguage::_debug_get_stack_level_source(int32_t level) const { return running_method(level).path; }

Dictionary GojoLanguage::_debug_get_stack_level_locals(int32_t level, int32_t, int32_t) {
    PackedStringArray names;
    Array values;
    if (level == 0) {
        for (const auto &[name, value] : running_variables()) {
            names.push_back(name);
            values.push_back(value);
        }
    }
    Dictionary found;
    found["locals"] = names;
    found["values"] = values;
    return found;
}

Dictionary GojoLanguage::_debug_get_stack_level_members(int32_t level, int32_t, int32_t) {
    PackedStringArray names;
    Array values;
    GojoInstance *instance = running_method(level).instance;
    for (const Field &field : instance && instance->info ? instance->info->fields : std::vector<Field>()) {
        Variant value;
        bool unsure = instance->stopped && !instance->kept.count(field.name);  // a mistake may have left it half done
        if (!unsure && instance->get(field.name, value)) {
            names.push_back(field.name);
            values.push_back(value);
        }
    }
    Dictionary found;
    found["members"] = names;
    found["values"] = values;
    return found;
}

void *GojoLanguage::_debug_get_stack_level_instance(int32_t level) {
    GojoInstance *instance = running_method(level).instance;
    return instance ? instance->godots : nullptr;
}

void GojoLanguage::_frame() {
    forget_breakpoints();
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
    PackedStringArray functions;  // for the list beside the code
    for (const std::string &method : methods_in(script.utf8().get_data())) {
        functions.push_back(String::utf8(method.c_str()));
    }
    result["functions"] = functions;
    return result;
}

// What scripts can use, read when it is first needed, with the nodes as of the newest build.
static const Api &script_api() {
    static Api api = [] {
        Api made;
        const String folder = "res://addons/gojo/mojo/";
        for (const char *file : { "godot/generated/classes.mojo", "godot/values.mojo", "godot/variant.mojo", "godot/host.mojo", "godot/script.mojo", "godot/functions.mojo", "godot/generated/functions.mojo", "godot/signal.mojo", "std_api.txt" }) {
            read_api(made, FileAccess::get_file_as_string(folder + String(file)).utf8().get_data());
        }
        return made;
    }();
    static std::string nodes;
    std::string now = FileAccess::get_file_as_string("res://.godot/gojo/stage/game/nodes.mojo").utf8().get_data();
    if (now != nodes) {
        read_nodes(api, now);
        nodes = std::move(now);
    }
    // The project's own files, as they were saved. Reading them for each key pressed would be too much.
    static uint64_t next = 0;
    if (uint64_t ticks = Time::get_singleton()->get_ticks_msec(); ticks >= next) {
        next = ticks + 1000;
        static std::vector<std::pair<std::string, std::string>> files;
        std::vector<std::pair<std::string, std::string>> saved;
        try {
            for (ScriptSource &source : read_sources(ProjectSettings::get_singleton()->globalize_path("res://").utf8().get_data())) {
                saved.push_back({ std::move(source.path), std::move(source.text) });
            }
        } catch (const std::exception &) {
            return api;  // a file went away meanwhile
        }
        if (saved != files) {
            read_project(api, saved);
            files = std::move(saved);
        }
    }
    return api;
}

Dictionary GojoLanguage::_complete_code(const String &code, const String &path, Object *) const {
    // Godot marks the caret with this character, and the argument being typed in a hint too.
    const String mark = String::chr(0xFFFF);
    Array options;
    String hint;
    int64_t caret = code.find(mark);
    if (caret >= 0) {
        CharString before = code.substr(0, caret).utf8();
        std::string text = std::string(before.get_data()) + code.substr(caret + 1).utf8().get_data();
        Completion found = complete(script_api(), text, size_t(before.length()), path.trim_prefix("res://").utf8().get_data());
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
