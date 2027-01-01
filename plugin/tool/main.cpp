// Builds a project's scripts from the command line, as the editor does on save:
// gojo_build <project> <mojo> <godot package> <gojo_describe> [breakpoints] [exact_rounding]
#include "build.h"

#include <cstdio>
#include <filesystem>
#include <set>

int main(int argc, char **argv) {
    if (argc < 5) {
        fprintf(stderr, "usage: gojo_build <project> <mojo> <godot package> <gojo_describe> [breakpoints] [exact_rounding]\n");
        return 1;
    }
    std::set<std::string> options(argv + 5, argv + argc);
    auto full = [](const char *path) { return std::filesystem::absolute(path).lexically_normal().string(); };
    std::string project = full(argv[1]);
    BuildResult r = build_scripts({ full(argv[2]), full(argv[3]), full(argv[4]), project + "/.godot/gojo", options.count("breakpoints") > 0, true, options.count("exact_rounding") > 0 }, read_sources(project));
    bool errors = false;
    for (const Diagnostic &d : r.errors) {
        fprintf(stderr, "%s:%d:%d: %s: %s\n", d.path.c_str(), d.line, d.column, d.warning ? "warning" : "error", d.message.c_str());
        errors = errors || !d.warning;
    }
    if (r.number == 0) {
        return 1;
    }
    printf("build %d in %.2f s\n", r.number, r.seconds);
    return errors ? 1 : 0;
}
