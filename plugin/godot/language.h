#pragma once
#include <godot_cpp/classes/script.hpp>
#include <godot_cpp/classes/script_language_extension.hpp>

namespace gojo {

class GojoLanguage : public godot::ScriptLanguageExtension {
    GDCLASS(GojoLanguage, godot::ScriptLanguageExtension)

    using Dict = godot::Dictionary;
    using Str = godot::String;
    using Strings = godot::PackedStringArray;
    using Dicts = godot::TypedArray<godot::Dictionary>;

public:
    static GojoLanguage *get();
    GojoLanguage();
    ~GojoLanguage();

    Str _get_name() const override { return "Mojo"; }
    void _init() override {}
    Str _get_type() const override { return "GojoScript"; }
    Str _get_extension() const override { return "mojo"; }
    void _finish() override {}
    Strings _get_reserved_words() const override;
    bool _is_control_flow_keyword(const Str &keyword) const override;
    Strings _get_comment_delimiters() const override;
    Strings _get_doc_comment_delimiters() const override { return {}; }
    Strings _get_string_delimiters() const override;
    godot::Ref<godot::Script> _make_template(const Str &text, const Str &class_name, const Str &base) const override;
    Dicts _get_built_in_templates(const godot::StringName &object) const override;
    bool _is_using_templates() override { return true; }
    Dict _validate(const Str &script, const Str &path, bool functions, bool errors, bool warnings, bool safe_lines) const override;
    Str _validate_path(const Str &path) const override { return {}; }
    godot::Object *_create_script() const override;
    bool _has_named_classes() const override { return false; }
    bool _supports_builtin_mode() const override { return false; }
    bool _supports_documentation() const override { return false; }
    bool _can_inherit_from_file() const override { return false; }
    int32_t _find_function(const Str &function, const Str &code) const override { return find_function(function, code); }
    Str _make_function(const Str &class_name, const Str &function, const Strings &args) const override;
    bool _can_make_function() const override { return true; }
    godot::Error _open_in_external_editor(const godot::Ref<godot::Script> &script, int32_t line, int32_t column) override { return godot::ERR_UNAVAILABLE; }
    bool _overrides_external_editor() override { return false; }
    godot::ScriptLanguage::ScriptNameCasing _preferred_file_name_casing() const override { return godot::ScriptLanguage::SCRIPT_NAME_CASING_SNAKE_CASE; }
    Dict _complete_code(const Str &code, const Str &path, godot::Object *owner) const override;
    Dict _lookup_code(const Str &code, const Str &symbol, const Str &path, godot::Object *owner) const override;
    Str _auto_indent_code(const Str &code, int32_t from, int32_t to) const override { return code; }
    void _add_global_constant(const godot::StringName &name, const godot::Variant &value) override {}
    void _add_named_global_constant(const godot::StringName &name, const godot::Variant &value) override {}
    void _remove_named_global_constant(const godot::StringName &name) override {}
    void _thread_enter() override {}
    void _thread_exit() override {}
    Str _debug_get_error() const override { return {}; }
    int32_t _debug_get_stack_level_count() const override { return 0; }
    int32_t _debug_get_stack_level_line(int32_t level) const override { return 0; }
    Str _debug_get_stack_level_function(int32_t level) const override { return {}; }
    Str _debug_get_stack_level_source(int32_t level) const override { return {}; }
    Dict _debug_get_stack_level_locals(int32_t level, int32_t subitems, int32_t depth) override { return {}; }
    Dict _debug_get_stack_level_members(int32_t level, int32_t subitems, int32_t depth) override { return {}; }
    void *_debug_get_stack_level_instance(int32_t level) override { return nullptr; }
    Dict _debug_get_globals(int32_t subitems, int32_t depth) override { return {}; }
    Str _debug_parse_stack_level_expression(int32_t level, const Str &expression, int32_t subitems, int32_t depth) override { return {}; }
    Dicts _debug_get_current_stack_info() override { return {}; }
    void _reload_all_scripts() override {}
    void _reload_scripts(const godot::Array &scripts, bool soft) override {}
    void _reload_tool_script(const godot::Ref<godot::Script> &script, bool soft) override {}
    Strings _get_recognized_extensions() const override;
    Dicts _get_public_functions() const override { return {}; }
    Dict _get_public_constants() const override { return {}; }
    Dicts _get_public_annotations() const override { return {}; }
    void _profiling_start() override {}
    void _profiling_stop() override {}
    void _profiling_set_save_native_calls(bool enable) override {}
    int32_t _profiling_get_accumulated_data(godot::ScriptLanguageExtensionProfilingInfo *info, int32_t max) override { return 0; }
    int32_t _profiling_get_frame_data(godot::ScriptLanguageExtensionProfilingInfo *info, int32_t max) override { return 0; }
    void _frame() override;
    bool _handles_global_class_type(const Str &type) const override { return type == "GojoScript"; }
    Dict _get_global_class_name(const Str &path) const override;

    // A template's text with its struct and node type filled in.
    static Str fill_template(const Str &text, const Str &file_name, const Str &base);
    // A new method for a signal to call, indented like the script's code. Arguments are as in "area:Area2D".
    static godot::String make_handler(const godot::String &name, const godot::PackedStringArray &args, const godot::String &code);
    // The line where a script's method starts, or -1.
    static int32_t find_function(const godot::String &name, const godot::String &code);

protected:
    static void _bind_methods();
};

}  // namespace gojo
