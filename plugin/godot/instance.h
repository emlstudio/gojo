#pragma once
#include "script.h"

#include <map>

namespace gojo {

// One script attached to one node, in the game.
struct GojoInstance {
    godot::Object *owner;
    godot::Ref<GojoScript> script;
    const ScriptInfo *info = nullptr;
    void *data = nullptr;  // lives in the script library; null if the script isn't running
    std::map<godot::StringName, godot::Variant> kept;  // field values while it isn't running
    bool readied = false;
    bool on_main_thread = true;  // false for a node made on another thread, until Godot calls _ready
    bool *deleted = nullptr;  // set while a call is running, to notice if the call deletes this

    // Returns what Godot expects from Script::instance_create, or null with an error logged.
    static void *create(const godot::Ref<GojoScript> &script, godot::Object *owner);
    static bool has_method(const godot::StringName &method);

    ~GojoInstance();
    void start();     // creates the script object from the loaded library and gives it the kept values
    void catch_up();  // calls ready if Godot did so while the script wasn't running
    void stop();      // keeps the values and destroys the script object
    bool set(const godot::StringName &name, const godot::Variant &value);
    bool get(const godot::StringName &name, godot::Variant &value) const;
    void run(bool ready, double delta);
    void call(const godot::StringName &method, const godot::Variant **args, int64_t count, GDExtensionCallError &error);
};

}  // namespace gojo
