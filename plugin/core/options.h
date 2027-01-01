#pragma once
#include "diagnostics.h"

#include <map>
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

// Who else in a multiplayer game may call a method, from `# @rpc("any_peer", "call_local")`. The numbers
// are Godot's TransferMode.
struct Rpc {
    bool on = false, any_peer = false, call_local = false;
    int transfer = 2;  // reliable
    int channel = 0;
    bool operator==(const Rpc &o) const { return on == o.on && any_peer == o.any_peer && call_local == o.call_local && transfer == o.transfer && channel == o.channel; }
};

// By the line of the method.
std::map<int, Rpc> script_rpcs(const std::string &text, const std::string &script, std::vector<Diagnostic> &warnings);

ScriptHead script_head(const std::string &text);
