#pragma once
#include "diagnostics.h"

#include <string>
#include <vector>

// What a script's comments tell the editor, such as `# @export_range(0, 10)` above a field or
// behind it. The numbers are Godot's PropertyHint and PropertyUsageFlags.

struct Heading {
    int usage;
    std::string name;
};

struct ScriptField {
    std::string name, type;  // the type as written
    int line = 0;
    int hint = 0;  // for what is in it, if it is a List
    std::string hint_string;
    bool storage = false;           // saved, but not shown
    std::vector<Heading> headings;  // above it
};

// The fields of the script in some code, which doesn't have to build. Leaves out signals and `node`.
std::vector<ScriptField> script_fields(const std::string &text, std::vector<Diagnostic> *warnings = nullptr);

struct ScriptHead {
    std::string name, base, icon;  // no name if there is no script in the code
    int line = 0;
    bool tool = false;
    bool global = false;  // in Add Node and New Resource by its name
};

ScriptHead script_head(const std::string &text);
