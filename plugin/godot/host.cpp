#include "host.h"

#include "debugger.h"
#include "instance.h"

#include <godot_cpp/classes/dir_access.hpp>
#include <godot_cpp/classes/engine.hpp>
#include <godot_cpp/classes/file_access.hpp>
#include <godot_cpp/classes/node.hpp>
#include <godot_cpp/classes/os.hpp>
#include <godot_cpp/classes/project_settings.hpp>
#include <godot_cpp/classes/time.hpp>
#include <godot_cpp/core/error_macros.hpp>

#include <algorithm>
#include <libproc.h>
#include <unistd.h>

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
    String base = String(BUILD_DIR) + (Engine::get_singleton()->is_editor_hint() ? "tools_" : "game_") + String::num_int64(number);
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
    swap(std::move(next), std::move(next_description));
    file = library_file;
    return true;
}

void ScriptHost::swap(std::optional<Library> next, Description next_description) {
    // Every value must leave the old library, and be destroyed by it, before it closes.
    for (GojoInstance *instance : all_instances()) {
        instance->stop();
    }
    forget_breakpoints();
    std::optional<Library> old = std::move(library);
    library = std::move(next);
    running = std::move(next_description);
    if (!Engine::get_singleton()->is_editor_hint()) {
        loaded = running;
        described = true;
    }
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

GojoInstance *ScriptHost::find(const Object *owner) {
    std::lock_guard<std::mutex> guard(lock);
    for (GojoInstance *instance : instances) {
        if (instance->owner == owner) {
            return instance;
        }
    }
    return nullptr;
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
    if (library || Engine::get_singleton()->is_editor_hint()) {
        return library.has_value();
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
    if (library && !Engine::get_singleton()->is_editor_hint()) {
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

// Whether a process is this same program. IDs are used again, so there being one isn't enough.
static bool is_godot(pid_t id) {
    char its[PROC_PIDPATHINFO_MAXSIZE] = "", own[PROC_PIDPATHINFO_MAXSIZE] = "";
    return id > 0 && id != getpid() && proc_pidpath(id, its, sizeof its) > 0 && proc_pidpath(getpid(), own, sizeof own) > 0 && String(its) == String(own);
}

// The processes that run this project's tool scripts, one to a line. Each takes itself off when it closes
// normally, so one that isn't there any more has crashed. More than one editor may have the project open.
static const char *TOOLS_FILE = "res://.godot/gojo/tools_running";

static PackedStringArray noted_processes() {
    return FileAccess::file_exists(TOOLS_FILE) ? FileAccess::get_file_as_string(TOOLS_FILE).split("\n", false) : PackedStringArray();
}

static void note_processes(const PackedStringArray &ids) {
    if (ids.is_empty()) {
        DirAccess::remove_absolute(TOOLS_FILE);
    } else if (Ref<FileAccess> file = FileAccess::open(TOOLS_FILE, FileAccess::WRITE); file.is_valid()) {
        file->store_string(String("\n").join(ids));
    }
}

// Notes that tool scripts are about to run here. False if an editor that noted it didn't close normally.
bool ScriptHost::claim_tools() {
    if (tools_noted) {
        return true;
    }
    PackedStringArray ids = noted_processes();
    for (const String &id : ids) {
        if (!is_godot(pid_t(id.to_int()))) {
            return false;
        }
    }
    ids.push_back(String::num_int64(getpid()));
    note_processes(ids);
    tools_noted = true;
    return true;
}

void ScriptHost::allow_tools() {
    PackedStringArray there;
    for (const String &id : noted_processes()) {
        if (is_godot(pid_t(id.to_int()))) {
            there.push_back(id);
        }
    }
    note_processes(there);
    tools_off = false;
    update_tools();
}

ScriptHost::~ScriptHost() {
    if (tools_noted) {
        PackedStringArray ids = noted_processes();
        ids.erase(String::num_int64(getpid()));
        note_processes(ids);
    }
}

void ScriptHost::begin_late() {
    if (!has_late || GojoInstance::any_running()) {
        return;
    }
    has_late = false;
    std::vector<std::pair<uint64_t, Node *>> nodes;
    for (GojoInstance *instance : all_instances()) {
        if (instance->late) {
            nodes.push_back({ instance->owner->get_instance_id(), Object::cast_to<Node>(instance->owner) });
        }
    }
    // As Godot does when a scene opens. Nodes in tabs behind this one only wait for that.
    auto hidden = std::stable_partition(nodes.begin(), nodes.end(), [](auto &node) { return node.second->is_inside_tree(); });
    std::sort(nodes.begin(), hidden, [](auto &a, auto &b) {
        return a.second != b.second && (b.second->is_ancestor_of(a.second) || (!a.second->is_ancestor_of(b.second) && b.second->is_greater_than(a.second)));
    });
    for (auto &[id, node] : nodes) {
        Object *owner = ObjectDB::get_instance(id);  // unless a script that began before it freed it
        GojoInstance *instance = owner ? find(owner) : nullptr;
        if (instance && instance->late) {
            instance->begin();
        }
    }
}

void ScriptHost::update_tools() {
    int64_t number = current_build();
    if (tools_off || number == 0 || number == build || number == bad_build || GojoInstance::any_running()) {
        return;
    }
    if (!FileAccess::file_exists(String(BUILD_DIR) + "tools_" + String::num_int64(number) + ".json")) {
        if (library) {
            swap(std::nullopt, {});
        }
        build = number;
    } else if (!claim_tools()) {
        tools_off = true;
        WARN_PRINT("Godot didn't close normally last time, maybe because of a mistake in a tool script, so Mojo tool scripts are off. "
                   "Project > Tools > Run Mojo Tool Scripts turns them on");
        return;
    } else {
        String error;
        bad_build = load_build(number, error) ? 0 : number;
        if (bad_build) {
            ERR_PRINT(vformat("Gojo can't load the tool scripts of build %d: %s", number, error));
        }
    }
    GojoScript::reattach();
}

}  // namespace gojo
