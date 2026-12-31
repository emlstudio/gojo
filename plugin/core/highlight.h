#pragma once
#include <string>
#include <string_view>
#include <vector>

// Finds what to colour in Mojo code, a line at a time.
enum class CodeColor { Text, Keyword, ControlFlow, String, Comment, Number, Symbol, Call, Definition, Type, Member, Annotation };

struct Token {
    int start;  // in characters
    int length;
    CodeColor color;
};

// `open` is the quote of a triple-quoted string that is still open: ", ' or 0. It is read for
// the start of the line, and set for the end.
std::vector<Token> highlight(std::u32string_view line, char32_t &open);

const std::vector<std::string> &mojo_keywords();       // all but the ones below
const std::vector<std::string> &mojo_control_flow();
