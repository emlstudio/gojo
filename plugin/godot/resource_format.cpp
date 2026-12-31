#include "resource_format.h"

#include "script.h"
#include "stage.h"

#include <godot_cpp/classes/code_edit.hpp>
#include <godot_cpp/classes/editor_interface.hpp>
#include <godot_cpp/classes/engine.hpp>
#include <godot_cpp/classes/file_access.hpp>
#include <godot_cpp/classes/script_editor.hpp>
#include <godot_cpp/classes/script_editor_base.hpp>

using namespace godot;

namespace gojo {

static PackedStringArray mojo_extension() {
    PackedStringArray list;
    list.push_back("mojo");
    return list;
}

PackedStringArray GojoLoader::_get_recognized_extensions() const { return mojo_extension(); }
bool GojoLoader::_handles_type(const StringName &type) const { return type == StringName("Script") || type == StringName("GojoScript"); }
String GojoLoader::_get_resource_type(const String &path) const { return path.get_extension() == "mojo" ? "GojoScript" : ""; }

Variant GojoLoader::_load(const String &path, const String &original_path, bool, int32_t) const {
    if (!FileAccess::file_exists(path)) {
        return ERR_FILE_NOT_FOUND;
    }
    Ref<GojoScript> script;
    script.instantiate();
    script->loaded_from = original_path.trim_prefix("res://");
    script->_set_source_code(FileAccess::get_file_as_string(path));
    return script;
}

// Godot has just changed the indents of the code to what its settings say, but not those of the text in
// """, and Mojo takes only one kind. Does the rest, also where the script is open.
static void finish_indents(const Ref<GojoScript> &script) {
    String before = script->_get_source_code();
    String after = String::utf8(even_indents(before.utf8().get_data()).c_str());
    if (after == before) {
        return;
    }
    script->_set_source_code(after);
    ScriptEditor *editor = EditorInterface::get_singleton()->get_script_editor();
    TypedArray<ScriptEditorBase> pages = editor ? editor->get_open_script_editors() : TypedArray<ScriptEditorBase>();
    for (int i = 0; i < pages.size(); i++) {
        ScriptEditorBase *page = Object::cast_to<ScriptEditorBase>(pages[i]);
        CodeEdit *code = page ? Object::cast_to<CodeEdit>(page->get_base_editor()) : nullptr;
        if (!code || code->get_text() != before) {
            continue;
        }
        PackedStringArray lines = after.split("\n");
        code->begin_complex_operation();
        for (int n = 0; n < lines.size(); n++) {
            if (code->get_line(n) != lines[n]) {
                code->set_line(n, lines[n]);
            }
        }
        code->end_complex_operation();
    }
}

Error GojoSaver::_save(const Ref<Resource> &resource, const String &path, uint32_t) {
    Ref<GojoScript> script = resource;
    Ref<FileAccess> file = FileAccess::open(path, FileAccess::WRITE);
    if (script.is_null() || file.is_null()) {
        return ERR_CANT_CREATE;
    }
    if (Engine::get_singleton()->is_editor_hint()) {
        finish_indents(script);
    }
    file->store_string(script->_get_source_code());
    script->loaded_from = path.trim_prefix("res://");
    return OK;
}

bool GojoSaver::_recognize(const Ref<Resource> &resource) const { return Object::cast_to<GojoScript>(resource.ptr()) != nullptr; }

PackedStringArray GojoSaver::_get_recognized_extensions(const Ref<Resource> &resource) const {
    return _recognize(resource) ? mojo_extension() : PackedStringArray();
}

}  // namespace gojo
