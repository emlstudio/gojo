#pragma once
#include "diagnostics.h"

#include <map>
#include <string>
#include <vector>

struct ScriptSource {
    std::string path, text;  // path is relative to res://
};

// The project's sources arranged for the compiler: a package named `game` that mirrors
// the project's folders, and an entry file that exports the C interface.
struct Stage {
    std::map<std::string, std::string> files;
    std::vector<Diagnostic> errors;
    bool usable = true;  // false if a script had to be left out that the game may be running
};

// The text of a new script file.
std::string script_template(const std::string &class_name, const std::string &base);

Stage make_stage(const std::vector<ScriptSource> &sources);
