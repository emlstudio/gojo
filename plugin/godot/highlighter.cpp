#include "highlighter.h"

#include <godot_cpp/classes/class_db_singleton.hpp>
#include <godot_cpp/classes/editor_interface.hpp>
#include <godot_cpp/classes/editor_settings.hpp>
#include <godot_cpp/classes/text_edit.hpp>

using namespace godot;

namespace gojo {

PackedStringArray GojoHighlighter::_get_supported_languages() const {
    PackedStringArray names;
    names.push_back("Mojo");
    return names;
}

Ref<EditorSyntaxHighlighter> GojoHighlighter::_create() const {
    Ref<GojoHighlighter> made;
    made.instantiate();
    return made;
}

void GojoHighlighter::_update_cache() {
    Ref<EditorSettings> settings = EditorInterface::get_singleton()->get_editor_settings();
    auto color = [&](const char *name) -> godot::Color { return settings->get_setting(String("text_editor/theme/highlighting/") + name); };
    colors.clear();
    // In the order of CodeColor.
    for (const char *name : { "text_color", "keyword_color", "control_flow_keyword_color", "string_color", "comment_color", "number_color",
                 "symbol_color", "function_color", "gdscript/function_definition_color", "user_type_color", "member_variable_color",
                 "gdscript/annotation_color" }) {
        colors.push_back(color(name));
    }
    base_type = color("base_type_color");
    engine_type = color("engine_type_color");
}

godot::Color GojoHighlighter::color_of(const Token &token, const String &line) const {
    if (token.color == CodeColor::Type) {
        String name = line.substr(token.start, token.length);
        static const PackedStringArray basic = String("Int UInt Int8 Int16 Int32 Int64 UInt8 UInt16 UInt32 UInt64 Byte Float16 Float32 "
                "Float64 Bool String StringSlice StringLiteral SIMD DType List Dict Set Tuple Optional Span Error").split(" ");
        if (basic.has(name)) {
            return base_type;
        }
        if (ClassDBSingleton::get_singleton()->class_exists(name)) {
            return engine_type;
        }
    }
    return colors[size_t(token.color)];
}

static std::u32string_view view(const String &text) { return { text.ptr(), size_t(text.length()) }; }

Dictionary GojoHighlighter::_get_line_syntax_highlighting(int32_t line) const {
    Dictionary out;
    TextEdit *edit = get_text_edit();
    if (!edit || colors.empty() || line < 0 || line >= edit->get_line_count()) {
        return out;
    }
    if (open.empty() || version != edit->get_version()) {
        open.assign(1, 0);
        version = edit->get_version();
    }
    while (open.size() <= size_t(line)) {
        String text = edit->get_line(int32_t(open.size()) - 1);
        char32_t state = open.back();
        highlight(view(text), state);
        open.push_back(state);
    }
    String text = edit->get_line(line);
    char32_t state = open[size_t(line)];
    for (const Token &token : highlight(view(text), state)) {
        Dictionary entry;
        entry["color"] = color_of(token, text);
        out[token.start] = entry;
    }
    return out;
}

}  // namespace gojo
