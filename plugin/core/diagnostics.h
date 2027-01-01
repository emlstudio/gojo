#pragma once
#include <string>
#include <vector>

struct Diagnostic {
    std::string path;  // relative to res://, or empty if the problem has no place
    int line = 0, column = 0;
    std::string message;
    bool warning = false;  // the build is still good
};

// The errors in the Mojo compiler's output, for sources staged in stage_dir.
std::vector<Diagnostic> parse_diagnostics(const std::string &output, const std::string &stage_dir);

// What Mojo wrote last when it ended a program, and where if that was in a script. No message if it
// wrote nothing of the kind.
Diagnostic parse_crash(const std::string &output);
