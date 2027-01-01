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
#include <godot_cpp/classes/time.hpp>
#include <godot_cpp/core/class_db.hpp>

using namespace godot;

namespace gojo {

static GojoEditorPlugin *active = nullptr;
static const char *RUN_TOOLS = "Run Mojo Tool Scripts";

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

static void add_setting(const String &name, const Variant &initial, PropertyHint hint = PROPERTY_HINT_NONE) {
    ProjectSettings *settings = ProjectSettings::get_singleton();
    if (!settings->has_setting(name)) {
        settings->set_setting(name, initial);
    }
    settings->set_initial_value(name, initial);
    settings->set_as_basic(name, true);
    Dictionary info;
    info["name"] = name;
    info["type"] = initial.get_type();
    info["hint"] = hint;
    settings->add_property_info(info);
}

void GojoEditorPlugin::_enter_tree() {
    add_setting("gojo/toolchain/mojo_path", "", PROPERTY_HINT_GLOBAL_FILE);
    add_setting("gojo/toolchain/exact_rounding", false);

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
    update_tools();
    set_process(true);
}

void GojoEditorPlugin::_exit_tree() {
    active = nullptr;
    if (offers_tools) {
        remove_tool_menu_item(RUN_TOOLS);
        offers_tools = false;
    }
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

bool GojoEditorPlugin::_build() {
    look_for_breakpoints();
    return builder->build_and_wait();
}

// In any script, also one that isn't open.
void GojoEditorPlugin::look_for_breakpoints() {
    bool found = false;
    ScriptEditor *editor = EditorInterface::get_singleton()->get_script_editor();
    for (const String &place : editor ? editor->get_breakpoints() : PackedStringArray()) {  // as res://a.mojo:12
        String path = place.substr(0, place.rfind(":"));
        found = found || (path.get_extension() == "mojo" && FileAccess::file_exists(path));
    }
    builder->set_breakpoints(found);
}

void GojoEditorPlugin::_process(double) {
    builder->poll();
    ScriptHost::get()->begin_late();
    uint64_t now = Time::get_singleton()->get_ticks_msec();
    if (now >= next_check) {
        next_check = now + 100;
        update_tools();
        look_for_breakpoints();
    }
}

void GojoEditorPlugin::update_tools() {
    ScriptHost *host = ScriptHost::get();
    host->update_tools();
    if (host->tools_are_off() != offers_tools) {
        offers_tools = host->tools_are_off();
        if (offers_tools) {
            add_tool_menu_item(RUN_TOOLS, callable_mp(this, &GojoEditorPlugin::run_tools));
        } else {
            remove_tool_menu_item(RUN_TOOLS);
        }
    }
}

// Not while the menu is still calling this, because the item goes away.
void GojoEditorPlugin::run_tools() { callable_mp(this, &GojoEditorPlugin::allow_tools).call_deferred(); }

void GojoEditorPlugin::allow_tools() {
    ScriptHost::get()->allow_tools();
    update_tools();
}

String GojoEditorPlugin::loaded_library() { return ScriptHost::get()->loaded_file(); }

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
    ClassDB::bind_static_method("GojoEditorPlugin", D_METHOD("loaded_library"), &GojoEditorPlugin::loaded_library);
}

}  // namespace gojo
