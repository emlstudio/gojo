#pragma once
#include "diagnostics.h"
#include "stage.h"

#include <string>
#include <vector>

struct BuildSetup {
    std::string mojo;           // the Mojo compiler, in <environment>/bin
    std::string godot_package;  // the folder with the `godot` Mojo package
    std::string describe;       // the gojo_describe program
    std::string output;         // the project's .godot/gojo folder
    bool breakpoints = false;   // whether the scripts can stop at breakpoints, which makes them slower
    bool variables = true;      // and show their variables there
    bool exact_rounding = false;  // rounds after every operation, as GDScript and C# do, which is a little slower
};

struct BuildResult {
    int number = 0;  // the new build, or 0 if it failed
    std::vector<Diagnostic> errors;
    double seconds = 0;
};

// The .mojo files in a project that belong to the game, relative to the project folder.
std::vector<std::string> list_sources(const std::string &project);
// The same files, with their text.
std::vector<ScriptSource> read_sources(const std::string &project);

// Compiles the sources into <output>/build/game_<N>.dylib (or .so), and tool scripts into
// tools_<N>.dylib too, and points `current` at them.
// If anything fails, `current` keeps naming the last good build.
BuildResult build_scripts(const BuildSetup &setup, const std::vector<ScriptSource> &sources);
