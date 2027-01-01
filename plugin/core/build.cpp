#include "build.h"

#include "process.h"
#include "trim.h"

#include <algorithm>
#include <chrono>
#include <filesystem>
#include <fstream>
#include <functional>
#include <fcntl.h>
#include <future>
#include <set>
#include <sstream>
#include <sys/file.h>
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
            { "MACOSX_DEPLOYMENT_TARGET", "13.0" },  // for the linker; see also --target-triple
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

// Why the helper couldn't describe a library. A script's __init__ runs there for the first time.
static Diagnostic describe_failure(const ProcessResult &r, const std::vector<ScriptSource> &sources) {
    if (!r.timed_out && r.code != -1) {
        return { "", 0, 0, r.output };
    }
    static const std::string mark = "gojo: starting ";
    size_t start = r.output.rfind(mark);
    std::string path, printed;
    if (start != std::string::npos) {
        size_t end = r.output.find('\n', start);
        path = r.output.substr(start + mark.size(), end - start - mark.size());
        printed = end == std::string::npos ? "" : r.output.substr(end + 1);
    }
    while (!printed.empty() && isspace((unsigned char)(printed.back()))) {
        printed.pop_back();
    }
    int line = 1;
    for (const ScriptSource &source : sources) {
        size_t init = source.path == path ? source.text.find("def __init__") : std::string::npos;
        line = init == std::string::npos ? line : 1 + int(std::count(source.text.begin(), source.text.begin() + std::ptrdiff_t(init), '\n'));
    }
    std::string message = r.timed_out ? "the script's __init__ took more than 10 seconds" : "the script crashed in __init__";
    return { path, line, 1, message + (printed.empty() ? "" : ":\n" + printed) };
}

static BuildResult build(const BuildSetup &setup, const std::vector<ScriptSource> &sources) {
    fs::path output = setup.output, stage_dir = output / "stage", cache = output / "cache", builds = output / "build";
    fs::path package = output / "package";  // holds the compiled packages and nothing else, for -I
    fs::create_directories(stage_dir);
    fs::create_directories(cache);
    fs::create_directories(package);
    fs::create_directories(builds);
    // Another editor may have the same project open and notice the same save. Closing the file lets the next one in.
    struct Lock {
        int file;
        ~Lock() { close(file); }
    } lock{ open((output / "lock").c_str(), O_CREAT | O_RDWR | O_CLOEXEC, 0644) };
    while (flock(lock.file, LOCK_EX) != 0 && errno == EINTR) {
    }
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
    Stage stage = make_stage(sources, classes, setup.breakpoints, setup.variables);
    write_stage(stage_dir, stage.files);
    std::vector<int> numbers = build_numbers(builds);
    int number = numbers.empty() ? 1 : numbers.back() + 1;
    // The game's library has every script. The editor loads the other one, if there is one.
    struct Part {
        std::string entry, base;
        ProcessResult built;
    };
    std::vector<Part> parts = { { "entry.mojo", (builds / ("game_" + std::to_string(number))).string(), {} } };
    if (stage.files.count("tools_entry.mojo")) {
        parts.push_back({ "tools_entry.mojo", (builds / ("tools_" + std::to_string(number))).string(), {} });
    }

    // `mojo build` ignores mistakes in code that nothing calls; `precompile` reports them.
    ProcessResult checked;
    {
        std::vector<std::future<void>> running;
        running.push_back(std::async(std::launch::async, [&] { checked = mojo({ "precompile", "-I", package.string(), "game", "-o", (cache / "game.mojoc").string() }); }));
        for (Part &part : parts) {
            running.push_back(std::async(std::launch::async, [&] {
                std::vector<std::string> arguments = { "build", "--emit", "shared-lib", "-I", package.string(), part.entry, "-o", part.base + ".dylib",
                        // For any Apple Silicon Mac: without these, an exported game may need this Mac's processor and macOS.
                        "--target-triple", "arm64-apple-macosx13.0.0", "--target-cpu", "apple-m1",
                        "-Xlinker", "-undefined", "-Xlinker", "dynamic_lookup" };
                if (setup.exact_rounding) {  // otherwise a multiplication and an addition may become one operation
                    arguments.insert(arguments.end(), { "--fp-mode", "contract=off" });
                }
                part.built = mojo(arguments);
            }));
        }
    }

    auto give_up = [&](BuildResult result) {
        for (const Part &part : parts) {
            fs::remove(part.base + ".dylib");
            fs::remove(part.base + ".json");
        }
        return result;
    };
    std::vector<Diagnostic> errors = stage.errors;
    std::vector<const ProcessResult *> results = { &checked };
    for (const Part &part : parts) {
        results.push_back(&part.built);
    }
    bool good = stage.usable;
    for (const ProcessResult *r : results) {
        good = good && r->code == 0;
        if (r->code != 0 && errors.size() == stage.errors.size()) {
            for (Diagnostic &d : parse_diagnostics(r->output, stage_dir.string())) {
                errors.push_back(d);
            }
            if (std::all_of(errors.begin(), errors.end(), [](const Diagnostic &d) { return d.warning; })) {
                errors.push_back({ "", 0, 0, r->timed_out ? "the Mojo compiler took too long" : "the Mojo compiler failed:\n" + r->output });
            }
        }
    }
    if (!good) {
        return give_up(failed(errors));
    }

    // At their final paths, because macOS spends about 100 ms checking a new library the
    // first time it is loaded, and the game shouldn't wait for that.
    std::vector<std::future<ProcessResult>> describing;
    for (const Part &part : parts) {
        describing.push_back(std::async(std::launch::async, [&] {
            return run_process({ setup.describe, part.base + ".dylib", part.base + ".json" }, stage_dir.string(), compiler.environment, 10.0);
        }));
    }
    std::vector<ProcessResult> described;
    for (auto &result : describing) {
        described.push_back(result.get());
    }
    for (const ProcessResult &r : described) {
        if (r.code != 0) {
            return give_up(failed(std::vector<Diagnostic>{ describe_failure(r, sources) }));
        }
    }

    fs::path temporary = builds / "current.new";
    if (!write_file(temporary, std::to_string(number))) {
        return give_up(failed("can't write " + temporary.string()));
    }
    fs::rename(temporary, builds / "current");
    numbers.push_back(number);
    for (size_t i = 0; i + 3 < numbers.size(); i++) {
        for (const char *kind : { "game_", "tools_" }) {
            std::string old = (builds / (kind + std::to_string(numbers[i]))).string();
            fs::remove(old + ".dylib");
            fs::remove(old + ".json");
        }
    }
    return { number, errors, 0 };
}

BuildResult build_scripts(const BuildSetup &setup, const std::vector<ScriptSource> &sources) {
    auto start = std::chrono::steady_clock::now();
    BuildResult result;
    try {
        result = build(setup, sources);
        if (setup.breakpoints && result.number == 0) {
            // The mistake may be in the script, and then its line is right without them. Or else what was
            // added doesn't compile, and the game has to run anyway.
            BuildSetup plain = setup;
            plain.breakpoints = false;
            std::vector<Diagnostic> errors = std::move(result.errors);
            result = build(plain, sources);
            auto error = std::find_if(errors.begin(), errors.end(), [](const Diagnostic &d) { return !d.warning; });
            if (result.number != 0 && error != errors.end()) {
                // Perhaps it is only the variables, which a method may have given away in a way Gojo doesn't see.
                BuildSetup fewer = setup;
                fewer.variables = false;
                BuildResult stops = build(fewer, sources);
                std::string what = stops.number != 0 ? "the debugger doesn't show variables" : "breakpoints don't work";
                if (stops.number != 0) {
                    result = std::move(stops);
                }
                error->message = what + " now, because Gojo can't add them to this code: " + error->message;
                error->warning = true;
                result.errors.push_back(*error);
            }
        }
    } catch (const fs::filesystem_error &e) {
        result = failed(e.what());
    }
    result.seconds = std::chrono::duration<double>(std::chrono::steady_clock::now() - start).count();
    return result;
}
