#include "diagnostics.h"

#include <regex>
#include <sstream>

static bool strip_prefix(std::string &text, const std::string &prefix) {
    if (text.compare(0, prefix.size(), prefix) != 0) {
        return false;
    }
    text.erase(0, prefix.size());
    return true;
}

std::vector<Diagnostic> parse_diagnostics(const std::string &output, const std::string &stage_dir) {
    static const std::regex located(R"(^(.*\.mojo):(\d+):(\d+): error: (.*)$)");
    std::vector<Diagnostic> found, summaries;
    std::istringstream lines(output);
    std::string line;
    std::smatch m;
    while (std::getline(lines, line)) {
        if (std::regex_match(line, m, located)) {
            Diagnostic d{ m[1], std::stoi(m[2]), std::stoi(m[3]), m[4] };
            std::string full = d.path;
            strip_prefix(d.path, stage_dir + "/");
            strip_prefix(d.path, "./");
            if (!strip_prefix(d.path, "game/") || d.path == "nodes.mojo") {  // Gojo's own code, not a script
                d = { "", 0, 0, d.message + " (" + full + ":" + std::to_string(d.line) + ")" };
            }
            found.push_back(d);
        } else if (strip_prefix(line, "mojo: error: ")) {
            summaries.push_back({ "", 0, 0, line });
        }
    }
    return found.empty() ? summaries : found;
}

Diagnostic parse_crash(const std::string &output) {
    static const std::regex said(R"(^(?:At|ABORT): (?:(.*?\.mojo):(\d+):(\d+): )?(?:Assert Error: )?(.*)$)");
    Diagnostic found;
    std::istringstream lines(output);
    std::string line;
    std::smatch m;
    while (std::getline(lines, line)) {
        if (std::regex_match(line, m, said)) {
            found = { "", 0, 0, m[4] };
            std::string path = m[1];
            size_t game = path.rfind("stage/game/");
            if (game != std::string::npos) {
                found.path = path.substr(game + 11);
                found.line = std::stoi(m[2]);
                found.column = std::stoi(m[3]);
            }
        }
    }
    return found;
}
