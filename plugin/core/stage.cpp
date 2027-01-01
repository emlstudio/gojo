#include "stage.h"

#include "breakpoints.h"
#include "callbacks.h"
#include "complete.h"

#include <algorithm>
#include <regex>
#include <set>

struct Entry {
    std::string path, name, base, text;
    int line;
    bool tool;  // runs in the editor too
    std::vector<ScriptMethod> methods;
    std::vector<ScriptSignal> signals;
    std::vector<Member> fields;  // that other scripts can use
};

static bool importable(const std::string &path) {
    static const std::set<std::string> keywords = { "and", "as", "break", "comptime", "continue", "def", "elif", "else", "except", "finally", "for",
        "from", "global", "if", "import", "in", "is", "not", "or", "pass", "raise", "ref", "return", "struct", "trait", "try", "var", "while", "with" };
    static const std::regex name(R"([A-Za-z_]\w*)");
    std::string stem = path.substr(0, path.size() - 5);  // without .mojo
    size_t start = 0;
    while (start <= stem.size()) {
        size_t end = std::min(stem.find('/', start), stem.size());
        std::string part = stem.substr(start, end - start);
        if (!std::regex_match(part, name) || keywords.count(part)) {
            return false;
        }
        start = end + 1;
    }
    return true;
}

static int line_at(const std::string &text, size_t position) { return 1 + int(std::count(text.begin(), text.begin() + position, '\n')); }

// Types that Gojo can pass, besides classes and Lists: Mojo's own, and those in the godot package.
static const std::set<std::string> OWN = { "Bool", "Int", "Float64", "String", "UInt8" };
static const std::set<std::string> VALUES = { "Vector2", "Vector2i", "Rect2", "Rect2i", "Vector3", "Vector3i", "Transform2D", "Vector4", "Vector4i", "Plane",
    "Quaternion", "AABB", "Basis", "Transform3D", "Projection", "Color", "RID", "Variant", "Dictionary", "Callable" };

// What a List holds, or the type itself: Node for List[List[Node]].
static std::string innermost(std::string type) {
    while (type.rfind("List[", 0) == 0 && type.back() == ']') {
        type = type.substr(5, type.size() - 6);
    }
    return type;
}

// The callbacks that every script has from the trait Script. Others are methods like any other,
// which Godot calls too if they are as it expects.
static const std::set<std::string> INHERITED = { "ready", "process", "physics_process", "input", "unhandled_input", "gui_input", "draw", "enter_tree", "exit_tree" };

static bool can_pass(const std::string &type, const Api &script, const std::set<std::string> &classes) {
    std::string inside = innermost(type);
    return OWN.count(inside) || ((VALUES.count(inside) || classes.count(inside)) && !script.types.count(inside));
}

// Other names that start with _ are private. Godot suggests these for methods that signals call.
static bool for_signal(const std::string &name) { return name.rfind("_on_", 0) == 0; }

std::vector<ScriptMethod> script_methods(const std::string &text, const std::string &script, const std::set<std::string> &classes,
        std::vector<Diagnostic> &warnings) {
    Api api;
    read_api(api, text);
    auto passes = [&](const std::string &type) { return can_pass(type, api, classes); };
    std::vector<ScriptMethod> methods;
    std::vector<Callback> callbacks;
    for (const Member &m : api.types[script].members) {
        if (m.kind == Member::Field && m.name == "node") {
            callbacks = callbacks_of(m.type);
        }
    }
    std::set<std::string> seen;
    std::map<int, Rpc> rpcs = script_rpcs(text, script, warnings);
    auto no_rpc = [&](const Member &m, const std::string &why) {
        if (rpcs.count(m.line)) {
            warnings.push_back({ "", m.line, 1, "@rpc does nothing for " + m.name + ", because " + why, true });
        }
    };
    for (const Member &m : api.types[script].members) {
        if (m.kind != Member::Method) {
            continue;
        }
        if (m.is_static || (m.name[0] == '_' && !for_signal(m.name))) {
            no_rpc(m, m.is_static ? "it is static" : "names that start with _ are private");
            continue;
        }
        ScriptMethod method{ m.name, {}, {}, m.type == "None" ? "" : m.type, m.line };
        std::string problem = !m.type_names.empty() ? "it has type parameters" : m.raises ? "it raises" : "";
        for (const std::string &parameter : split_list(m.parameters)) {
            std::string type = declared_type(parameter);
            std::string how = parameter.substr(0, parameter.find(' '));
            if (how == "mut" || how == "ref" || how == "out" || how == "deinit" || parameter[0] == '*' || parameter[0] == '/') {
                problem = "of its argument `" + parameter + "`";
            } else if (problem.empty() && !passes(type)) {
                problem = "Gojo can't pass a " + type;
            }
            method.types.push_back(type);
            // A default may use names that only this script has, so only plain values are passed on.
            static const std::regex plain_default(R"(.*=\s*(-?\d+(\.\d+)?|"[^"\\]*"|True|False)\s*)");
            std::string name = parameter.substr(0, parameter.find(':'));
            size_t start = name.find_last_of(' ');
            name = start == std::string::npos ? name : name.substr(start + 1);
            size_t equals = parameter.find('=');
            bool keep = equals != std::string::npos && std::regex_match(parameter, plain_default);
            method.parameters.push_back(name + ": " + type + (keep ? " " + parameter.substr(equals) : ""));
        }
        bool all = true;  // from here on, every argument has a default
        for (size_t i = method.parameters.size(); i-- > 0;) {
            size_t equals = method.parameters[i].find(" = ");
            all = all && equals != std::string::npos;
            if (!all && equals != std::string::npos) {
                method.parameters[i].erase(equals);
            }
        }
        if (problem.empty() && !method.returns.empty() && !passes(method.returns)) {
            problem = "Gojo can't pass a " + method.returns;
        }
        auto callback = std::find_if(callbacks.begin(), callbacks.end(), [&](const Callback &c) { return c.name == m.name; });
        if (callback != callbacks.end()) {
            std::vector<std::string> wanted;
            for (const std::string &parameter : callback->parameters) {
                wanted.push_back(declared_type(parameter));
            }
            method.callback = problem.empty() && method.types == wanted && method.returns == callback->returns;
            if (!method.callback) {
                bool own = !INHERITED.count(m.name);
                warnings.push_back({ "", m.line, 1, (own ? "Godot won't call this " + m.name + " by itself: for that it has" : "Godot can't call this " + m.name + ": it has") + " to be `" + callback->signature() + "`", true });
                if (!own || !problem.empty()) {
                    continue;
                }
            }
        } else if (!problem.empty()) {
            no_rpc(m, problem);
            if (m.name.rfind("on_", 0) == 0 || for_signal(m.name)) {
                warnings.push_back({ "", m.line, 1, m.name + " can't be called by a signal, because " + problem, true });
            }
            continue;
        }
        if (rpcs.count(m.line)) {
            method.rpc = rpcs[m.line];
        }
        if (seen.insert(m.name).second) {  // of several with one name, calls by name reach the first
            methods.push_back(std::move(method));
        }
    }
    return methods;
}

std::vector<ScriptSignal> script_signals(const std::string &text, const std::string &script, const std::set<std::string> &classes,
        std::vector<Diagnostic> &warnings) {
    Api api;
    read_api(api, text);
    std::vector<ScriptSignal> signals;
    for (const Member &m : api.types[script].members) {
        if (m.kind != Member::Field || m.type.rfind("Signal[", 0) != 0) {
            continue;
        }
        ScriptSignal signal{ m.name, split_list(m.type.substr(7, m.type.size() - 8)) };
        auto odd = std::find_if(signal.types.begin(), signal.types.end(), [&](const std::string &type) { return !can_pass(type, api, classes); });
        if (odd != signal.types.end()) {
            warnings.push_back({ "", m.line, 1, "the signal " + m.name + " can't be sent, because Gojo can't pass a " + *odd, true });
        } else {
            signals.push_back(std::move(signal));
        }
    }
    return signals;
}

// The fields that other scripts can use: public, and of types that Gojo can pass.
static std::vector<Member> shared_fields(const std::string &text, const std::string &script, const std::set<std::string> &classes) {
    Api api;
    read_api(api, text);
    std::vector<Member> fields;
    for (const Member &m : api.types[script].members) {
        bool smaller = m.type == "Float32" || m.type == "Int32";
        if (m.kind == Member::Field && m.name != "node" && m.name[0] != '_' && (smaller || can_pass(m.type, api, classes))) {
            fields.push_back(m);
        }
    }
    return fields;
}

// The handles of the scripts, by name, with the Godot class of each script's node.
using Handles = std::map<std::string, std::string>;

// A type as Godot knows it.
static std::string godot_type(const std::string &type, const Handles &handles) {
    std::string inside = innermost(type);
    auto handle = handles.find(inside);
    return handle == handles.end() ? type : std::string(type).replace(type.find(inside), inside.size(), handle->second);
}

static std::string types_json(const std::vector<std::string> &types, const Handles &handles) {
    std::string out;
    for (const std::string &type : types) {
        out += (out.empty() ? "\"" : ", \"") + godot_type(type, handles) + "\"";
    }
    return "\"types\": [" + out + "]";
}

// The methods and signals as part of the description's JSON.
static std::string calls_json(const Entry &script, const Handles &handles) {
    std::string methods, signals;
    for (const ScriptMethod &m : script.methods) {
        methods += std::string(methods.empty() ? "" : ", ") + "{\"name\": \"" + m.name + "\", " + types_json(m.types, handles) + ", \"returns\": \"" +
                godot_type(m.returns, handles) + "\", \"line\": " + std::to_string(m.line) + (m.callback ? ", \"callback\": true" : "");
        if (m.rpc.on) {  // Godot's RPCMode first
            methods += std::string(", \"rpc\": [") + (m.rpc.any_peer ? "1" : "2") + (m.rpc.call_local ? ", true, " : ", false, ") + std::to_string(m.rpc.transfer) + ", " + std::to_string(m.rpc.channel) + "]";
        }
        methods += "}";
    }
    for (const ScriptSignal &g : script.signals) {
        signals += std::string(signals.empty() ? "" : ", ") + "{\"name\": \"" + g.name + "\", " + types_json(g.types, handles) + "}";
    }
    return std::string(script.tool ? "\"tool\": true, " : "") + "\"methods\": [" + methods + "], \"signals\": [" + signals + "]";
}

// The handles: each is the script's node, plus the script's methods and fields.
static std::string nodes_file(const std::vector<Entry> &scripts, const Handles &handles, const ClassList &classes) {
    std::string out = "# Written by Gojo: a type for each script, for other scripts to use its methods and fields.\n"
                      "from godot import *\nfrom godot.calls import call_script, get_field, set_field\nfrom godot.host import release, retain, taken\n";
    std::set<std::string> done;
    for (const Entry &script : scripts) {
        std::string name = script.name + "Node";
        if (!handles.count(name) || !done.insert(name).second) {
            continue;
        }
        bool counts = classes.counts(script.base);
        out += "\n\nstruct " + name + "(" + script.base + "Methods):\n    var _gojo_id: UInt64\n\n    def __init__(out self):\n        self._gojo_id = 0\n\n"
               "    def __init__(out self, *, borrowed: UInt64):\n        self._gojo_id = borrowed\n";
        if (counts) {
            out += "        retain(self._gojo_id)\n\n    def __init__(out self, *, copy: Self):\n        self._gojo_id = copy._gojo_id\n        retain(self._gojo_id)\n\n"
                   "    def __deinit__(deinit self):\n        release(self._gojo_id)\n";
        }
        out += "\n    def instance_id(self) -> UInt64:\n        return self._gojo_id\n\n"
               "    @staticmethod\n    def from_id(id: UInt64) -> Self:\n        return Self(borrowed=id)\n\n"
               "    @staticmethod\n    def class_name() -> String:\n        return \"" + script.base + "\"\n";
        for (const Member &f : script.fields) {
            if (classes.has_method(script.base, f.name)) {
                continue;
            }
            // Mojo looks for the version whose `name` has the type of this very text.
            std::string name_type = "(self, name: type_of(\"" + f.name + "\")";
            out += "\n    def __getattr__" + name_type + ") -> " + f.type + ":\n        return get_field[" + f.type + "](self._gojo_id, \"" + f.name + "\")\n"
                   "\n    def __setattr__" + name_type + ", value: " + f.type + "):\n        set_field(self._gojo_id, \"" + f.name + "\", value)\n";
        }
        for (const ScriptMethod &m : script.methods) {
            if (INHERITED.count(m.name) || for_signal(m.name) || classes.has_method(script.base, m.name)) {
                continue;
            }
            std::string arguments, call = "call_script(self._gojo_id, \"" + m.name + "\"";
            for (const std::string &parameter : m.parameters) {
                arguments += ", " + parameter;
                call += ", " + parameter.substr(0, parameter.find(':'));
            }
            call += ")";
            out += "\n    def " + m.name + "(self" + arguments + ")" + (m.returns.empty() ? "" : " -> " + m.returns) + ":\n";
            out += m.returns.empty() ? "        _ = " + call + "\n" : "        return taken[" + m.returns + "](" + call + ")\n";
        }
    }
    return out;
}

static std::string literal(const std::string &text) {
    std::string out = "\"";
    for (char c : text) {
        out += c == '"' || c == '\\' ? std::string("\\") + c : std::string(1, c);
    }
    return out + "\"";
}

// The function that calls any script's methods by number.
static std::string call_function(const std::vector<Entry> &scripts) {
    std::string out = "\n\n@export(\"gojo_call\")\ndef gojo_call(script: Int32, instance: Address, method: Int32, args: Address, count: Int32, ret: Address) abi(\"C\") -> UInt8:\n";
    for (size_t i = 0; i < scripts.size(); i++) {
        if (scripts[i].methods.empty()) {
            continue;
        }
        std::string n = std::to_string(i);
        out += "    if script == " + n + ":\n        ref s = at[Script" + n + "](instance)[]\n";
        for (size_t j = 0; j < scripts[i].methods.size(); j++) {
            const ScriptMethod &m = scripts[i].methods[j];
            std::string call = "s." + m.name + "(";
            for (size_t k = 0; k < m.types.size(); k++) {
                call += (k ? ", arg[" : "arg[") + m.types[k] + "](args, " + std::to_string(k) + ")";
            }
            call += ")";
            out += "        if method == " + std::to_string(j) + " and count == " + std::to_string(m.types.size()) + ":\n            " +
                    (m.returns.empty() ? call : "give(ret, " + call + ")") + "\n            return 1\n";
        }
    }
    return out + "    return 0\n";
}

static std::string entry_file(const std::vector<Entry> &scripts, const Handles &handles) {
    std::string out = "from godot.runtime import *\n";
    std::set<std::string> classes;
    for (const Entry &script : scripts) {
        for (const ScriptMethod &m : script.methods) {
            for (const std::string &type : m.types) {
                std::string name = innermost(type);
                if (!OWN.count(name)) {
                    classes.insert(name);
                }
            }
        }
    }
    for (const std::string &name : classes) {
        out += (handles.count(name) ? "from game.nodes import " : VALUES.count(name) ? "from godot import " : "from godot.generated.classes import ") + name + "\n";
    }
    for (size_t i = 0; i < scripts.size(); i++) {
        std::string module = scripts[i].path.substr(0, scripts[i].path.size() - 5);
        std::replace(module.begin(), module.end(), '/', '.');
        out += "from game." + module + " import " + scripts[i].name + " as Script" + std::to_string(i) + "\n";
    }
    out += "\n\n@export(\"gojo_api_hash\")\ndef gojo_api_hash() abi(\"C\") -> UInt64:\n    return API_HASH\n";
    out += "\n\n@export(\"gojo_describe\")\ndef gojo_describe(out_text: Address, capacity: Int64) abi(\"C\") -> Int64:\n    var scripts = List[String]()\n";
    for (size_t i = 0; i < scripts.size(); i++) {
        out += "    scripts.append(describe[Script" + std::to_string(i) + "](\"" + scripts[i].path + "\", " + literal(calls_json(scripts[i], handles)) + "))\n";
    }
    out += "    return write_description(scripts, out_text, capacity)\n";

    struct Function {
        const char *name, *parameters, *result, *before, *arguments, *fallback;
    };
    static const Function functions[] = {
        { "create", "script: Int32, owner_id: UInt64", " -> Address", "return ", "owner_id", "return None" },
        { "destroy", "script: Int32, instance: Address", "", "", "instance", "pass" },
        { "get", "script: Int32, instance: Address, field: Int32, value: Address", " -> UInt8", "return ", "instance, field, value", "return 0" },
        { "set", "script: Int32, instance: Address, field: Int32, value: Address", " -> UInt8", "return ", "instance, field, value", "return 0" },
    };
    for (const Function &f : functions) {
        std::string name = f.name;
        out += "\n\n@export(\"gojo_" + name + "\")\ndef gojo_" + name + "(" + f.parameters + ") abi(\"C\")" + f.result + ":\n";
        for (size_t i = 0; i < scripts.size(); i++) {
            std::string n = std::to_string(i);
            out += "    if script == " + n + ":\n        " + f.before + name + "[Script" + n + "](" + f.arguments + ")\n";
        }
        out += std::string("    ") + f.fallback + "\n";
    }
    return out + call_function(scripts);
}

std::string even_indents(const std::string &text) {
    static const size_t WIDTH = 4;
    std::vector<std::string> lines;
    std::vector<bool> described;  // the lines of descriptions
    char code = 0;                // what the code is indented with
    std::string open;             // the quotes of a long string that hasn't ended
    bool description = false;     // whether it is one
    for (size_t start = 0; start <= text.size();) {
        size_t end = std::min(text.find('\n', start), text.size());
        std::string line = text.substr(start, end - start);
        start = end + 1;
        size_t first = line.find_first_not_of(" \t\r"), i = first;
        bool inside = !open.empty() && description, code_line = open.empty();
        while (i < line.size()) {
            if (!open.empty()) {
                size_t close = line.find(open, i);
                i = close == std::string::npos ? close : close + 3;
                open = close == std::string::npos ? open : "";
            } else if (line[i] == '#') {
                break;
            } else if (line.compare(i, 3, "\"\"\"") == 0 || line.compare(i, 3, "'''") == 0) {
                open = line.substr(i, 3);
                description = i == first;
                inside = inside || description;
                i += 3;
            } else if (line[i] == '"' || line[i] == '\'') {
                char quote = line[i++];
                while (i < line.size() && line[i] != quote) {
                    i += line[i] == '\\' ? 2 : 1;
                }
                i++;
            } else {
                i++;
            }
        }
        if (!code && code_line && !inside && first != std::string::npos && first > 0) {
            code = line[0];
        }
        lines.push_back(std::move(line));
        described.push_back(inside);
    }
    std::string out;
    for (size_t n = 0; n < lines.size(); n++) {
        std::string &line = lines[n];
        size_t first = std::min(line.find_first_not_of(" \t"), line.size());
        if (code && described[n] && first > 0) {
            std::string indent;
            for (size_t i = 0; i < first; i++) {
                if (code == ' ' && line[i] == '\t') {
                    indent.append(WIDTH, ' ');
                } else if (code == '\t' && line.compare(i, WIDTH, std::string(WIDTH, ' ')) == 0) {
                    indent += '\t';
                    i += WIDTH - 1;
                } else {
                    indent += line[i];
                }
            }
            line = indent + line.substr(first);
        }
        out += (n ? "\n" : "") + line;
    }
    return out;
}

std::string script_template(const std::string &class_name, const std::string &base) {
    return "from godot import *\n\n\nstruct " + class_name + "(Script):\n    var node: " + base +
            "\n\n    def ready(mut self):\n        pass\n\n    def process(mut self, delta: Float64):\n        pass\n";
}

Stage make_stage(const std::vector<ScriptSource> &sources, const ClassList &classes, bool breakpoints, bool variables) {
    static const std::regex declaration(R"((^|\n)struct\s+(\w+)\s*\(([^)]*)\))");
    static const std::regex is_script(R"(\b(Tool)?Script\b)");
    static const std::regex node_field(R"((^|\n)[ \t]+var\s+node\s*:\s*(\w*))");
    std::vector<ScriptSource> sorted = sources;
    std::sort(sorted.begin(), sorted.end(), [](auto &a, auto &b) { return a.path < b.path; });

    Stage stage;
    std::vector<Entry> scripts;
    stage.files["game/__init__.mojo"] = "";
    for (const ScriptSource &source : sorted) {
        if (source.path == "nodes.mojo" || source.path.rfind("nodes/", 0) == 0) {
            stage.errors.push_back({ source.path, 1, 1, "Gojo needs the name `nodes` in the project's main folder, for `from game.nodes import ...`; choose another one" });
            stage.usable = false;
            continue;
        }
        if (!importable(source.path)) {
            stage.errors.push_back({ source.path, 1, 1, "file and folder names must be valid Mojo names" });
            continue;
        }
        for (size_t slash = source.path.find('/'); slash != std::string::npos; slash = source.path.find('/', slash + 1)) {
            stage.files.emplace("game/" + source.path.substr(0, slash) + "/__init__.mojo", "");
        }
        stage.files["game/" + source.path] = breakpoints ? with_breakpoints(source.path, source.text, variables) : source.text;

        int found = 0;
        for (std::sregex_iterator m(source.text.begin(), source.text.end(), declaration), end; m != end; ++m) {
            std::smatch trait;
            if (!std::regex_search((*m)[3].first, (*m)[3].second, trait, is_script)) {
                continue;
            }
            int line = line_at(source.text, size_t(m->position(2)));
            std::string name = (*m)[2];
            std::smatch node;
            bool has_node = std::regex_search(source.text, node, node_field);
            if (++found > 1) {
                stage.errors.push_back({ source.path, line, 1, "only one Script per file" });
                stage.usable = false;
            } else if (!has_node) {
                stage.errors.push_back({ source.path, line, 1, "a Script needs a node field, such as `var node: Node2D`" });
                stage.usable = false;
            } else if (node[2] == name) {
                stage.errors.push_back({ source.path, line, 1, "a Script can't have the same name as its node's type; rename it, for example to " + name + "Script" });
                stage.usable = false;
            } else {
                scripts.push_back({ source.path, name, node[2], source.text, line, trait[1].matched, {}, {}, {} });
            }
        }
    }

    Handles handles;
    std::map<std::string, std::string> first;  // the path of the script each handle is for
    for (const Entry &script : scripts) {
        std::string name = script.name + "Node";
        if (!classes.names.count(script.base) || classes.names.count(name)) {
            continue;
        }
        if (!handles.emplace(name, script.base).second) {
            stage.errors.push_back({ script.path, script.line, 1, first[name] + " has a script called " + script.name + " too, so " + name + " is that one", true });
        }
        first.emplace(name, script.path);
    }
    std::set<std::string> passed = classes.names;
    for (const auto &handle : handles) {
        passed.insert(handle.first);
    }
    std::map<std::string, std::string> global;  // the path of the script each global class is
    for (Entry &script : scripts) {
        std::vector<Diagnostic> warnings;
        script_fields(script.text, &warnings);
        if (script_head(script.text).global) {
            bool godots = classes.names.count(script.name);
            if (godots || !global.emplace(script.name, script.path).second) {
                warnings.push_back({ "", script.line, 1, "there is another global class called " + script.name + ", " + (godots ? "Godot's own" : "in " + global[script.name]) + "; rename this one", true });
            }
        }
        script.methods = script_methods(script.text, script.name, passed, warnings);
        script.signals = script_signals(script.text, script.name, passed, warnings);
        script.fields = shared_fields(script.text, script.name, passed);
        for (const Member &f : script.fields) {
            if (handles.count(script.name + "Node") && classes.has_method(script.base, f.name)) {
                warnings.push_back({ "", f.line, 1, f.name + " is also a method of " + script.base + ", so other scripts get that one", true });
            }
        }
        for (const ScriptMethod &m : script.methods) {
            if (!m.callback && classes.has_method(script.base, m.name)) {
                warnings.push_back({ "", m.line, 1, m.name + " is also a method of " + script.base + ", so other scripts call that one", true });
            }
        }
        for (Diagnostic &warning : warnings) {
            warning.path = script.path;
            stage.errors.push_back(std::move(warning));
        }
    }
    stage.files["game/nodes.mojo"] = nodes_file(scripts, handles, classes);
    stage.files["entry.mojo"] = entry_file(scripts, handles);
    scripts.erase(std::remove_if(scripts.begin(), scripts.end(), [](const Entry &script) { return !script.tool; }), scripts.end());
    if (!scripts.empty()) {
        stage.files["tools_entry.mojo"] = entry_file(scripts, handles);
    }
    return stage;
}
