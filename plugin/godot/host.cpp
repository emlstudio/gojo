#include "host.h"

#include "instance.h"

#include <godot_cpp/classes/file_access.hpp>
#include <godot_cpp/classes/os.hpp>
#include <godot_cpp/classes/project_settings.hpp>
#include <godot_cpp/classes/time.hpp>
#include <godot_cpp/core/error_macros.hpp>

using namespace godot;

namespace gojo {

static const char *BUILD_DIR = "res://.godot/gojo/build/";
static ScriptHost *singleton = nullptr;

ScriptHost *ScriptHost::get() { return singleton; }
void ScriptHost::create() { singleton = new ScriptHost(); }
void ScriptHost::destroy() {
    delete singleton;
    singleton = nullptr;
}

static int64_t current_build() {
    String file = String(BUILD_DIR) + "current";
    return FileAccess::file_exists(file) ? FileAccess::get_file_as_string(file).to_int() : 0;
}

String ScriptHost::current_file() {
    int64_t number = current_build();
    return number ? ProjectSettings::get_singleton()->globalize_path(String(BUILD_DIR) + "game_" + String::num_int64(number) + ".dylib") : String();
}

// Whether this is a game that was exported, rather than run from the editor.
static bool exported() {
    static const bool is = OS::get_singleton()->has_feature("template");
    return is;
}

bool ScriptHost::load_build(int64_t number, String &error) {
    String base = String(BUILD_DIR) + "game_" + String::num_int64(number);
    if (!load(ProjectSettings::get_singleton()->globalize_path(base + ".dylib"), base + ".json", error)) {
        return false;
    }
    build = number;
    return true;
}

bool ScriptHost::load(const String &library_file, const String &description_file, String &error) {
    Description next_description;
    if (!next_description.load(description_file, error)) {
        return false;
    }
    std::string reason;
    std::optional<Library> next = Library::open(library_file.utf8().get_data(), GOJO_API_HASH, reason);
    if (!next) {
        error = String::utf8(reason.c_str());
        return false;
    }
    // Every value must leave the old library, and be destroyed by it, before it closes.
    for (GojoInstance *instance : all_instances()) {
        instance->stop();
    }
    std::optional<Library> old = std::move(library);
    library = std::move(next);
    loaded = std::move(next_description);
    reported.clear();
    // From here on script code runs, and it may add and free nodes with scripts.
    std::vector<GojoInstance *> waiting = all_instances();
    for (GojoInstance *instance : waiting) {
        if (has(instance) && instance->on_main_thread) {
            instance->start();
        }
    }
    for (GojoInstance *instance : waiting) {
        if (has(instance)) {
            instance->catch_up();
        }
    }
    return true;
}

void ScriptHost::add(GojoInstance *instance) {
    std::lock_guard<std::mutex> guard(lock);
    instances.insert(instance);
}

void ScriptHost::remove(GojoInstance *instance) {
    std::lock_guard<std::mutex> guard(lock);
    instances.erase(instance);
}

bool ScriptHost::has(GojoInstance *instance) {
    std::lock_guard<std::mutex> guard(lock);
    return instances.count(instance) != 0;
}

std::vector<GojoInstance *> ScriptHost::all_instances() {
    std::lock_guard<std::mutex> guard(lock);
    return { instances.begin(), instances.end() };
}

bool ScriptHost::load_description() {
    Description next;
    String ignored;
    if (!next.load(String(BUILD_DIR) + "game_" + String::num_int64(current_build()) + ".json", ignored)) {
        return false;
    }
    loaded = std::move(next);
    described = true;
    return true;
}

bool ScriptHost::load_current() {
    if (library) {
        return true;
    }
    if (exported()) {
        String error;
        String folder = OS::get_singleton()->get_executable_path().get_base_dir().path_join("../Frameworks");
        if (!reported_missing && !load(folder.path_join("game.dylib"), "res://.gojo/game.json", error)) {
            reported_missing = true;
            ERR_PRINT("Gojo can't run the game's scripts: " + error);
        }
        return library.has_value();
    }
    int64_t number = current_build();
    String error = "there is no build yet; open the project in the editor to build its scripts";
    if (number != 0 && number != bad_build && load_build(number, error)) {
        return true;
    }
    if (!reported_missing) {
        reported_missing = true;
        bad_build = number;
        ERR_PRINT("Gojo can't run the project's scripts: " + error);
    }
    return false;
}

void ScriptHost::report_absent(const String &file) {
    if (library) {
        report_once(vformat("%s isn't in the current build, so its nodes don't run", file));
    }
}

void ScriptHost::report_once(const String &problem) {
    if (reported.insert(problem).second) {
        ERR_PRINT(problem);
    }
}

void ScriptHost::poll() {
    if (exported()) {
        return;
    }
    uint64_t now = Time::get_singleton()->get_ticks_msec();
    if (now < next_check || all_instances().empty()) {
        return;
    }
    next_check = now + 100;
    int64_t number = current_build();
    if (number == 0 || number == build || number == bad_build) {
        return;
    }
    String error;
    bad_build = load_build(number, error) ? 0 : number;
    if (bad_build) {
        ERR_PRINT(vformat("Gojo can't load build game_%d, so the last one keeps running: %s", number, error));
    }
}

}  // namespace gojo
