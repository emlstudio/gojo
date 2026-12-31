#pragma once
#include "description.h"
#include "options.h"

#include <godot_cpp/classes/script_extension.hpp>
#include <godot_cpp/classes/script_language.hpp>

#include <filesystem>
#include <mutex>
#include <unordered_map>

namespace gojo {

// A .mojo file as a Godot script resource.
class GojoScript : public godot::ScriptExtension {
    GDCLASS(GojoScript, godot::ScriptExtension)

public:
    godot::String loaded_from;  // relative to res://

    // Where the script is now, relative to res://.
    godot::String file() const { return get_path().is_empty() ? loaded_from : get_path().trim_prefix("res://"); }

    // Shows every script's fields as they are in the newest build. For the editor.
    static void refresh_all();

    // After the editor loaded or closed tool scripts: gives their nodes the running script in place of
    // Godot's placeholder, and the other way round for scripts that stopped being tool scripts.
    static void reattach();

    // This script in the newest build, or null.
    const ScriptInfo *info() const;
    // Its fields in the newest build and, in the editor, those that its file has gained since. While the
    // scripts have errors these can't be built, but a scene may already have values for them.
    std::vector<Field> fields() const;
    // Whether it is one of the fields that only the file has.
    bool waits_for_build(const godot::StringName &field) const;
    // The same, but null if this process can't run it: in the editor only tool scripts run.
    const ScriptInfo *runnable() const;

    bool _editor_can_reload_from_file() override { return true; }
    void _placeholder_erased(void *placeholder) override;
    bool _can_instantiate() const override;
    godot::Ref<godot::Script> _get_base_script() const override { return {}; }
    godot::StringName _get_global_name() const override;
    bool _inherits_script(const godot::Ref<godot::Script> &script) const override { return false; }
    godot::StringName _get_instance_base_type() const override;
    void *_instance_create(godot::Object *object) const override;
    void *_placeholder_instance_create(godot::Object *object) const override;
    bool _instance_has(godot::Object *object) const override;
    bool _has_source_code() const override { return !source.is_empty(); }
    godot::String _get_source_code() const override { return source; }
    void _set_source_code(const godot::String &code) override { source = code; }
    godot::Error _reload(bool keep_state) override { return godot::OK; }
    godot::StringName _get_doc_class_name() const override { return {}; }
    godot::TypedArray<godot::Dictionary> _get_documentation() const override { return {}; }
    godot::String _get_class_icon_path() const override;
    bool _has_method(const godot::StringName &method) const override;
    bool _has_static_method(const godot::StringName &method) const override { return false; }
    godot::Dictionary _get_method_info(const godot::StringName &method) const override;
    bool _is_tool() const override { return runnable() != nullptr; }
    bool _is_valid() const override { return true; }
    bool _is_abstract() const override { return false; }
    godot::ScriptLanguage *_get_language() const override;
    bool _has_script_signal(const godot::StringName &signal) const override;
    godot::TypedArray<godot::Dictionary> _get_script_signal_list() const override;
    bool _has_property_default_value(const godot::StringName &property) const override;
    godot::Variant _get_property_default_value(const godot::StringName &property) const override;
    void _update_exports() override;
    godot::TypedArray<godot::Dictionary> _get_script_method_list() const override;
    godot::TypedArray<godot::Dictionary> _get_script_property_list() const override;
    int32_t _get_member_line(const godot::StringName &member) const override;
    godot::Dictionary _get_constants() const override { return {}; }
    godot::TypedArray<godot::StringName> _get_members() const override { return {}; }
    // Until a build says which fields there are, placeholders keep whatever the scene has.
    bool _is_placeholder_fallback_enabled() const override { return info() == nullptr; }
    godot::Variant _get_rpc_config() const override { return {}; }

protected:
    static void _bind_methods() {}

private:
    void update(void *placeholder) const;

    mutable std::unordered_map<void *, uint64_t> placeholders;  // this script on nodes in the editor, and the nodes' IDs
    godot::String source;

    // What is in the file, read again when it changes.
    void read_file() const;
    ScriptHead written_head() const;
    mutable ScriptHead head;
    mutable std::mutex written_lock;
    mutable std::vector<Field> written;
    mutable std::filesystem::file_time_type written_at;
};

}  // namespace gojo
