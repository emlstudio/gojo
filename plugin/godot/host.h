#pragma once
#include "description.h"
#include "library.h"

#include <optional>
#include <set>
#include <unordered_set>

namespace gojo {

struct GojoInstance;

// The loaded script library and the instances that use it. Only the game has one loaded.
class ScriptHost {
public:
    static ScriptHost *get();
    static void create();
    static void destroy();

    // Loads the build that `current` names, unless a library is already loaded.
    bool load_current();
    // Called every frame: swaps to a newer build when there is one, with no script running.
    void poll();
    // Reads what the current build contains, without loading its library. For the editor.
    bool load_description();
    const Description *description() const { return library || described ? &loaded : nullptr; }
    const Library *current_library() const { return library ? &*library : nullptr; }

    // Logs, once per build, that a script isn't in the loaded library.
    void report_absent(const godot::String &file);

    void add(GojoInstance *instance) { instances.insert(instance); }
    void remove(GojoInstance *instance) { instances.erase(instance); }

private:
    std::optional<Library> library;
    Description loaded;
    std::unordered_set<GojoInstance *> instances;
    int64_t build = 0;       // loaded build, or 0
    int64_t bad_build = 0;   // a build that didn't load, so it is reported once
    uint64_t next_check = 0;  // milliseconds
    bool described = false;
    bool reported_missing = false;
    std::set<godot::String> absent;  // scripts already reported for this build

    bool load(int64_t number, godot::String &error);
};

}  // namespace gojo
