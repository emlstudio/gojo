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
