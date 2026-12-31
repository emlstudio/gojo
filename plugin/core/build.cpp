#include "build.h"

#include "process.h"
#include "trim.h"

#include <algorithm>
#include <chrono>
#include <filesystem>
#include <fstream>
#include <functional>
#include <future>
#include <set>
#include <sstream>
#include <unistd.h>

namespace fs = std::filesystem;

static std::string read_file(const fs::path &path) {
    std::ifstream in(path, std::ios::binary);
    std::ostringstream text;
    text << in.rdbuf();
    return text.str();
}

static bool write_file(const fs::path &path, const std::string &text) {
    std::ofstream out(path, std::ios::binary | std::ios::trunc);
    out << text;
    out.close();
    return bool(out);
}

std::vector<std::string> list_sources(const std::string &project) {
    std::vector<std::string> sources;
    std::error_code ignored;
    fs::recursive_directory_iterator it(project, fs::directory_options::skip_permission_denied, ignored), end;
    for (; it != end; it.increment(ignored)) {
        std::string name = it->path().filename().string();
        if (it->is_directory(ignored)) {
            bool addons = it.depth() == 0 && name == "addons";
            if (addons || name[0] == '.' || fs::exists(it->path() / ".gdignore", ignored)) {
                it.disable_recursion_pending();
            }
        } else if (name[0] != '.' && it->path().extension() == ".mojo") {
            sources.push_back(it->path().lexically_relative(project).generic_string());
        }
    }
    return sources;
}

std::vector<ScriptSource> read_sources(const std::string &project) {
    std::vector<ScriptSource> sources;
    for (const std::string &path : list_sources(project)) {
        sources.push_back({ path, read_file(fs::path(project) / path) });
    }
    return sources;
}

static BuildResult failed(std::vector<Diagnostic> errors) { return { 0, std::move(errors), 0 }; }
static BuildResult failed(const std::string &message) { return failed({ { "", 0, 0, message } }); }

// Makes the stage folder hold exactly these files, leaving unchanged ones alone.
static void write_stage(const fs::path &folder, const std::map<std::string, std::string> &files) {
    std::vector<fs::path> stale;
    for (auto &item : fs::recursive_directory_iterator(folder)) {
        if (item.is_regular_file() && !files.count(item.path().lexically_relative(folder).generic_string())) {
            stale.push_back(item.path());
        }
    }
    for (auto &path : stale) {
        fs::remove(path);
    }
    for (auto &[name, text] : files) {
        fs::path path = folder / name;
        fs::create_directories(path.parent_path());
        if (!fs::exists(path) || read_file(path) != text) {
            write_file(path, text);
        }
    }
}

static std::vector<int> build_numbers(const fs::path &folder) {
    std::set<int> numbers;
    for (auto &item : fs::directory_iterator(folder)) {
        std::string stem = item.path().stem().string();
        if (stem.rfind("game_", 0) == 0) {
            numbers.insert(atoi(stem.c_str() + 5));
        }
    }
    return { numbers.begin(), numbers.end() };
}

struct Compiler {
    std::string path;
    std::map<std::string, std::string> environment;

    explicit Compiler(const std::string &mojo) : path(mojo) {
        fs::path root = fs::path(mojo).parent_path().parent_path();
        const char *old = getenv("PATH");
        environment = {
            { "CONDA_PREFIX", root.string() },
            { "MODULAR_HOME", (root / "share/max").string() },
            { "PATH", (root / "bin").string() + ":" + (old ? old : "/usr/bin:/bin") },
        };
    }

    ProcessResult run(std::vector<std::string> arguments, const fs::path &folder) const {
        arguments.insert(arguments.begin(), path);
        return run_process(arguments, folder.string(), environment, 120.0);
    }

    // The compiler's version. Asking takes a moment, so the answer is kept in `cache`.
    std::string version(const fs::path &cache) const {
        std::string id = path + " " + std::to_string((long long)(fs::last_write_time(path).time_since_epoch().count())) + "\n";
        std::string known = read_file(cache / "compiler");
        if (known.compare(0, id.size(), id) == 0) {
            return known.substr(id.size());
        }
        ProcessResult r = run({ "--version" }, cache);
        if (r.code == 0) {
            write_file(cache / "compiler", id + r.output);
        }
        return r.output;
    }
};

// Compiles the part of the godot package that these scripts use into <out>/godot.mojoc,
// unless that is what it holds already. Gives Godot's classes too. Returns an error, or nothing.
static std::string compile_package(const Compiler &compiler, const fs::path &package, const std::vector<ScriptSource> &sources, const fs::path &cache, const fs::path &out, ClassList &classes) {
    std::set<std::string> names = { "InputEvent" };  // godot/script.mojo uses it
    for (const ScriptSource &source : sources) {
        names.merge(names_in(source.text));
    }
    std::map<std::string, std::string> files;
    std::string key = compiler.version(cache);
    for (auto &item : fs::recursive_directory_iterator(package)) {
        if (item.path().extension() == ".mojo") {
            std::string name = item.path().lexically_relative(package).generic_string();
            std::string text = read_file(item.path());
            if (name == "generated/classes.mojo") {
                classes = ClassList(text);
                text = trim_api(text, names);
            }
            files[name] = text;
        }
    }
    for (auto &[name, text] : files) {
        key += name + " " + std::to_string(std::hash<std::string>()(text)) + "\n";
    }
    if (fs::exists(out / "godot.mojoc") && read_file(cache / "godot.key") == key) {
        return "";
    }
    fs::remove(cache / "godot.key");
    fs::create_directories(cache / "godot");
    write_stage(cache / "godot", files);
    ProcessResult r = compiler.run({ "precompile", (cache / "godot").string(), "-o", (out / "godot.mojoc").string() }, cache);
    if (r.code != 0) {
        return "Gojo's own godot package doesn't compile with this Mojo version:\n" + r.output;
    }
    write_file(cache / "godot.key", key);
    return "";
}

static BuildResult build(const BuildSetup &setup, const std::vector<ScriptSource> &sources) {
    fs::path output = setup.output, stage_dir = output / "stage", cache = output / "cache", builds = output / "build";
    fs::path package = output / "package";  // holds the compiled packages and nothing else, for -I
    fs::create_directories(stage_dir);
    fs::create_directories(cache);
    fs::create_directories(package);
    fs::create_directories(builds);
    if (access(setup.mojo.c_str(), X_OK) != 0) {
        return failed("can't find Mojo at " + setup.mojo + ". Install it with pixi, or set gojo/toolchain/mojo_path in the project settings");
    }
    Compiler compiler(setup.mojo);
    auto mojo = [&](std::vector<std::string> arguments) { return compiler.run(arguments, stage_dir); };

    ClassList classes;
    std::string error = compile_package(compiler, setup.godot_package, sources, cache, package, classes);
    if (!error.empty()) {
        return failed(error);
    }
    Stage stage = make_stage(sources, classes);
    write_stage(stage_dir, stage.files);
    std::vector<int> numbers = build_numbers(builds);
    int number = numbers.empty() ? 1 : numbers.back() + 1;
    fs::path base = builds / ("game_" + std::to_string(number));
    fs::path library = base.string() + ".dylib", description = base.string() + ".json";

    // `mojo build` ignores mistakes in code that nothing calls; `precompile` reports them.
    auto check = std::async(std::launch::async, mojo,
            std::vector<std::string>{ "precompile", "-I", package.string(), "game", "-o", (cache / "game.mojoc").string() });
    ProcessResult built = mojo({ "build", "--emit", "shared-lib", "-I", package.string(), "entry.mojo", "-o", library.string(),
            "-Xlinker", "-undefined", "-Xlinker", "dynamic_lookup" });
    ProcessResult checked = check.get();

    auto give_up = [&](BuildResult result) {
        fs::remove(library);
        fs::remove(description);
        return result;
    };
    std::vector<Diagnostic> errors = stage.errors;
    for (const ProcessResult *r : { &checked, &built }) {
        if (r->code != 0 && errors.size() == stage.errors.size()) {
            for (Diagnostic &d : parse_diagnostics(r->output, stage_dir.string())) {
                errors.push_back(d);
            }
            if (errors.empty()) {
                errors.push_back({ "", 0, 0, r->timed_out ? "the Mojo compiler took too long" : "the Mojo compiler failed:\n" + r->output });
            }
        }
    }
    if (checked.code != 0 || built.code != 0 || !stage.usable) {
        return give_up(failed(errors));
    }

    // At its final path, because macOS spends about 100 ms checking a new library the
    // first time it is loaded, and the game shouldn't wait for that.
    ProcessResult described = run_process({ setup.describe, library.string(), description.string() }, stage_dir.string(), compiler.environment, 10.0);
    if (described.code != 0) {
        return give_up(failed(described.timed_out ? "a script's __init__ took more than 10 seconds"
                        : described.code == -1    ? "a script crashed in __init__\n" + described.output
                                                  : described.output));
    }

    fs::path temporary = builds / "current.new";
    if (!write_file(temporary, std::to_string(number))) {
        return give_up(failed("can't write " + temporary.string()));
    }
    fs::rename(temporary, builds / "current");
    numbers.push_back(number);
    for (size_t i = 0; i + 3 < numbers.size(); i++) {
        fs::path old = builds / ("game_" + std::to_string(numbers[i]));
        fs::remove(old.string() + ".dylib");
        fs::remove(old.string() + ".json");
    }
    return { number, errors, 0 };
}

BuildResult build_scripts(const BuildSetup &setup, const std::vector<ScriptSource> &sources) {
    auto start = std::chrono::steady_clock::now();
    BuildResult result;
    try {
        result = build(setup, sources);
    } catch (const fs::filesystem_error &e) {
        result = failed(e.what());
    }
    result.seconds = std::chrono::duration<double>(std::chrono::steady_clock::now() - start).count();
    return result;
}
