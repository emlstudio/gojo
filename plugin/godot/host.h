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

// The loaded script library and the instances that use it. The game loads the one with every script,
// the editor only the one with tool scripts, if there are any.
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
    // For the editor: swaps to the current build's tool scripts, unless a script is running or they are off.
    void update_tools();
    // They stay off when the last editor didn't close normally, until this is called.
    void allow_tools();
    // Where the loaded library is, or nothing.
    godot::String loaded_file() const { return library ? file : godot::String(); }
    // For the editor: begins the scripts that were put on nodes in the scene, children first.
    void begin_late();
    bool has_late = false;
    bool tools_are_off() const { return tools_off; }

    // Reads what the current build contains, without loading its library. For the editor.
    bool load_description();
    const Description *description() const { return described ? &loaded : nullptr; }
    // A script in the loaded library, or null. In the editor that is only for tool scripts.
    const ScriptInfo *runnable(const godot::String &file) const { return library ? running.find(file) : nullptr; }
    const Library *current_library() const { return library ? &*library : nullptr; }

    // Logs an error, unless this build already caused the same one.
    void report_once(const godot::String &problem);
    // False if it was reported already, since the last build was loaded.
    bool is_new(const godot::String &problem) { return reported.insert(problem).second; }
    // Logs, once per build, that a script isn't in the loaded library.
    void report_absent(const godot::String &file);

    // Nodes with scripts may be made and freed on any thread.
    void add(GojoInstance *instance);
    void remove(GojoInstance *instance);
    std::vector<GojoInstance *> all_instances();
    // The instance on an object, or null.
    GojoInstance *find(const godot::Object *owner);

    ~ScriptHost();

private:
    std::optional<Library> library;
    Description running;  // what is in it
    Description loaded;   // every script in the build
    godot::String file;   // where it came from
    bool tools_off = false;
    bool tools_noted = false;  // that this process runs tool scripts, in the file tools_running
    bool has(GojoInstance *instance);
    std::mutex lock;  // for instances
    std::unordered_set<GojoInstance *> instances;
    int64_t build = 0;       // loaded build, or 0
    int64_t bad_build = 0;   // a build that didn't load, so it is reported once
    uint64_t next_check = 0;  // milliseconds
    bool described = false;
    bool reported_missing = false;
    std::set<godot::String> reported;  // for this build

    bool load(const godot::String &library_file, const godot::String &description_file, godot::String &error);
    void swap(std::optional<Library> next, Description next_description);
    bool claim_tools();
    bool load_build(int64_t number, godot::String &error);
};

}  // namespace gojo
