#include "complete.h"

#include "callbacks.h"

#include "highlight.h"

#include <algorithm>
#include <set>
#include <string_view>

using std::string;
using std::string_view;

static bool digit(char c) { return c >= '0' && c <= '9'; }
static bool word(char c) { return digit(c) || (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || c == '_' || (unsigned char)(c) > 127; }

static string_view trim(string_view s) {
    while (!s.empty() && (s.front() == ' ' || s.front() == '\t')) {
        s.remove_prefix(1);
    }
    while (!s.empty() && (s.back() == ' ' || s.back() == '\t' || s.back() == '\r')) {
        s.remove_suffix(1);
    }
    return s;
}

static bool starts(string_view s, string_view with) { return s.substr(0, with.size()) == with; }

static size_t indent_of(string_view line) { return std::min(line.find_first_not_of(" \t"), line.size()); }

static size_t word_end(string_view s, size_t i) {
    while (i < s.size() && word(s[i])) {
        i++;
    }
    return i;
}

// The place after the bracket that closes the one at `i`, or npos if there is none.
static size_t closed(string_view s, size_t i) {
    int depth = 0;
    char quote = 0;
    for (; i < s.size(); i++) {
        char c = s[i];
        if (quote) {
            if (c == '\\') {
                i++;
            } else if (c == quote) {
                quote = 0;
            }
        } else if (c == '"' || c == '\'') {
            quote = c;
        } else if (c == '(' || c == '[' || c == '{') {
            depth++;
        } else if ((c == ')' || c == ']' || c == '}') && --depth == 0) {
            return i + 1;
        }
    }
    return string_view::npos;
}

// Splits at commas that aren't inside brackets. The parts point into `s`, which has to outlive them.
static std::vector<string_view> split(string_view s) {
    std::vector<string_view> out;
    size_t start = 0;
    for (size_t i = 0; i <= s.size(); i++) {
        if (i == s.size() || s[i] == ',') {
            if (!trim(s.substr(start, i - start)).empty()) {
                out.push_back(trim(s.substr(start, i - start)));
            }
            start = i + 1;
        } else if (s[i] == '(' || s[i] == '[' || s[i] == '{' || s[i] == '"' || s[i] == '\'') {
            size_t end = s[i] == '"' || s[i] == '\'' ? s.find(s[i], i + 1) : closed(s, i) - 1;
            i = std::min(end, s.size() - 1);  // closed's npos also ends here
        }
    }
    return out;
}

static std::vector<string_view> lines_of(string_view code) {
    std::vector<string_view> out;
    for (size_t start = 0; start <= code.size();) {
        size_t end = std::min(code.find('\n', start), code.size());
        out.push_back(code.substr(start, end - start));
        start = end + 1;
    }
    return out;
}

static string replace_words(const string &text, const std::unordered_map<string, string> &with) {
    string out;
    for (size_t i = 0; i < text.size();) {
        size_t end = word_end(text, i);
        if (end == i) {
            out += text[i++];
            continue;
        }
        string name = text.substr(i, end - i);
        auto found = with.find(name);
        if (name == "Self" && end < text.size() && text[end] == '.') {
            end++;  // Self.T means T
        } else {
            out += found == with.end() ? name : found->second;
        }
        i = end;
    }
    return out;
}

// --- Reading declarations

static string clean_type(string_view type) {
    type = trim(type);
    type = trim(type.substr(0, type.find(" where ")));
    if (starts(type, "ref[")) {
        size_t end = closed(type, 3);
        type = end == string_view::npos ? "" : trim(type.substr(end));
    }
    return string(type);
}

// Reads "name[T: X](parameters) -> Type" from after "def ".
static Member read_def(string_view text) {
    Member m;
    m.kind = Member::Method;
    size_t i = word_end(text, 0);
    m.name = string(text.substr(0, i));
    std::unordered_map<string, string> handles;
    if (i < text.size() && text[i] == '[') {
        size_t end = closed(text, i);
        if (end == string_view::npos) {
            return m;
        }
        for (string_view part : split(text.substr(i + 1, end - i - 2))) {
            string name(part.substr(0, word_end(part, 0)));
            if (name.empty()) {
                continue;
            }
            m.type_names.push_back(name);
            // The API takes any texture as [T0: Texture2DMethods]; show that as Texture2D.
            string_view bound = trim(part.substr(std::min(part.find(':') + 1, part.size())));
            if (bound.size() > 7 && bound.substr(bound.size() - 7) == "Methods") {
                handles[name] = string(bound.substr(0, bound.size() - 7));
            }
        }
        i = end;
    }
    if (i >= text.size() || text[i] != '(') {
        return m;
    }
    size_t end = closed(text, i);
    string_view inside = end == string_view::npos ? text.substr(i + 1) : text.substr(i + 1, end - i - 2);
    for (string_view part : split(inside)) {
        string_view name = part.substr(0, part.find(':'));
        if (name.size() >= 4 && name.substr(name.size() - 4) == "self" && (name.size() == 4 || name[name.size() - 5] == ' ')) {
            continue;
        }
        m.parameters += (m.parameters.empty() ? "" : ", ") + string(part);
    }
    m.parameters = replace_words(m.parameters, handles);
    if (end != string_view::npos) {
        string_view rest = text.substr(end);
        size_t arrow = rest.find("->");
        m.raises = rest.substr(0, arrow).find("raises") != string_view::npos;
        size_t colon = rest.rfind(':');
        if (arrow != string_view::npos) {
            m.type = clean_type(rest.substr(arrow + 2, colon == string_view::npos || colon < arrow ? string_view::npos : colon - arrow - 2));
        }
    }
    return m;
}

static Member read_field(string_view text, Member::Kind kind) {
    text = text.substr(0, text.find('#'));  // a comment, or text in a default, which isn't needed
    Member m;
    m.kind = kind;
    m.name = string(text.substr(0, word_end(text, 0)));
    size_t colon = text.find(':'), equals = text.find('=');
    if (colon != string_view::npos && colon < equals) {
        m.type = clean_type(text.substr(colon + 1, equals == string_view::npos ? equals : equals - colon - 1));
    }
    return m;
}

std::vector<string> split_list(const string &text) {
    std::vector<string> out;
    for (string_view part : split(text)) {
        out.emplace_back(part);
    }
    return out;
}

string declared_type(const string &text) { return read_field(text, Member::Field).type; }

void read_api(Api &api, const string &code) {
    std::vector<string_view> lines = lines_of(code);
    TypeInfo *type = nullptr;
    size_t inside = 0;  // the indent of the type's members, once known
    bool is_static = false;
    string_view text_quote;  // of a triple-quoted string that is open
    for (size_t n = 0; n < lines.size(); n++) {
        string_view line = lines[n], text = trim(line);
        size_t at = 0;
        bool was_text = !text_quote.empty();
        while (true) {
            size_t next = text_quote.empty() ? std::min(line.find("\"\"\"", at), line.find("'''", at)) : line.find(text_quote, at);
            if (next == string_view::npos) {
                break;
            }
            text_quote = text_quote.empty() ? line.substr(next, 3) : string_view();
            at = next + 3;
        }
        if (was_text || text.empty() || text[0] == '#') {
            continue;
        }
        size_t indent = indent_of(line);
        if (indent == 0) {
            type = nullptr;
            bool is_trait = starts(text, "trait ");
            if (is_trait || starts(text, "struct ")) {
                text = trim(text.substr(is_trait ? 6 : 7));
                size_t i = word_end(text, 0);
                type = &api.types[string(text.substr(0, i))];
                *type = TypeInfo();
                type->is_trait = is_trait;
                inside = 0;
                for (char open : { '[', '(' }) {
                    size_t end = i < text.size() && text[i] == open ? closed(text, i) : string_view::npos;
                    if (end != string_view::npos) {
                        for (string_view part : split(text.substr(i + 1, end - i - 2))) {
                            part.remove_prefix(part[0] == '*' ? 1 : 0);  // as in Signal[*Ts]
                            string name(part.substr(0, word_end(part, 0)));
                            (open == '[' ? type->type_names : type->bases).push_back(name);
                        }
                        i = end;
                    }
                }
                continue;
            }
            size_t colon = text.find(": ");
            if (starts(text, "prelude: ") || (starts(text, "std.") && colon != string_view::npos)) {
                std::vector<string> &names = api.modules[string(text.substr(0, colon))];
                for (size_t i = colon + 2; i < text.size();) {
                    size_t end = std::min(text.find(' ', i), text.size());
                    names.push_back(string(text.substr(i, end - i)));
                    i = end + 1;
                }
                continue;
            }
        } else if (type && !inside) {
            inside = indent;
        }
        if (indent != 0 && (!type || indent != inside)) {
            continue;
        }
        if (starts(text, "def ")) {
            int line_number = int(n) + 1;
            string joined(text.substr(4));
            size_t open = joined.find('(');
            // A long signature goes on over the next lines.
            for (int more = 0; open != string::npos && closed(joined, open) == string::npos && more < 20 && n + 1 < lines.size(); more++) {
                string_view next = trim(lines[n + 1]);
                if (starts(next, "def ") || starts(next, "struct ")) {
                    break;
                }
                joined += " " + string(next);
                n++;
            }
            Member m = read_def(trim(joined));
            m.line = line_number;
            m.is_static = is_static;
            if (!m.name.empty()) {
                (type ? type->members : api.functions).push_back(std::move(m));
            }
        } else if (type && starts(text, "var ")) {
            type->members.push_back(read_field(trim(text.substr(4)), Member::Field));
            type->members.back().line = int(n) + 1;
        } else if (type && starts(text, "comptime ")) {
            type->members.push_back(read_field(trim(text.substr(9)), Member::Constant));
        }
        is_static = text == "@staticmethod";
    }
}

void read_nodes(Api &api, const string &code) {
    std::vector<string> &names = api.modules["game.nodes"];
    for (const string &name : names) {
        api.types.erase(name);
    }
    names.clear();
    Api read;
    read_api(read, code);
    for (auto &[name, type] : read.types) {
        type.is_script = true;
        std::vector<Member> members;
        for (Member &m : type.members) {  // a field is a __getattr__ for its name, and a __setattr__
            size_t quote = m.parameters.find('"');
            if (m.name == "__getattr__" && quote != string::npos) {
                m.kind = Member::Field;
                m.name = m.parameters.substr(quote + 1, m.parameters.find('"', quote + 1) - quote - 1);
                m.parameters.clear();
            }
            if (m.name != "__setattr__") {
                members.push_back(std::move(m));
            }
        }
        type.members = std::move(members);
        names.push_back(name);
        api.types[name] = std::move(type);
    }
}

static bool ends_with(string_view s, string_view end) { return s.size() >= end.size() && s.substr(s.size() - end.size()) == end; }

std::vector<string> methods_in(const string &code) {
    Api read;
    read_api(read, code);
    std::map<int, string> found;
    for (const Member &f : read.functions) {
        found[f.line] = f.name;
    }
    for (const auto &[name, type] : read.types) {
        bool is_script = std::any_of(type.bases.begin(), type.bases.end(), [](const string &base) { return base == "Script" || base == "ToolScript"; });
        for (const Member &m : type.members) {
            if (m.kind == Member::Method) {
                found[m.line] = is_script ? m.name : name + "." + m.name;
            }
        }
    }
    std::vector<string> names;
    for (const auto &[line, name] : found) {
        names.push_back(name + ":" + std::to_string(line));
    }
    return names;
}

static string module_at(const string &path) {
    string module = "game." + path.substr(0, path.rfind(".mojo"));
    std::replace(module.begin(), module.end(), '/', '.');
    return ends_with(module, ".__init__") ? module.substr(0, module.size() - 9) : module;
}

void read_project(Api &api, const std::vector<std::pair<string, string>> &files) {
    for (const auto &old : api.project) {
        api.modules.erase(old.first);
    }
    api.project.clear();
    for (const auto &[path, code] : files) {
        string module = module_at(path);
        Api &read = api.project[module];
        read_api(read, code);
        std::vector<string> &names = api.modules[module];
        for (auto &[name, type] : read.types) {
            names.push_back(name);
        }
        for (const Member &f : read.functions) {
            names.push_back(f.name + "(");
        }
        for (string_view line : lines_of(code)) {
            if (starts(line, "comptime ")) {
                names.emplace_back(line.substr(9, word_end(line, 9) - 9));
            }
        }
        names.erase(std::remove_if(names.begin(), names.end(), [](const string &name) { return name.empty() || name[0] == '_' || name == "main("; }), names.end());
    }
}

// The full name of a module as written in an import: `.lib` is next to the file at `path`.
static string full_module(string_view written, const string &path) {
    size_t dots = std::min(written.find_first_not_of('.'), written.size());
    if (dots == 0 || path.empty()) {
        return string(written);
    }
    string folder = module_at(path);
    for (size_t i = 0; i < dots; i++) {
        folder = folder.substr(0, folder.rfind('.'));
    }
    return folder + (dots < written.size() ? "." : "") + string(written.substr(dots));
}

// --- Working out types

namespace {

// What an expression is: a value of a type, a type itself, or a function not yet called.
struct Value {
    string type;
    bool is_type = false;
    const Member *function = nullptr;
    string owner;  // the type the function belongs to
};

class Reader {
public:
    Reader(const Api &api, const string &code, size_t cursor, const string &path)
        : api(api), lines(lines_of(code)) {
        read_api(script, code);
        for (string_view line : lines) {
            add_import(line, path);
        }
        row = size_t(std::count(code.begin(), code.begin() + long(cursor), '\n'));
        // The def and struct around the cursor.
        size_t indent = indent_of(lines[row]);
        def = struct_row = lines.size();
        for (size_t i = row + 1; i-- > 0;) {
            string_view text = trim(lines[i]);
            size_t here = indent_of(lines[i]);
            if (text.empty() || (i != row && here >= indent)) {
                continue;
            }
            if (i != row && def == lines.size() && starts(text, "def ")) {
                def = i;
            } else if (i != row && starts(text, "struct ")) {
                struct_row = i;
                struct_name = string(text.substr(7, word_end(text, 7) - 7));
                break;
            }
            if (i != row) {
                indent = here;
            }
            if (indent == 0 && i != row) {
                break;
            }
        }
    }

    // Adds what a line imports from the project's own modules, as if the script had it.
    void add_import(string_view line, const string &path) {
        size_t import = line.find(" import ");
        if (!starts(line, "from ") || import == string_view::npos) {
            return;
        }
        auto found = api.project.find(full_module(trim(line.substr(5, import - 5)), path));
        if (found == api.project.end()) {
            return;
        }
        const Api &module = found->second;
        for (auto [name, type] : module.types) {  // the others too, because its methods may return them
            type.is_script = true;
            script.types.emplace(name, std::move(type));
        }
        for (string_view name : split(line.substr(import + 8, line.find('#') - import - 8))) {
            size_t as = name.find(" as ");
            string own(trim(name.substr(0, as))), here(as == string_view::npos ? name : trim(name.substr(as + 4)));
            auto type = module.types.find(own);
            if (type != module.types.end()) {
                script.types.insert_or_assign(here, type->second);
            }
            for (Member f : module.functions) {
                if (f.name == own || (own == "*" && f.name[0] != '_')) {
                    f.name = own == "*" ? f.name : here;
                    f.line = 0;
                    script.functions.push_back(std::move(f));
                }
            }
        }
        if (trim(line.substr(import + 8)) == "*") {
            for (const auto &[name, type] : module.types) {
                script.types.insert_or_assign(name, type);
            }
        }
    }

    const TypeInfo *info(const string &type) const {
        string name = type.substr(0, type.find('['));
        for (const Api *a : { static_cast<const Api *>(&script), &api }) {
            auto found = a->types.find(name);
            if (found != a->types.end()) {
                return &found->second;
            }
        }
        // Float32 and the like are written differently in Mojo's library, but share their methods.
        static const std::set<string> floats = { "Float16", "Float32", "Real" };
        static const std::set<string> ints = { "Int8", "Int16", "Int32", "Int64", "UInt", "UInt8", "UInt16", "UInt32", "UInt64", "Byte" };
        return floats.count(name) ? info("Float64") : ints.count(name) ? info("Int") : nullptr;
    }

    // Every member, with a type's own before those it inherits.
    template <typename F>
    void each_member(const string &type, F &&use, int depth = 0) const {
        const TypeInfo *t = info(type);
        if (!t || depth > 40) {
            return;
        }
        for (const Member &m : t->members) {
            use(m);
        }
        for (const string &base : t->bases) {
            each_member(base, use, depth + 1);
        }
    }

    const Member *member(const string &type, string_view name) const {
        const Member *found = nullptr;
        each_member(type, [&](const Member &m) {
            if (!found && m.name == name) {
                found = &m;
            }
        });
        return found;
    }

    const Member *constructor(const string &type) const {
        const Member *found = nullptr;
        if (const TypeInfo *t = info(type)) {
            for (const Member &m : t->members) {
                if (m.name == "__init__" && m.parameters.find('*') == string::npos && (!found || m.parameters.size() > found->parameters.size())) {
                    found = &m;
                }
            }
        }
        return found && !found->parameters.empty() ? found : nullptr;
    }

    // A type with the names it was given filled in: value() of Optional[Node] returns Node, not T.
    string filled(const string &text, const string &owner) const {
        std::unordered_map<string, string> with = { { "Self", owner } };
        const TypeInfo *t = info(owner);
        size_t open = owner.find('[');
        if (t && open != string::npos && owner.back() == ']') {
            std::vector<string_view> given = split(string_view(owner).substr(open + 1, owner.size() - open - 2));
            for (size_t i = 0; i < given.size() && i < t->type_names.size(); i++) {
                with[t->type_names[i]] = string(given[i]);
            }
        }
        return replace_words(text, with);
    }

    string element(const string &type) const {
        size_t open = type.find('[');
        if (type == "String" || open == string::npos || type.back() != ']') {
            return type == "String" ? "String" : "";
        }
        std::vector<string_view> given = split(string_view(type).substr(open + 1, type.size() - open - 2));
        return given.empty() ? "" : string(starts(type, "Dict[") && given.size() > 1 ? given[1] : given[0]);
    }

    // The type of a name where the cursor is: the last assignment above it wins.
    string variable(string_view name, size_t until, int depth) const {
        if (depth > 12) {
            return "";
        }
        if (def < lines.size()) {
            for (size_t i = std::min(until, lines.size()); i-- > def + 1;) {
                string_view text = trim(lines[i]);
                bool loop = starts(text, "for ");
                if (loop || starts(text, "var ") || starts(text, "ref ")) {
                    text = trim(text.substr(4));
                }
                size_t end = word_end(text, 0);
                if (text.substr(0, end) != name) {
                    continue;
                }
                string_view rest = trim(text.substr(end));
                if (loop && starts(rest, "in ")) {
                    rest = trim(rest.substr(3));
                    if (starts(rest, "range(")) {
                        return "Int";
                    }
                    if (!rest.empty() && rest.back() == ':') {
                        rest.remove_suffix(1);
                    }
                    string type = value(rest, i, depth + 1).type;
                    // Going through a Dict gives its keys.
                    return starts(type, "Dict[") ? string(split(string_view(type).substr(5))[0]) : element(type);
                }
                if (starts(rest, ":")) {
                    return read_field(text, Member::Field).type;
                }
                if (starts(rest, "=") && !starts(rest, "==")) {
                    return value(rest.substr(1), i, depth + 1).type;
                }
            }
            string signature;
            for (size_t i = def; i < lines.size() && i < def + 20; i++) {
                signature += string(trim(lines[i])) + " ";
                size_t open = signature.find('(');
                if (open != string::npos && closed(signature, open) != string::npos) {
                    break;
                }
            }
            Member header = read_def(string_view(signature).substr(4));
            for (string_view part : split(header.parameters)) {
                for (string_view how : { "mut ", "var ", "ref ", "out ", "deinit " }) {
                    if (starts(part, how)) {
                        part = trim(part.substr(how.size()));
                    }
                }
                if (part.substr(0, word_end(part, 0)) == name) {
                    return read_field(part, Member::Field).type;
                }
            }
        }
        return "";
    }

    // Reads an expression from its start: a name or a literal, then .member, (...) and [...].
    // What follows is only looked at to tell a comparison from a sum.
    Value value(string_view text, size_t until, int depth = 0) const {
        text = trim(text);
        if (text.empty() || depth > 12) {
            return {};
        }
        if (starts(text, "not ")) {
            return { "Bool" };
        }
        if (text[0] == '-') {
            return value(text.substr(1), until, depth + 1);
        }
        Value v;
        size_t i = 0;
        if (text[0] == '"' || text[0] == '\'') {
            v.type = "String";
            bool is_long = text.substr(0, 3) == string(3, text[0]);
            i = is_long ? text.find(text.substr(0, 3), 3) : 1;
            while (!is_long && i < text.size() && text[i] != text[0]) {
                i += text[i] == '\\' ? 2 : 1;
            }
            i = i == string_view::npos ? text.size() : i + (is_long ? 3 : 1);
        } else if (digit(text[0])) {
            while (i < text.size() && (word(text[i]) || text[i] == '.')) {
                i++;
            }
            v.type = text.substr(0, i).find('.') == string_view::npos ? "Int" : "Float64";
        } else if (text[0] == '(' || text[0] == '[') {
            size_t end = closed(text, 0);
            if (end == string_view::npos) {
                return {};
            }
            string_view inside = text.substr(1, end - 2);
            if (text[0] == '(') {
                v = value(inside, until, depth + 1);
            } else {
                std::vector<string_view> parts = split(inside);
                string first = parts.empty() ? "" : value(parts[0], until, depth + 1).type;
                v.type = "List[" + first + "]";
            }
            i = end;
        } else {
            i = word_end(text, 0);
            if (i == 0) {
                return {};
            }
            v = name(text.substr(0, i), until, depth);
            // These return what they are given.
            static const std::set<string_view> same = { "abs", "min", "max", "sin", "cos", "tan", "sqrt", "floor", "ceil", "round", "clamp" };
            if (v.type.empty() && !v.function && same.count(text.substr(0, i)) && i < text.size() && text[i] == '(') {
                size_t end = closed(text, i);
                if (end != string_view::npos) {
                    std::vector<string_view> parts = split(text.substr(i + 1, end - i - 2));
                    v.type = parts.empty() ? "" : value(parts[0], until, depth + 1).type;
                    i = end;
                }
            }
        }
        string owner = v.type;
        string types_given;
        while (i < text.size()) {
            if (text[i] == '.') {
                size_t end = word_end(text, i + 1);
                const Member *m = member(v.type, text.substr(i + 1, end - i - 1));
                if (!m) {
                    return {};
                }
                owner = v.type;
                types_given.clear();
                v = m->kind == Member::Method ? Value{ "", false, m, owner } : Value{ filled(m->type, owner) };
                i = end;
            } else if (text[i] == '[' || text[i] == '(') {
                size_t end = closed(text, i);
                if (end == string_view::npos) {
                    return {};
                }
                string inside(text.substr(i + 1, end - i - 2));
                if (text[i] == '[') {
                    if (v.function) {
                        types_given = inside;
                    } else if (v.is_type) {
                        v.type += "[" + inside + "]";
                    } else {
                        const Member *get = element(v.type).empty() ? member(v.type, "__getitem__") : nullptr;
                        v.type = get ? filled(get->type, v.type) : element(v.type);
                    }
                } else if (v.function) {
                    std::unordered_map<string, string> with;
                    std::vector<string_view> given = split(types_given);
                    for (size_t n = 0; n < given.size() && n < v.function->type_names.size(); n++) {
                        with[v.function->type_names[n]] = string(given[n]);
                    }
                    v = { filled(replace_words(v.function->type, with), owner) };
                } else if (v.is_type) {
                    v.is_type = false;
                } else {
                    return {};
                }
                i = end;
            } else {
                break;
            }
        }
        string_view rest = trim(text.substr(std::min(i, text.size())));
        for (string_view compare : { "==", "!=", "<", ">", "and ", "or ", "in ", "is ", "not " }) {
            if (starts(rest, compare)) {
                return { "Bool" };
            }
        }
        return v;
    }

    Value name(string_view name, size_t until, int depth) const {
        if (name == "self" || name == "Self") {
            return { struct_name, name == "Self" };
        }
        if (name == "True" || name == "False") {
            return { "Bool" };
        }
        string type = variable(name, until, depth);
        if (!type.empty()) {
            return { type };
        }
        if (info(string(name))) {
            return { string(name), true };
        }
        for (const Member &f : script.functions) {
            if (f.name == name) {
                return { "", false, &f };
            }
        }
        if (name == "len" || name == "ord") {
            static const Member length = { Member::Method, "len", "Int", "value", {}, false };
            return { "", false, &length };
        }
        return {};
    }

    const Api &api;
    Api script;
    std::vector<string_view> lines;
    size_t row = 0;         // of the cursor
    size_t def, struct_row;  // or lines.size()
    string struct_name;
};

}  // namespace

// --- Suggesting

// Where the expression that ends at the end of `text` starts, as in: x = a.b(c)[0]
static size_t expression_start(string_view text) {
    size_t i = text.size();
    while (i > 0) {
        char c = text[i - 1];
        if (word(c) || c == '.') {
            i--;
        } else if (c == ')' || c == ']') {
            // Look for the bracket that opens it, from the left, so that strings are read right.
            size_t open = string_view::npos;
            for (size_t j = 0; j < i; j++) {
                if (text[j] == '"' || text[j] == '\'') {
                    size_t end = j + 1;
                    while (end < i && text[end] != text[j]) {
                        end += text[end] == '\\' ? 2 : 1;
                    }
                    j = end;
                } else if ((text[j] == '(' || text[j] == '[') && closed(text.substr(0, i), j) == i) {
                    open = j;
                    break;
                }
            }
            if (open == string_view::npos) {
                return i;
            }
            i = open;
        } else if (c == '"' || c == '\'') {
            size_t open = i - 1;
            while (open > 0 && text[open - 1] != c) {
                open--;
            }
            return open > 0 ? open - 1 : i;
        } else {
            break;
        }
    }
    return i;
}

// Whether a name could be what is being typed: its letters are in it, in order.
static bool fits(string_view typed, string_view name) {
    size_t i = 0;
    auto lower = [](char c) { return c >= 'A' && c <= 'Z' ? char(c + 32) : c; };
    for (char c : name) {
        if (i < typed.size() && lower(c) == lower(typed[i])) {
            i++;
        }
    }
    return i == typed.size();
}


Completion complete(const Api &api, const string &code, size_t cursor, const string &path) {
    Completion out;
    if (cursor > code.size()) {
        return out;
    }
    size_t line_start = cursor == 0 ? 0 : code.rfind('\n', cursor - 1) + 1;
    string_view before = string_view(code).substr(line_start, cursor - line_start);

    // In a string or a comment, one more character would belong to it too.
    char32_t open = 0;
    std::u32string line;
    for (size_t i = 0; i < cursor; i++) {
        if (code[i] == '\n') {
            highlight(line, open);
            line.clear();
        } else {
            line += char32_t((unsigned char)(code[i]));
        }
    }
    line += U' ';
    std::vector<Token> tokens = highlight(line, open);
    if (!tokens.empty() && size_t(tokens.back().start + tokens.back().length) == line.size() &&
            (tokens.back().color == CodeColor::String || tokens.back().color == CodeColor::Comment)) {
        return out;
    }

    size_t typed_start = before.size();
    while (typed_start > 0 && word(before[typed_start - 1])) {
        typed_start--;
    }
    string_view typed = before.substr(typed_start), left = trim(before.substr(0, typed_start));
    std::set<string> seen;
    auto add = [&](Suggestion::Kind kind, string name, string insert) {
        if (!name.empty() && fits(typed, name) && seen.insert(name).second) {
            out.suggestions.push_back({ kind, std::move(name), std::move(insert) });
        }
    };
    auto add_listed = [&](const string &name, bool call) {  // from Api::modules
        bool function = name.back() == '(';
        string plain = function ? name.substr(0, name.size() - 1) : name;
        add(function ? Suggestion::Function : name[0] >= 'A' && name[0] <= 'Z' ? Suggestion::Class : Suggestion::Constant, plain, call ? name : plain);
    };
    auto add_types = [&](const Api &from) {
        for (const auto &type : from.types) {
            if (!ends_with(type.first, "Methods") && type.first[0] != '_' && !type.second.is_script) {
                add(Suggestion::Class, type.first, type.first);
            }
        }
    };

    // Imports.
    if (starts(left, "from ") || left == "from" || left == "import" || starts(left, "import ")) {
        size_t import = left.find(" import");
        if (starts(left, "from ") && import != string_view::npos) {
            string module(trim(left.substr(5, import - 5)));
            auto found = api.modules.find(full_module(module, path));
            if (module == "godot") {
                add_types(api);
            } else if (found != api.modules.end()) {
                for (const string &name : found->second) {
                    add_listed(name, false);
                }
            }
            return out;
        }
        if (ends_with(left, "std.")) {
            for (const auto &module : api.modules) {
                if (starts(module.first, "std.")) {
                    add(Suggestion::Word, module.first.substr(4), module.first.substr(4));
                }
            }
        } else if (ends_with(left, ".")) {  // a folder or file of the project
            string written(trim(left.substr(left.rfind(' ') + 1)));
            bool only_dots = written.find_first_not_of('.') == string::npos;
            string folder = full_module(only_dots ? written : written.substr(0, written.size() - 1), path) + ".";
            if (folder == "game.") {
                add(Suggestion::Word, "nodes", "nodes");  // which the first build makes
            }
            for (const auto &module : api.modules) {
                if (starts(module.first, folder)) {
                    string name = module.first.substr(folder.size(), module.first.find('.', folder.size()) - folder.size());
                    add(Suggestion::Word, name, name);
                }
            }
        } else if (left == "from" || left == "import") {
            add(Suggestion::Word, "game", "game");
            add(Suggestion::Word, "godot", "godot");
            add(Suggestion::Word, "std", "std");
        }
        return out;
    }

    Reader reader(api, code, cursor, path);

    // A new name. These are the methods that Godot calls.
    size_t last_start = left.size();
    while (last_start > 0 && word(left[last_start - 1])) {
        last_start--;
    }
    string_view last = left.substr(last_start);
    if (last == "def") {
        const TypeInfo *type = reader.info(reader.struct_name);
        if (type && std::any_of(type->bases.begin(), type->bases.end(), [](const string &base) { return base == "Script" || base == "ToolScript"; })) {
            auto node = std::find_if(type->members.begin(), type->members.end(), [](const Member &m) { return m.kind == Member::Field && m.name == "node"; });
            for (const Callback &callback : callbacks_of(node == type->members.end() ? "Node" : node->type)) {
                if (std::none_of(type->members.begin(), type->members.end(), [&](const Member &m) { return m.name == callback.name; })) {
                    add(Suggestion::Function, callback.name, callback.signature().substr(4) + ":");
                }
            }
        }
        return out;
    }
    if (last == "var" || last == "struct" || last == "trait" || last == "comptime" || last == "for") {
        return out;
    }

    // The call around the cursor. It may have started on a line above.
    size_t from = cursor;
    for (size_t row = reader.row, back = 0; back < 10 && row > 0 && from > 0; back++, row--) {
        from = code.rfind('\n', from - 1);
        if (from == string::npos) {
            from = 0;
            break;
        }
    }
    string_view nearby = string_view(code).substr(from, cursor - from);
    std::vector<size_t> opened;
    std::vector<size_t> commas;
    for (size_t i = 0; i < nearby.size(); i++) {
        char c = nearby[i];
        if (c == '"' || c == '\'') {
            size_t end = i + 1;
            while (end < nearby.size() && nearby[end] != c && nearby[end] != '\n') {
                end += nearby[end] == '\\' ? 2 : 1;
            }
            i = end;
        } else if (c == '#') {
            i = std::min(nearby.find('\n', i), nearby.size());
        } else if (c == '(' || c == '[' || c == '{') {
            opened.push_back(i);
            commas.push_back(0);
        } else if ((c == ')' || c == ']' || c == '}') && !opened.empty()) {
            opened.pop_back();
            commas.pop_back();
        } else if (c == ',' && !commas.empty()) {
            commas.back()++;
        }
    }
    if (!opened.empty() && nearby[opened.back()] == '(') {
        string_view call = nearby.substr(0, opened.back());
        size_t call_line = call.rfind('\n') + 1;
        call = call.substr(call_line);
        string_view callee = call.substr(expression_start(call));
        bool defines = ends_with(trim(call.substr(0, expression_start(call))), "def");
        Value v = defines || callee.empty() ? Value() : reader.value(callee, reader.row);
        const Member *f = v.function ? v.function : v.is_type ? reader.constructor(v.type) : nullptr;
        if (f) {
            out.hint = (v.function ? f->name : v.type) + "(";
            string parameters = f->parameters;
            if (starts(v.owner, "Signal[") && f->name == "emit") {  // takes what the signal sends
                parameters = v.owner.substr(7, v.owner.size() - 8);
            }
            std::vector<string_view> parts = split(parameters);
            for (size_t i = 0; i < parts.size(); i++) {
                out.hint += i ? ", " : "";
                if (i == commas.back()) {
                    out.argument = out.hint.size();
                    out.argument_end = out.argument + parts[i].size();
                }
                out.hint += string(parts[i]);
            }
            out.hint += v.function && !f->type.empty() ? ") -> " + f->type : ")";
        }
    }

    // Members.
    if (!left.empty() && left.back() == '.' && typed_start > 0 && before[typed_start - 1] == '.') {
        string_view chain = before.substr(0, typed_start - 1);
        chain = chain.substr(expression_start(chain));
        if (chain.empty() || digit(chain[0])) {
            return out;
        }
        Value v = reader.value(chain, reader.row);
        if (v.type.empty()) {
            return out;
        }
        bool own = v.type == reader.struct_name;
        reader.each_member(v.type, [&](const Member &m) {
            if (starts(m.name, "__") || (m.name[0] == '_' && !own) || v.is_type != (m.is_static || m.kind == Member::Constant)) {
                return;
            }
            if (m.kind == Member::Method) {
                add(Suggestion::Function, m.name, m.name + (m.parameters.empty() ? "()" : "("));
            } else {
                add(m.kind == Member::Field ? Suggestion::Member : Suggestion::Constant, m.name, m.name);
            }
        });
        return out;
    }

    // Names: the nearest first.
    if (reader.def < reader.lines.size()) {
        Member header = read_def(trim(reader.lines[reader.def]).substr(4));
        for (string_view part : split(header.parameters)) {
            string_view name = part.substr(0, part.find(':'));
            size_t start = name.rfind(' ');
            name = start == string_view::npos ? name : name.substr(start + 1);
            add(Suggestion::Variable, string(name), string(name));
        }
        for (size_t i = reader.def + 1; i < reader.row; i++) {
            string_view text = trim(reader.lines[i]);
            bool declared = starts(text, "var ") || starts(text, "ref ") || starts(text, "for ");
            text = declared ? trim(text.substr(4)) : text;
            size_t end = word_end(text, 0);
            string_view rest = trim(text.substr(end));
            if (end > 0 && !digit(text[0]) && (declared || (starts(rest, "=") && !starts(rest, "==")))) {
                add(Suggestion::Variable, string(text.substr(0, end)), string(text.substr(0, end)));
            }
        }
    }
    for (size_t i = 0; i < reader.lines.size(); i++) {
        string_view text = reader.lines[i];
        if (i == reader.row || text.empty() || !word(text[0])) {
            continue;
        }
        size_t import = text.find(" import ");
        if (starts(text, "from ") && import != string_view::npos) {
            auto module = api.modules.find(full_module(trim(text.substr(5, import - 5)), path));
            for (string_view name : split(text.substr(import + 8, text.find('#') - import - 8))) {
                size_t as = name.find(" as ");
                string plain(as == string_view::npos ? name : trim(name.substr(as + 4)));
                bool all = plain == "*";
                if (module != api.modules.end()) {
                    for (const string &listed : module->second) {
                        if (all || listed == plain || listed == plain + "(") {
                            add_listed(listed, true);
                        }
                    }
                }
                if (!all) {
                    add(Suggestion::Class, plain, plain);
                }
            }
        } else {
            text = starts(text, "comptime ") || starts(text, "var ") ? trim(text.substr(text.find(' '))) : text;
            size_t end = word_end(text, 0);
            string_view rest = trim(text.substr(end));
            if (starts(rest, ":") || (starts(rest, "=") && !starts(rest, "=="))) {
                add(Suggestion::Constant, string(text.substr(0, end)), string(text.substr(0, end)));
            }
        }
    }
    for (const Member &f : reader.script.functions) {
        add(Suggestion::Function, f.name, f.name + (f.parameters.empty() ? "()" : "("));
    }
    for (const auto *words : { &mojo_keywords(), &mojo_control_flow() }) {
        for (const string &name : *words) {
            add(Suggestion::Word, name, name);
        }
    }
    add_types(reader.script);
    if (code.find("from godot import *") != string::npos) {
        add_types(api);
    }
    auto prelude = api.modules.find("prelude");
    if (prelude != api.modules.end()) {
        for (const string &name : prelude->second) {
            add_listed(name, true);
        }
    }
    return out;
}
