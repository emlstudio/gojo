#pragma once
#include "diagnostics.h"
#include "options.h"
#include "trim.h"

#include <map>
#include <set>
#include <string>
#include <vector>

struct ScriptSource {
    std::string path, text;  // path is relative to res://
};

// The project's sources arranged for the compiler: a package named `game` that mirrors
// the project's folders, with a handle for each script in game/nodes.mojo, and an entry file
// that exports the C interface. If there are tool scripts, tools_entry.mojo does so for only those.
struct Stage {
    std::map<std::string, std::string> files;
    std::vector<Diagnostic> errors;
    bool usable = true;  // false if a script had to be left out that the game may be running
};

// A method of a script that Godot, a signal or another script can call.
struct ScriptMethod {
    std::string name;
    std::vector<std::string> types;       // of its arguments, as written
    std::vector<std::string> parameters;  // as another script could declare them
    std::string returns;             // or empty
    int line = 0;
    bool callback = false;  // Godot itself calls it
    Rpc rpc;
};

struct ScriptSignal {
    std::string name;
    std::vector<std::string> types;
};

// The methods of the struct `script` in some code whose types Gojo can pass. `classes` are the
// Godot classes there are. Warns about methods that look as if they were meant to be called.
std::vector<ScriptMethod> script_methods(const std::string &text, const std::string &script, const std::set<std::string> &classes,
        std::vector<Diagnostic> &warnings);

std::vector<ScriptSignal> script_signals(const std::string &text, const std::string &script, const std::set<std::string> &classes,
        std::vector<Diagnostic> &warnings);

// The same code with the indents of its descriptions, the text in """ at the start of a line, made
// tabs or spaces like those of the code.
std::string even_indents(const std::string &text);

// The text of a new script file.
std::string script_template(const std::string &class_name, const std::string &base);

// With `breakpoints`, the scripts say which line they are at: see breakpoints.h.
Stage make_stage(const std::vector<ScriptSource> &sources, const ClassList &classes = {}, bool breakpoints = false, bool variables = true);
