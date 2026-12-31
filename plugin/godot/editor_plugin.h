#pragma once
#include "builder.h"
#include "export_plugin.h"
#include "highlighter.h"

#include <godot_cpp/classes/editor_plugin.hpp>

namespace gojo {

// Builds scripts while the editor is open, and shows the results in it.
class GojoEditorPlugin : public godot::EditorPlugin {
    GDCLASS(GojoEditorPlugin, godot::EditorPlugin)

public:
    // The last build's errors in a file, as ScriptLanguage's validate wants them.
    // Empty if `text` isn't what is saved, because their lines may no longer match.
    static godot::Array errors_in(const godot::String &path, const godot::String &text);
    // The library with the tool scripts that run now, or nothing.
    static godot::String loaded_library();

    void _enter_tree() override;
    void _exit_tree() override;
    void _process(double delta) override;
    bool _build() override { return builder->build_and_wait(); }  // Play waits for this

protected:
    static void _bind_methods();

private:
    void build_finished(bool ok);
    void add_icon();
    void update_tools();
    void run_tools();
    void allow_tools();

    bool offers_tools = false;
    uint64_t next_check = 0;  // milliseconds
    godot::Ref<GojoBuilder> builder;
    godot::Ref<GojoHighlighter> highlighter;
    godot::Ref<GojoExportPlugin> exporter;
};

}  // namespace gojo
