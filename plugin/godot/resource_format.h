#pragma once
#include <godot_cpp/classes/resource_format_loader.hpp>
#include <godot_cpp/classes/resource_format_saver.hpp>

namespace gojo {

class GojoLoader : public godot::ResourceFormatLoader {
    GDCLASS(GojoLoader, godot::ResourceFormatLoader)

public:
    godot::PackedStringArray _get_recognized_extensions() const override;
    bool _handles_type(const godot::StringName &type) const override;
    godot::String _get_resource_type(const godot::String &path) const override;
    godot::Variant _load(const godot::String &path, const godot::String &original_path, bool sub_threads, int32_t cache_mode) const override;

protected:
    static void _bind_methods() {}
};

class GojoSaver : public godot::ResourceFormatSaver {
    GDCLASS(GojoSaver, godot::ResourceFormatSaver)

public:
    godot::Error _save(const godot::Ref<godot::Resource> &resource, const godot::String &path, uint32_t flags) override;
    bool _recognize(const godot::Ref<godot::Resource> &resource) const override;
    godot::PackedStringArray _get_recognized_extensions(const godot::Ref<godot::Resource> &resource) const override;

protected:
    static void _bind_methods() {}
};

}  // namespace gojo
