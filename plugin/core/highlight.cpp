#include "highlight.h"

#include <algorithm>

const std::vector<std::string> &mojo_keywords() {
    static const std::vector<std::string> words = { "def", "struct", "trait", "var", "ref", "comptime", "import", "from", "as", "in", "is",
        "and", "or", "not", "out", "mut", "deinit", "raises", "where", "lambda", "self", "Self", "True", "False", "None" };
    return words;
}

const std::vector<std::string> &mojo_control_flow() {
    static const std::vector<std::string> words = { "if", "elif", "else", "for", "while", "break", "continue", "return", "try", "except",
        "finally", "raise", "with", "pass" };
    return words;
}

static bool digit(char32_t c) { return c >= '0' && c <= '9'; }
static bool letter(char32_t c) { return (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || c == '_' || c > 127; }
static bool quote(char32_t c) { return c == '"' || c == '\''; }

static bool contains(const std::vector<std::string> &words, const std::string &word) {
    return std::find(words.begin(), words.end(), word) != words.end();
}

static bool triple(std::u32string_view line, size_t i, char32_t c) { return line.substr(i, 3) == std::u32string(3, c); }

// The end of a string whose contents start at `i`. A long one may stay open.
static size_t string_end(std::u32string_view line, size_t i, char32_t c, bool is_long, char32_t &open) {
    open = is_long ? c : 0;
    while (i < line.size()) {
        if (line[i] == '\\') {
            i += 2;
        } else if (is_long ? triple(line, i, c) : line[i] == c) {
            open = 0;
            return i + (is_long ? 3 : 1);
        } else {
            i++;
        }
    }
    return line.size();
}

std::vector<Token> highlight(std::u32string_view line, char32_t &open) {
    std::vector<Token> out;
    size_t i = 0;
    auto add = [&](size_t end, CodeColor color) {
        out.push_back({ int(i), int(end - i), color });
        i = end;
    };
    if (open && !line.empty()) {
        add(string_end(line, 0, open, true, open), CodeColor::String);
    }
    std::string before;  // the word before this one, to know definitions
    while (i < line.size()) {
        char32_t c = line[i];
        size_t end = i + 1;
        if (c == ' ' || c == '\t') {
            i++;
        } else if (c == '#') {
            add(line.size(), CodeColor::Comment);
        } else if (quote(c)) {
            bool is_long = triple(line, i, c);
            add(string_end(line, i + (is_long ? 3 : 1), c, is_long, open), CodeColor::String);
        } else if (digit(c) || (c == '.' && end < line.size() && digit(line[end]))) {
            bool hex = c == '0' && end < line.size() && (line[end] == 'x' || line[end] == 'X');
            while (end < line.size() && (digit(line[end]) || letter(line[end]) || line[end] == '.' ||
                    ((line[end] == '-' || line[end] == '+') && !hex && (line[end - 1] == 'e' || line[end - 1] == 'E')))) {
                end++;
            }
            add(end, CodeColor::Number);
        } else if (letter(c) || (c == '@' && end < line.size() && letter(line[end]))) {
            while (end < line.size() && (letter(line[end]) || digit(line[end]))) {
                end++;
            }
            std::string word;
            for (char32_t x : line.substr(i, end - i)) {
                word += x < 128 ? char(x) : '?';
            }
            bool member = i > 0 && line[i - 1] == '.';
            bool called = end < line.size() && line[end] == '(';
            if (word.size() <= 2 && end < line.size() && quote(line[end]) && word.find_first_not_of("rRbBfFtT") == std::string::npos) {
                bool is_long = triple(line, end, line[end]);  // a prefix, as in r"\d"
                add(string_end(line, end + (is_long ? 3 : 1), line[end], is_long, open), CodeColor::String);
            } else if (c == '@') {
                add(end, CodeColor::Annotation);
            } else if (!member && contains(mojo_control_flow(), word)) {
                add(end, CodeColor::ControlFlow);
            } else if (!member && contains(mojo_keywords(), word)) {
                add(end, CodeColor::Keyword);
            } else if (before == "def") {
                add(end, CodeColor::Definition);
            } else if (c >= 'A' && c <= 'Z') {
                add(end, CodeColor::Type);
            } else {
                add(end, called ? CodeColor::Call : member ? CodeColor::Member : CodeColor::Text);
            }
            before = word;
        } else {
            add(end, CodeColor::Symbol);
        }
    }
    return out;
}
