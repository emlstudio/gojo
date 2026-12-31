#include "editor_plugin.h"

#include "host.h"
#include "script.h"

#include <godot_cpp/classes/code_edit.hpp>
#include <godot_cpp/classes/control.hpp>
#include <godot_cpp/classes/editor_interface.hpp>
#include <godot_cpp/classes/file_access.hpp>
#include <godot_cpp/classes/image.hpp>
#include <godot_cpp/classes/image_texture.hpp>
#include <godot_cpp/classes/project_settings.hpp>
#include <godot_cpp/classes/script_editor.hpp>
#include <godot_cpp/classes/script_editor_base.hpp>
#include <godot_cpp/classes/theme.hpp>
#include <godot_cpp/core/class_db.hpp>

using namespace godot;

namespace gojo {

static GojoEditorPlugin *active = nullptr;

Array GojoEditorPlugin::errors_in(const String &path, const String &text) {
    Array found;
    if (!active || FileAccess::get_file_as_string(path) != text) {
        return found;
    }
    Array errors = active->builder->get_errors();
    for (int i = 0; i < errors.size(); i++) {
        if (Dictionary(errors[i])["path"] == Variant(path)) {
            found.push_back(errors[i]);
        }
    }
    return found;
}

void GojoEditorPlugin::_enter_tree() {
    const char *setting = "gojo/toolchain/mojo_path";
    ProjectSettings *settings = ProjectSettings::get_singleton();
    if (!settings->has_setting(setting)) {
        settings->set_setting(setting, "");
    }
    settings->set_initial_value(setting, "");
    settings->set_as_basic(setting, true);
    Dictionary info;
    info["name"] = setting;
    info["type"] = Variant::STRING;
    info["hint"] = PROPERTY_HINT_GLOBAL_FILE;
    settings->add_property_info(info);

    active = this;
    builder.instantiate();
    builder->connect("build_finished", callable_mp(this, &GojoEditorPlugin::build_finished));
    ScriptHost::get()->load_description();  // from the last session
    exporter.instantiate();
    exporter->builder = builder;
    add_export_plugin(exporter);
    highlighter.instantiate();
    EditorInterface::get_singleton()->get_script_editor()->register_syntax_highlighter(highlighter);
    add_icon();
    EditorInterface::get_singleton()->get_base_control()->connect("theme_changed", callable_mp(this, &GojoEditorPlugin::add_icon), CONNECT_DEFERRED);
    // Before Godot opens any scenes: values of fields that the newest build doesn't have would be lost.
    builder->catch_up();
    set_process(true);
}

void GojoEditorPlugin::_exit_tree() {
    active = nullptr;
    remove_export_plugin(exporter);
    exporter.unref();
    if (ScriptEditor *editor = EditorInterface::get_singleton()->get_script_editor()) {
        editor->unregister_syntax_highlighter(highlighter);
    }
    highlighter.unref();
    EditorInterface::get_singleton()->get_base_control()->disconnect("theme_changed", callable_mp(this, &GojoEditorPlugin::add_icon));
    builder.unref();
}

// Godot looks up a script language's icon in its theme, which it rebuilds when its settings change.
void GojoEditorPlugin::add_icon() {
    EditorInterface *editor = EditorInterface::get_singleton();
    Ref<Theme> theme = editor->get_editor_theme();
    if (theme.is_null() || theme->has_icon("GojoScript", "EditorIcons")) {
        return;
    }
    Ref<Image> image;
    image.instantiate();
    String svg = FileAccess::get_file_as_string("res://addons/gojo/mojo.svg");
    if (!svg.is_empty() && image->load_svg_from_string(svg, editor->get_editor_scale()) == OK) {
        theme->set_icon("GojoScript", "EditorIcons", ImageTexture::create_from_image(image));
    }
}

void GojoEditorPlugin::_process(double) { builder->poll(); }

void GojoEditorPlugin::build_finished(bool ok) {
    if (ok && ScriptHost::get()->load_description()) {
        GojoScript::refresh_all();
    }
    // The script editor only checks a file again when its text changes, so say that it did.
    ScriptEditor *editor = EditorInterface::get_singleton()->get_script_editor();
    ScriptEditorBase *page = editor ? editor->get_current_editor() : nullptr;
    CodeEdit *code = page ? Object::cast_to<CodeEdit>(page->get_base_editor()) : nullptr;
    if (code && Object::cast_to<GojoScript>(editor->get_current_script().ptr())) {
        code->emit_signal("text_changed");
    }
}

void GojoEditorPlugin::_bind_methods() {
    ClassDB::bind_static_method("GojoEditorPlugin", D_METHOD("errors_in", "path", "text"), &GojoEditorPlugin::errors_in);
}

}  // namespace gojo
