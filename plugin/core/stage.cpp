#include "stage.h"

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

// What Godot calls, and with what.
static const std::map<std::string, std::vector<std::string>> CALLBACKS = { { "ready", {} }, { "process", { "delta: Float64" } },
    { "physics_process", { "delta: Float64" } }, { "input", { "event: InputEvent" } }, { "unhandled_input", { "event: InputEvent" } },
    { "gui_input", { "event: InputEvent" } }, { "draw", {} }, { "enter_tree", {} }, { "exit_tree", {} } };

static bool can_pass(const std::string &type, const Api &script, const std::set<std::string> &classes) {
    std::string inside = innermost(type);
    return OWN.count(inside) || ((VALUES.count(inside) || classes.count(inside)) && !script.types.count(inside));
}

std::vector<ScriptMethod> script_methods(const std::string &text, const std::string &script, const std::set<std::string> &classes,
        std::vector<Diagnostic> &warnings) {
    Api api;
    read_api(api, text);
    auto passes = [&](const std::string &type) { return can_pass(type, api, classes); };
    std::vector<ScriptMethod> methods;
    std::set<std::string> seen;
    for (const Member &m : api.types[script].members) {
        if (m.kind != Member::Method || m.is_static || m.name[0] == '_') {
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
        auto callback = CALLBACKS.find(m.name);
        if (callback != CALLBACKS.end()) {
            std::vector<std::string> wanted;
            std::string signature = "def " + m.name + "(mut self";
            for (const std::string &parameter : callback->second) {
                wanted.push_back(declared_type(parameter));
                signature += ", " + parameter;
            }
            if (!problem.empty() || method.types != wanted) {
                warnings.push_back({ "", m.line, 1, "Godot can't call this " + m.name + ": it has to be `" + signature + ")`", true });
                continue;
            }
        } else if (!problem.empty()) {
            if (m.name.rfind("on_", 0) == 0) {
                warnings.push_back({ "", m.line, 1, m.name + " can't be called by a signal, because " + problem, true });
            }
            continue;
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
                godot_type(m.returns, handles) + "\", \"line\": " + std::to_string(m.line) + "}";
    }
    for (const ScriptSignal &g : script.signals) {
        signals += std::string(signals.empty() ? "" : ", ") + "{\"name\": \"" + g.name + "\", " + types_json(g.types, handles) + "}";
    }
    return std::string(script.tool ? "\"tool\": true, " : "") + "\"methods\": [" + methods + "], \"signals\": [" + signals + "]";
}

// The handles: each is the script's node, plus the script's methods.
static std::string nodes_file(const std::vector<Entry> &scripts, const Handles &handles, const ClassList &classes) {
    std::string out = "# Written by Gojo: a type for each script, for other scripts to call its methods.\n"
                      "from godot import *\nfrom godot.calls import call_script\nfrom godot.host import taken\n";
    std::set<std::string> done;
    for (const Entry &script : scripts) {
        std::string name = script.name + "Node";
        if (!handles.count(name) || !done.insert(name).second) {
            continue;
        }
        out += "\n\nstruct " + name + "(" + script.base + "Methods):\n    var id: UInt64\n\n    def __init__(out self):\n        self.id = 0\n\n"
               "    def __init__(out self, *, borrowed: UInt64):\n        self.id = borrowed\n\n    def instance_id(self) -> UInt64:\n        return self.id\n\n"
               "    @staticmethod\n    def from_id(id: UInt64) -> Self:\n        return Self(borrowed=id)\n\n"
               "    @staticmethod\n    def class_name() -> String:\n        return \"" + script.base + "\"\n";
        for (const ScriptMethod &m : script.methods) {
            if (CALLBACKS.count(m.name) || classes.has_method(script.base, m.name)) {
                continue;
            }
            std::string arguments, call = "call_script(self.id, \"" + m.name + "\"";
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

std::vector<ScriptField> script_fields(const std::string &text) {
    Api api;
    read_api(api, text);
    std::vector<ScriptField> fields;
    for (const auto &[name, type] : api.types) {
        if (std::none_of(type.bases.begin(), type.bases.end(), [](const std::string &base) { return base == "Script" || base == "ToolScript"; })) {
            continue;
        }
        for (const Member &m : type.members) {
            if (m.kind == Member::Field && m.name != "node" && m.type.rfind("Signal[", 0) != 0) {
                fields.push_back({ m.name, m.type });
            }
        }
    }
    return fields;
}

std::string script_template(const std::string &class_name, const std::string &base) {
    return "from godot import *\n\n\nstruct " + class_name + "(Script):\n    var node: " + base +
            "\n\n    def ready(mut self):\n        pass\n\n    def process(mut self, delta: Float64):\n        pass\n";
}

Stage make_stage(const std::vector<ScriptSource> &sources, const ClassList &classes) {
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
        stage.files["game/" + source.path] = source.text;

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
                scripts.push_back({ source.path, name, node[2], source.text, line, trait[1].matched, {}, {} });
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
    for (Entry &script : scripts) {
        std::vector<Diagnostic> warnings;
        script.methods = script_methods(script.text, script.name, passed, warnings);
        script.signals = script_signals(script.text, script.name, passed, warnings);
        for (const ScriptMethod &m : script.methods) {
            if (!CALLBACKS.count(m.name) && classes.has_method(script.base, m.name)) {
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
