#include "builder.h"

#include "system.h"

#include <godot_cpp/classes/project_settings.hpp>
#include <godot_cpp/classes/time.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/core/error_macros.hpp>

#include <filesystem>

using namespace godot;
namespace fs = std::filesystem;

namespace gojo {

static const char *MOJO_SETTING = "gojo/toolchain/mojo_path";
static const char *ROUNDING_SETTING = "gojo/toolchain/exact_rounding";

static bool exact_rounding() { return ProjectSettings::get_singleton()->get_setting(ROUNDING_SETTING, false); }

static std::string global_path(const String &path) {
    return ProjectSettings::get_singleton()->globalize_path(path).utf8().get_data();
}

// The project setting, or else pixi's Mojo in the project folder or the nearest one above it.
std::string GojoBuilder::find_mojo() {
    String chosen = ProjectSettings::get_singleton()->get_setting(MOJO_SETTING, "");
    if (!chosen.is_empty()) {
        return global_path(chosen);
    }
    const char *inside = ".pixi/envs/default/bin/mojo";
    fs::path project = fs::path(global_path("res://")).lexically_normal();
    if (!project.has_filename()) {
        project = project.parent_path();
    }
    for (fs::path folder = project;; folder = folder.parent_path()) {
        std::error_code ignored;
        if (fs::exists(folder / inside, ignored)) {
            return (folder / inside).string();
        }
        if (folder == folder.parent_path()) {
            return (project / inside).string();
        }
    }
}

// The compiler, when it was installed and how it has to round, to notice when any of these changes.
static std::string find_compiler() {
    std::string path = GojoBuilder::find_mojo();
    std::error_code missing;
    auto time = fs::last_write_time(path, missing);
    return path + " " + (missing ? "missing" : std::to_string((long long)(time.time_since_epoch().count()))) + (exact_rounding() ? " exact" : "");
}

GojoBuilder::Files GojoBuilder::scan() const {
    Files files;
    fs::path project = global_path("res://");
    for (const std::string &path : list_sources(project.string())) {
        std::error_code gone;
        auto time = fs::last_write_time(project / path, gone);
        auto size = fs::file_size(project / path, gone);
        if (!gone) {
            files[path] = { int64_t(time.time_since_epoch().count()), uint64_t(size) };
        }
    }
    return files;
}

void GojoBuilder::start(const Files &files, bool for_breakpoints) {
    built = files;
    built_for_breakpoints = for_breakpoints;
    built_with = find_compiler();
    any_build = true;
    BuildSetup setup{ find_mojo(), global_path("res://addons/gojo/mojo/godot"), global_path("res://addons/gojo/bin/" DESCRIBE_PROGRAM), global_path("res://.godot/gojo"), for_breakpoints, true, exact_rounding() };
    running = std::async(std::launch::async, [setup, project = global_path("res://")] { return build_scripts(setup, read_sources(project)); });
}

void GojoBuilder::finish() {
    last = running.get();
    report();
    emit_signal("build_finished", last.number != 0);
}

void GojoBuilder::report() const {
    for (const Diagnostic &d : last.errors) {
        String message = String::utf8(d.message.c_str());
        if (d.path.empty()) {
            ERR_PRINT(message);
            continue;
        }
        String path = "res://" + String::utf8(d.path.c_str());
        _err_print_error("", path.utf8().get_data(), d.line, vformat("%s:%d:%d: %s", path, d.line, d.column, message), false, d.warning);
    }
}

void GojoBuilder::poll() {
    if (running.valid()) {
        if (running.wait_for(std::chrono::seconds(0)) != std::future_status::ready) {
            return;
        }
        finish();
    }
    uint64_t now = Time::get_singleton()->get_ticks_msec();
    if (now < next_scan) {
        return;
    }
    next_scan = now + 250;
    Files files = scan();
    if (any_build && files == built && built_with == find_compiler() && built_for_breakpoints == breakpoints) {
        waiting_for_missing = false;
        return;
    }
    // Some editors save by replacing the file, so one that vanished may be back in a moment.
    bool missing = false;
    for (auto &file : built) {
        missing = missing || !files.count(file.first);
    }
    if (missing && !waiting_for_missing) {
        waiting_for_missing = true;
        return;
    }
    waiting_for_missing = false;
    start(files, breakpoints);
}

bool GojoBuilder::build_now(bool for_breakpoints) {
    if (running.valid()) {
        finish();
    }
    Files files = scan();
    // A failure with no place in a script may have been put right outside the project.
    bool retry = last.number == 0;
    for (const Diagnostic &d : last.errors) {
        retry = retry && d.path.empty();
    }
    if (!any_build || files != built || built_with != find_compiler() || built_for_breakpoints != for_breakpoints || retry) {
        start(files, for_breakpoints);
        finish();
    } else if (last.number == 0) {
        report();  // so that Play says why it does nothing
    }
    return last.number != 0;
}

void GojoBuilder::catch_up() {
    std::error_code none;
    auto time = fs::last_write_time(global_path("res://.godot/gojo/build/current"), none);
    int64_t newest = none ? INT64_MIN : int64_t(time.time_since_epoch().count());
    for (auto &file : scan()) {
        if (file.second.first > newest) {
            build_and_wait();
            return;
        }
    }
}

Array GojoBuilder::get_errors() const {
    Array list;
    for (const Diagnostic &d : last.errors) {
        if (d.warning) {
            continue;  // these are for marking scripts as broken
        }
        Dictionary e;
        e["path"] = d.path.empty() ? String() : "res://" + String::utf8(d.path.c_str());
        e["line"] = d.line;
        e["column"] = d.column;
        e["message"] = String::utf8(d.message.c_str());
        list.push_back(e);
    }
    return list;
}

void GojoBuilder::_bind_methods() {
    ClassDB::bind_method(D_METHOD("poll"), &GojoBuilder::poll);
    ClassDB::bind_method(D_METHOD("build_and_wait"), &GojoBuilder::build_and_wait);
    ClassDB::bind_method(D_METHOD("build_to_export"), &GojoBuilder::build_to_export);
    ClassDB::bind_method(D_METHOD("set_breakpoints", "needed"), &GojoBuilder::set_breakpoints);
    ClassDB::bind_method(D_METHOD("is_building"), &GojoBuilder::is_building);
    ClassDB::bind_method(D_METHOD("get_errors"), &GojoBuilder::get_errors);
    ADD_SIGNAL(MethodInfo("build_finished", PropertyInfo(Variant::BOOL, "ok")));
}

}  // namespace gojo
