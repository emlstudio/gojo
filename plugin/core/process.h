#pragma once
#include <map>
#include <string>
#include <vector>

struct ProcessResult {
    int code = -1;  // exit code, or -1 if it crashed or didn't start
    bool timed_out = false;
    std::string output;  // stdout and stderr together
};

// Runs a program and waits for it. `environment` is added to this process's own.
ProcessResult run_process(const std::vector<std::string> &command, const std::string &folder,
        const std::map<std::string, std::string> &environment, double seconds);
