#pragma once
#include "description.h"
#include "library.h"

#include <mutex>
#include <optional>
#include <set>
#include <unordered_set>
#include <vector>

namespace gojo {

struct GojoInstance;

// The loaded script library and the instances that use it. Only the game has one loaded.
class ScriptHost {
public:
    static ScriptHost *get();
    static void create();
    static void destroy();

    // The newest build's library on this computer, or nothing.
    static godot::String current_file();

    // Loads the build that `current` names, or an exported game's only one, unless a library is already loaded.
    bool load_current();
    // Called every frame, but does nothing in an exported game: swaps to a newer build when there is one, with no script running.
    void poll();
    // Reads what the current build contains, without loading its library. For the editor.
    bool load_description();
    const Description *description() const { return library || described ? &loaded : nullptr; }
    const Library *current_library() const { return library ? &*library : nullptr; }

    // Logs an error, unless this build already caused the same one.
    void report_once(const godot::String &problem);
    // Logs, once per build, that a script isn't in the loaded library.
    void report_absent(const godot::String &file);

    // Nodes with scripts may be made and freed on any thread.
    void add(GojoInstance *instance);
    void remove(GojoInstance *instance);

private:
    std::optional<Library> library;
    Description loaded;
    bool has(GojoInstance *instance);
    std::vector<GojoInstance *> all_instances();

    std::mutex lock;  // for instances
    std::unordered_set<GojoInstance *> instances;
    int64_t build = 0;       // loaded build, or 0
    int64_t bad_build = 0;   // a build that didn't load, so it is reported once
    uint64_t next_check = 0;  // milliseconds
    bool described = false;
    bool reported_missing = false;
    std::set<godot::String> reported;  // for this build

    bool load(const godot::String &library_file, const godot::String &description_file, godot::String &error);
    bool load_build(int64_t number, godot::String &error);
};

}  // namespace gojo
