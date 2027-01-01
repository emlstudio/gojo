#pragma once
#include "script.h"

#include <deque>
#include <map>

namespace gojo {

struct WaitingCall {
    godot::StringName method;  // or a field, to be set to the only argument
    std::vector<godot::Variant> args;
    bool sets = false;
    bool local_rpc = false;  // the script's own part of an rpc() with call_local
};

// One script attached to one node, in the game, or in the editor if it is a tool script.
struct GojoInstance {
    godot::Object *owner;
    godot::Ref<GojoScript> script;
    const ScriptInfo *info = nullptr;
    void *godots = nullptr;  // Godot's own object for this
    void *data = nullptr;  // lives in the script library; null if the script isn't running
    std::map<godot::StringName, godot::Variant> kept;  // field values while it isn't running
    bool readied = false;
    bool on_main_thread = true;  // false for what was made on another thread, until its script starts: see wake
    bool waking = false;
    uint8_t called = 0;  // which callbacks Godot was told to call, as bits
    bool late = false;  // in the editor: put on a node that is in the scene already, and not begun yet
    bool *repeats = nullptr;  // set while Godot makes such a call again, which runs at once
    bool stopped = false;  // by a mistake, until the next build. `data` is null then, and `info` isn't.
    bool *deleted = nullptr;  // set while a method is running, to notice if it deletes this
    std::deque<WaitingCall> waiting;  // calls made while a method was running

    // Returns what Godot expects from Script::instance_create, or null with an error logged.
    static void *create(const godot::Ref<GojoScript> &script, godot::Object *owner);

    ~GojoInstance();
    void start();     // creates the script object from the loaded library and gives it the kept values
    void wake();      // starts the script of a resource that was made on another thread, when this one first uses it
    void catch_up();  // after a new build: calls ready if Godot did so while the script wasn't running, and updates callbacks
    void begin();     // for a script put on a node that has been in the editor for a while: as if the node were new
    void stop();      // keeps the values and destroys the script object
    bool set(const godot::StringName &name, const godot::Variant &value);
    bool get(const godot::StringName &name, godot::Variant &value) const;
    // Whether the script may be attached to this node.
    static bool fits(const ScriptInfo *info, godot::Object *owner);
    // The instance on an object, or null.
    static GojoInstance *on(const godot::Object *object);
    // The instance whose method is running now, or null.
    static GojoInstance *running();
    // The one with this script object, if a method of it is running, or null.
    static GojoInstance *running_with(const void *data);
    // Whether any script is running, even one whose instance is gone.
    static bool any_running();
    // After a mistake ended a method. What it was changing may be half done, so the script object can't be
    // used or even destroyed. Keeps what can't be half done, such as numbers, for after the next build.
    void abandon();
    bool busy() const { return deleted != nullptr; }

    void notify(int32_t what);
    bool has_method(const godot::StringName &method) const;
    // Runs a method with arguments of the right types, then the calls that had to wait for it. A script's
    // methods never run inside each other, because Mojo relies on nothing else changing the script's
    // fields. So if one is running already, this call waits too, or fails if it has a result.
    godot::Variant call_method(const Method &method, const std::vector<godot::Variant> &args);
    godot::Variant call(const godot::StringName &method, const godot::Variant **args, int64_t count, GDExtensionCallError &error);

private:
    void start_here();
    void store(const Field &field, const godot::Variant &value);
    uint8_t callbacks() const;  // which the script has
    void tell_callbacks();
    void check_connections() const;  // logs those that the new build no longer fits
    void ready();
};

}  // namespace gojo
