#include "host.h"

#include "instance.h"

#include <godot_cpp/classes/file_access.hpp>
#include <godot_cpp/classes/project_settings.hpp>
#include <godot_cpp/classes/time.hpp>
#include <godot_cpp/core/error_macros.hpp>
#include <godot_cpp/godot.hpp>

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

bool ScriptHost::load(int64_t number, String &error) {
    String base = String(BUILD_DIR) + "game_" + String::num_int64(number);
    Description next_description;
    if (!next_description.load(base + ".json", error)) {
        return false;
    }
    std::string reason;
    String path = ProjectSettings::get_singleton()->globalize_path(base + ".dylib");
    std::optional<Library> next = Library::open(path.utf8().get_data(), GOJO_API_HASH, reason);
    if (!next) {
        error = String::utf8(reason.c_str());
        return false;
    }
    // Every value must leave the old library, and be destroyed by it, before it closes.
    for (GojoInstance *instance : instances) {
        instance->stop();
    }
    std::optional<Library> old = std::move(library);
    library = std::move(next);
    loaded = std::move(next_description);
    build = number;
    absent.clear();
    for (GojoInstance *instance : instances) {
        instance->start();
    }
    return true;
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
    int64_t number = current_build();
    String error = "there is no build yet; open the project in the editor to build its scripts";
    if (number != 0 && number != bad_build && load(number, error)) {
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
    if (library && absent.insert(file).second) {
        ERR_PRINT(vformat("%s isn't in the current build, so its nodes don't run", file));
    }
}

void ScriptHost::poll() {
    uint64_t now = Time::get_singleton()->get_ticks_msec();
    if (instances.empty() || now < next_check) {
        return;
    }
    next_check = now + 100;
    int64_t number = current_build();
    if (number == 0 || number == build || number == bad_build) {
        return;
    }
    String error;
    bad_build = load(number, error) ? 0 : number;
    if (bad_build) {
        ERR_PRINT(vformat("Gojo can't load build game_%d, so the last one keeps running: %s", number, error));
    }
}

struct Method {
    const char *class_name, *name;
    int64_t hash;
};

static const Method METHODS[] = {
    { "Node2D", "set_position", 743155724 },
    { "Node2D", "get_position", 3341600327 },
    { "Node", "queue_free", 3218959716 },
};

}  // namespace gojo

void gojo_host_call(int32_t method, uint64_t object_id, const void *const *args, void *ret) {
    const gojo::Method &m = gojo::METHODS[method];
    GDExtensionObjectPtr object = gdextension_interface::object_get_instance_from_id(object_id);
    if (!object) {
        ERR_PRINT(vformat("%s.%s called on a freed object", m.class_name, m.name));
        return;
    }
    static GDExtensionMethodBindPtr binds[std::size(gojo::METHODS)];
    if (!binds[method]) {
        StringName class_name(m.class_name), name(m.name);
        binds[method] = gdextension_interface::classdb_get_method_bind(class_name._native_ptr(), name._native_ptr(), m.hash);
    }
    gdextension_interface::object_method_bind_ptrcall(binds[method], object, args, ret);
}
