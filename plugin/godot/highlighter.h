#pragma once
#include "highlight.h"

#include <godot_cpp/classes/editor_syntax_highlighter.hpp>

namespace gojo {

// Colours Mojo in the script editor, with the colours from the editor's settings.
class GojoHighlighter : public godot::EditorSyntaxHighlighter {
    GDCLASS(GojoHighlighter, godot::EditorSyntaxHighlighter)

public:
    godot::String _get_name() const override { return "Mojo"; }
    // Godot picks the highlighter that names the script's language.
    godot::PackedStringArray _get_supported_languages() const override;
    godot::Ref<godot::EditorSyntaxHighlighter> _create() const override;
    godot::Dictionary _get_line_syntax_highlighting(int32_t line) const override;
    void _update_cache() override;

protected:
    static void _bind_methods() {}

private:
    godot::Color color_of(const Token &token, const godot::String &line) const;

    std::vector<godot::Color> colors;  // by CodeColor
    godot::Color base_type, engine_type;
    // The open string at the start of each line, for this version of the text.
    mutable std::vector<char32_t> open;
    mutable uint32_t version = 0;
};

}  // namespace gojo
