#pragma once
#include "builder.h"

#include <godot_cpp/classes/editor_export_platform.hpp>
#include <godot_cpp/classes/editor_export_plugin.hpp>

namespace gojo {

// Puts the compiled scripts, and the parts of Mojo they need, into exported games.
class GojoExportPlugin : public godot::EditorExportPlugin {
    GDCLASS(GojoExportPlugin, godot::EditorExportPlugin)

public:
    godot::Ref<GojoBuilder> builder;

    // Fills a folder with the current build's library and what it loads, ready to be copied into an app.
    // Returns what went wrong, or nothing.
    static godot::String prepare(const godot::String &folder);

    godot::String _get_name() const override { return "Gojo"; }
    bool _supports_platform(const godot::Ref<godot::EditorExportPlatform> &) const override { return true; }
    void _export_begin(const godot::PackedStringArray &features, bool is_debug, const godot::String &path, uint32_t flags) override;
    void _export_file(const godot::String &path, const godot::String &type, const godot::PackedStringArray &features) override;

protected:
    static void _bind_methods() {}

private:
    void stop(const godot::String &problem);
};

}  // namespace gojo
