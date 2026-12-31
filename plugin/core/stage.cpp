#include "stage.h"

#include <algorithm>
#include <regex>
#include <set>

struct Entry {
    std::string path, name;
};

static bool importable(const std::string &path) {
    static const std::set<std::string> keywords = { "and", "as", "break", "comptime", "continue", "def", "elif", "else", "except", "finally", "for",
        "from", "if", "import", "in", "is", "not", "or", "pass", "raise", "ref", "return", "struct", "trait", "try", "var", "while", "with" };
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

static std::string entry_file(const std::vector<Entry> &scripts) {
    std::string out = "from godot.runtime import *\n";
    for (size_t i = 0; i < scripts.size(); i++) {
        std::string module = scripts[i].path.substr(0, scripts[i].path.size() - 5);
        std::replace(module.begin(), module.end(), '/', '.');
        out += "from game." + module + " import " + scripts[i].name + " as Script" + std::to_string(i) + "\n";
    }
    out += "\n\n@export(\"gojo_api_hash\")\ndef gojo_api_hash() abi(\"C\") -> UInt64:\n    return API_HASH\n";
    out += "\n\n@export(\"gojo_describe\")\ndef gojo_describe(out_text: Address, capacity: Int64) abi(\"C\") -> Int64:\n    var scripts = List[String]()\n";
    for (size_t i = 0; i < scripts.size(); i++) {
        out += "    scripts.append(describe[Script" + std::to_string(i) + "](\"" + scripts[i].path + "\"))\n";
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
        { "ready", "script: Int32, instance: Address", "", "", "instance", "pass" },
        { "process", "script: Int32, instance: Address, delta: Float64", "", "", "instance, delta", "pass" },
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
    return out;
}

std::string script_template(const std::string &class_name, const std::string &base) {
    return "from godot import *\n\n\nstruct " + class_name + "(Script):\n    var node: " + base +
            "\n\n    def __init__(out self):\n        self.node = " + base +
            "()\n\n    def ready(mut self):\n        pass\n\n    def process(mut self, delta: Float64):\n        pass\n";
}

Stage make_stage(const std::vector<ScriptSource> &sources) {
    static const std::regex declaration(R"((^|\n)struct\s+(\w+)\s*\(([^)]*)\))");
    static const std::regex is_script(R"(\bScript\b)");
    static const std::regex node_field(R"((^|\n)[ \t]+var\s+node\s*:\s*(\w*))");
    std::vector<ScriptSource> sorted = sources;
    std::sort(sorted.begin(), sorted.end(), [](auto &a, auto &b) { return a.path < b.path; });

    Stage stage;
    std::vector<Entry> scripts;
    stage.files["game/__init__.mojo"] = "";
    for (const ScriptSource &source : sorted) {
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
            if (!std::regex_search((*m)[3].first, (*m)[3].second, is_script)) {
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
                scripts.push_back({ source.path, name });
            }
        }
    }
    stage.files["entry.mojo"] = entry_file(scripts);
    return stage;
}
