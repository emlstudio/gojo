#include "options.h"

#include "complete.h"

#include <algorithm>
#include <map>
#include <regex>
#include <set>
#include <sstream>

struct Option {
    int hint;
    std::vector<std::string> types;  // that it is for
    size_t arguments;                // at least
};

static const std::map<std::string, Option> OPTIONS = {
    { "export_range", { 1, { "Int", "Float64" }, 2 } },
    { "export_enum", { 2, { "Int", "String" }, 1 } },
    { "export_exp_easing", { 4, { "Float64" }, 0 } },
    { "export_flags", { 6, { "Int" }, 1 } },
    { "export_flags_2d_render", { 7, { "Int" }, 0 } },
    { "export_flags_2d_physics", { 8, { "Int" }, 0 } },
    { "export_flags_2d_navigation", { 9, { "Int" }, 0 } },
    { "export_flags_3d_render", { 10, { "Int" }, 0 } },
    { "export_flags_3d_physics", { 11, { "Int" }, 0 } },
    { "export_flags_3d_navigation", { 12, { "Int" }, 0 } },
    { "export_flags_avoidance", { 37, { "Int" }, 0 } },
    { "export_file", { 13, { "String" }, 0 } },
    { "export_dir", { 14, { "String" }, 0 } },
    { "export_global_file", { 15, { "String" }, 0 } },
    { "export_global_dir", { 16, { "String" }, 0 } },
    { "export_multiline", { 18, { "String" }, 0 } },
    { "export_placeholder", { 20, { "String" }, 1 } },
    { "export_color_no_alpha", { 21, { "Color" }, 0 } },
};
static const std::map<std::string, int> HEADINGS = { { "export_group", 64 }, { "export_category", 128 }, { "export_subgroup", 256 } };

struct Annotation {
    std::string name;
    std::vector<std::string> arguments;  // without quotes
    int line;                            // from 1
};

static std::vector<std::string> lines_in(const std::string &text) {
    std::vector<std::string> lines;
    std::istringstream in(text);
    for (std::string line; std::getline(in, line);) {
        lines.push_back(line);
    }
    return lines;
}

static bool only_comment(const std::string &line) {
    size_t start = line.find_first_not_of(" \t\r");
    return start == std::string::npos || line[start] == '#';
}

// The annotation in a line's comment. False if there is none.
static bool read_annotation(const std::string &line, int number, Annotation &out) {
    static const std::regex form(R"(^[^#]*#\s*@(\w+)\s*(\((.*)\))?.*$)");
    std::smatch m;
    if (!std::regex_match(line, m, form)) {
        return false;
    }
    out = { m[1], {}, number };
    for (std::string argument : split_list(m[3])) {
        bool quoted = argument.size() > 1 && (argument[0] == '"' || argument[0] == '\'') && argument.back() == argument[0];
        out.arguments.push_back(quoted ? argument.substr(1, argument.size() - 2) : argument);
    }
    return true;
}

// Those that belong to what is in a line: in the comments above it, and behind it.
static std::vector<Annotation> annotations_of(const std::vector<std::string> &lines, int line) {
    std::vector<Annotation> found;
    Annotation next;
    for (int n = line; n >= 1 && (n == line || only_comment(lines[size_t(n) - 1])); n--) {
        if (read_annotation(lines[size_t(n) - 1], n, next)) {
            found.push_back(next);
        }
    }
    std::reverse(found.begin(), found.end());
    return found;
}

static std::string joined(const std::vector<std::string> &parts, const char *between) {
    std::string out;
    for (const std::string &part : parts) {
        out += (out.empty() ? "" : between) + part;
    }
    return out;
}

// Sets the option on the field, or says why it can't.
static std::string apply(const Annotation &a, ScriptField &field) {
    auto heading = HEADINGS.find(a.name);
    if (heading != HEADINGS.end()) {
        if (a.arguments.empty()) {
            return "@" + a.name + " needs a name, in quotes";
        }
        field.headings.push_back({ heading->second, a.arguments[0] });
        return "";
    }
    if (a.name == "export") {
        return "";  // every field is shown anyway
    }
    if (a.name == "export_storage") {
        field.storage = true;
        return "";
    }
    auto option = OPTIONS.find(a.name);
    if (option == OPTIONS.end()) {
        return "Gojo doesn't know @" + a.name;
    }
    const Option &o = option->second;
    std::string type = field.type;
    while (type.rfind("List[", 0) == 0 && type.back() == ']') {
        type = type.substr(5, type.size() - 6);
    }
    if (!std::count(o.types.begin(), o.types.end(), type)) {
        return "@" + a.name + " is for " + joined(o.types, " or ") + ", but " + field.name + " is " + field.type;
    }
    if (a.arguments.size() < o.arguments) {
        return "@" + a.name + " needs at least " + std::to_string(o.arguments) + (o.arguments == 1 ? " argument" : " arguments");
    }
    static const std::regex number(R"([-+]?(\d+\.?\d*|\.\d+)(e[-+]?\d+)?)");
    if (a.name == "export_range" && !(std::regex_match(a.arguments[0], number) && std::regex_match(a.arguments[1], number))) {
        return "@export_range takes only plain numbers, such as (0, 100)";
    }
    field.hint = o.hint;
    field.hint_string = joined(a.arguments, ",");
    return "";
}

// The script's name in api.types, or nothing.
static std::string script_in(const Api &api) {
    for (const auto &[name, type] : api.types) {
        if (std::any_of(type.bases.begin(), type.bases.end(), [](const std::string &base) { return base == "Script" || base == "ToolScript"; })) {
            return name;
        }
    }
    return "";
}

std::vector<ScriptField> script_fields(const std::string &text, std::vector<Diagnostic> *warnings) {
    Api api;
    read_api(api, text);
    std::string script = script_in(api);
    if (script.empty()) {
        return {};
    }
    std::vector<std::string> lines = lines_in(text);
    std::vector<ScriptField> fields;
    std::set<int> used;
    auto warn = [&](int line, const std::string &message) {
        if (warnings) {
            warnings->push_back({ "", line, 1, message, true });
        }
    };
    for (const Member &m : api.types[script].members) {
        if (m.kind != Member::Field || m.name == "node" || m.type.rfind("Signal[", 0) == 0) {
            continue;
        }
        ScriptField field;
        field.name = m.name;
        field.type = m.type;
        field.line = m.line;
        for (const Annotation &a : annotations_of(lines, m.line)) {
            if (a.name.rfind("exp", 0) != 0) {
                continue;
            }
            used.insert(a.line);
            std::string problem = apply(a, field);
            if (!problem.empty()) {
                warn(a.line, problem);
            }
        }
        fields.push_back(std::move(field));
    }
    Annotation a;
    for (size_t n = 0; warnings && n < lines.size(); n++) {
        if (only_comment(lines[n]) && !used.count(int(n) + 1) && read_annotation(lines[n], int(n) + 1, a) && a.name.rfind("export", 0) == 0) {
            warn(a.line, "@" + a.name + " isn't above a field, so it does nothing");
        }
    }
    return fields;
}

ScriptHead script_head(const std::string &text) {
    Api api;
    read_api(api, text);
    ScriptHead head;
    head.name = script_in(api);
    if (head.name.empty()) {
        return head;
    }
    const TypeInfo &type = api.types[head.name];
    head.tool = std::count(type.bases.begin(), type.bases.end(), "ToolScript");
    for (const Member &m : type.members) {
        if (m.kind == Member::Field && m.name == "node") {
            head.base = m.type;
        }
    }
    std::vector<std::string> lines = lines_in(text);
    const std::regex declaration("struct\\s+" + head.name + "\\b.*");
    for (size_t n = 0; n < lines.size(); n++) {
        if (std::regex_match(lines[n], declaration)) {
            head.line = int(n) + 1;
            for (const Annotation &a : annotations_of(lines, head.line)) {
                head.global = head.global || a.name == "global_class";
                head.icon = a.name == "icon" && !a.arguments.empty() ? a.arguments[0] : head.icon;
            }
            break;
        }
    }
    return head;
}

// Sets what one word of an @rpc says, or tells why it can't. `taken` has the kinds of words so far.
static std::string apply(const std::string &word, Rpc &rpc, std::set<std::string> &taken) {
    std::string kind;
    if (word == "any_peer" || word == "authority") {
        rpc.any_peer = word == "any_peer";
        kind = "\"any_peer\" and \"authority\"";
    } else if (word == "call_local" || word == "call_remote") {
        rpc.call_local = word == "call_local";
        kind = "\"call_local\" and \"call_remote\"";
    } else if (word == "unreliable" || word == "unreliable_ordered" || word == "reliable") {
        rpc.transfer = word == "unreliable" ? 0 : word == "unreliable_ordered" ? 1 : 2;
        kind = "\"reliable\", \"unreliable\" and \"unreliable_ordered\"";
    } else if (!word.empty() && word.size() < 4 && std::all_of(word.begin(), word.end(), [](unsigned char c) { return isdigit(c); })) {
        rpc.channel = std::stoi(word);
        kind = "a channel's number";
    } else {
        return "@rpc doesn't know \"" + word + "\": it takes \"any_peer\" or \"authority\", \"call_local\" or \"call_remote\", \"reliable\", \"unreliable\" or \"unreliable_ordered\", and a channel's number";
    }
    return taken.insert(kind).second ? "" : kind[0] == 'a' ? "@rpc takes only one channel" : "@rpc takes only one of " + kind;
}

std::map<int, Rpc> script_rpcs(const std::string &text, const std::string &script, std::vector<Diagnostic> &warnings) {
    std::map<int, Rpc> rpcs;
    if (text.find("@rpc") == std::string::npos) {
        return rpcs;
    }
    Api api;
    read_api(api, text);
    std::vector<std::string> lines = lines_in(text);
    std::set<int> used;
    for (const Member &m : api.types[script].members) {
        for (const Annotation &a : m.kind == Member::Method ? annotations_of(lines, m.line) : std::vector<Annotation>()) {
            if (a.name != "rpc") {
                continue;
            }
            used.insert(a.line);
            Rpc &rpc = rpcs[m.line];
            rpc = Rpc();
            rpc.on = true;
            std::set<std::string> taken;
            for (const std::string &word : a.arguments) {
                std::string problem = apply(word, rpc, taken);
                if (!problem.empty()) {
                    warnings.push_back({ "", a.line, 1, problem, true });
                }
            }
        }
    }
    Annotation a;
    for (size_t n = 0; n < lines.size(); n++) {
        if (only_comment(lines[n]) && !used.count(int(n) + 1) && read_annotation(lines[n], int(n) + 1, a) && a.name == "rpc") {
            warnings.push_back({ "", a.line, 1, "@rpc isn't above a method, so it does nothing", true });
        }
    }
    return rpcs;
}
