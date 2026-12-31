#include "breakpoints.h"

#include "gojo_abi.h"

#include <regex>
#include <vector>

namespace {

struct Line {
    std::string text;
    bool in_string = false;  // starts inside a long string
    bool empty = false;      // has no code
};

// A statement or the head of a block, which may take several lines.
struct Statement {
    size_t first, last;  // lines
    std::string indent;
    std::string code;    // without comments, and with nothing in its strings
};

}  // namespace

static std::vector<Statement> read(const std::string &text, std::vector<Line> &lines) {
    std::vector<Statement> statements;
    std::string open;  // the quotes of a long string that hasn't ended
    int brackets = 0;
    bool goes_on = false;  // the statement does, in the next line
    for (size_t start = 0; start <= text.size();) {
        size_t end = std::min(text.find('\n', start), text.size());
        Line line{ text.substr(start, end - start), !open.empty() };
        start = end + 1;
        const std::string &t = line.text;
        size_t i = std::min(t.find_first_not_of(" \t\r"), t.size());
        line.empty = !line.in_string && (i == t.size() || t[i] == '#');
        if (!line.empty && !goes_on) {
            statements.push_back({ lines.size(), lines.size(), t.substr(0, i), "" });
        }
        bool escaped = false;  // the line ends in a backslash
        while (i < t.size() && !line.empty) {
            std::string &code = statements.back().code;
            if (!open.empty()) {
                if (t[i] == '\\') {
                    i += 2;
                } else if (t.compare(i, open.size(), open) == 0) {
                    i += open.size();
                    code += open;
                    open.clear();
                } else {
                    i++;
                }
                continue;
            }
            char c = t[i];
            if (c == '#') {
                break;
            }
            if (c == '"' || c == '\'') {
                open = t.compare(i, 3, std::string(3, c)) == 0 ? std::string(3, c) : std::string(1, c);
                code += open;
                i += open.size();
                continue;
            }
            brackets += c == '(' || c == '[' || c == '{' ? 1 : c == ')' || c == ']' || c == '}' ? -1 : 0;
            escaped = c == '\\' || (escaped && isspace((unsigned char)(c)));
            code += c;
            i++;
        }
        if (open.size() == 1) {
            open.clear();  // a mistake, which the compiler reports
        }
        if (!statements.empty() && (!line.empty || goes_on)) {
            statements.back().last = lines.size();
        }
        goes_on = !open.empty() || brackets > 0 || (line.empty ? goes_on : escaped);
        lines.push_back(std::move(line));
    }
    return statements;
}

static std::string first_word(const std::string &code) {
    size_t end = 0;
    while (end < code.size() && (isalnum((unsigned char)(code[end])) || code[end] == '_')) {
        end++;
    }
    return code.substr(0, end);
}

// Whether the statement is only the head of a block, which goes on in the lines after it.
static bool opens_block(const std::string &code) {
    size_t last = code.find_last_not_of(" \t\r");
    return last != std::string::npos && code[last] == ':';
}

std::string with_breakpoints(const std::string &path, const std::string &text) {
    static const std::regex script(R"(\((.*[^\w])?(Tool)?Script\b)");
    static const std::regex method(R"(def\s+(\w+)\s*(\[.*?\])?\s*\(\s*((mut|read|ref)\s+)?(self\b)?)");
    static const std::regex block(R"((if|while|for|try|with|def|struct|trait|comptime\s+(if|for))\b)");
    static const std::regex no_stop(R"((elif|else|except|finally|import|from)\b)");
    auto starts_with = [](const std::string &code, const std::regex &words) { return std::regex_search(code, words, std::regex_constants::match_continuous); };
    std::vector<Line> lines;
    std::vector<Statement> statements = read(text, lines);
    if (lines.size() >= GOJO_MOST_LINES) {
        return text;
    }

    std::string out;
    size_t next = 0;  // the first line that isn't in `out` yet
    int extra = 0;    // lines that were added and not made up for
    auto copy = [&](size_t end, const std::string &indent) {
        for (; next < end; next++) {
            const Line &line = lines[next];
            if (line.empty && extra > 0 && next + 1 < lines.size()) {
                extra--;
                continue;
            }
            out += (line.in_string || line.empty ? "" : indent) + line.text + (next + 1 < lines.size() ? "\n" : "");
        }
    };
    auto add = [&](const std::string &line) {
        out += line + "\n";
        extra++;
    };

    bool in_script = false, in_trait = false;
    for (size_t s = 0; s < statements.size(); s++) {
        const Statement &head = statements[s];
        copy(head.first, "");
        std::string word = first_word(head.code);
        if (head.indent.empty()) {
            in_script = word == "struct" && std::regex_search(head.code, script);
            in_trait = word == "trait";
        }
        std::smatch m;
        bool built_in = s > 0 && statements[s - 1].code.rfind("@always_inline(", 0) == 0;
        if (word != "def" || in_trait || built_in || !opens_block(head.code) || !std::regex_search(head.code, m, method, std::regex_constants::match_continuous)) {
            copy(head.last + 1, "");
            continue;
        }
        std::string name = m[1], self = in_script && m[5].matched && !head.indent.empty() ? ", self" : "";
        copy(head.last + 1, "");

        std::string deeper;    // what the body's lines get in front
        std::string inner;     // the indent of a function inside this one
        bool in_inner = false, decorated = false;
        while (s + 1 < statements.size() && statements[s + 1].indent.size() > head.indent.size()) {
            const Statement &line = statements[++s];
            copy(line.first, deeper);
            if (deeper.empty()) {
                if (line.code[0] == '"' || line.code[0] == '\'') {
                    copy(line.last + 1, "");  // the description
                    continue;
                }
                add(line.indent + "with gojo_running(\"" + path + "\", \"" + name + "\"" + self + ") as gojo_here:");
                deeper = line.indent.find('\t') != std::string::npos ? "\t" : "    ";
            }
            in_inner = in_inner && line.indent.size() > inner.size();
            if (!in_inner && !decorated && !starts_with(line.code, no_stop)) {
                std::string stop = deeper + line.indent + "gojo_here.stop(" + std::to_string(line.first + 1) + ")";
                if (line.code[0] == '@' || starts_with(line.code, block)) {
                    add(stop);
                } else {
                    Line &first = lines[line.first];
                    out += stop + "; " + first.text.substr(line.indent.size()) + (line.first + 1 < lines.size() ? "\n" : "");
                    next = line.first + 1;
                }
            }
            if (!in_inner) {
                decorated = line.code[0] == '@';
                if (first_word(line.code) == "def") {
                    in_inner = true;
                    inner = line.indent;
                }
            }
            copy(line.last + 1, deeper);
        }
    }
    copy(lines.size(), "");
    // At the end, where it moves no lines.
    return out + "\nfrom godot.breakpoints import running as gojo_running\n";
}
