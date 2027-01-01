// Signals, and calls between scripts. Both go by a method's name, so they survive a new build.
#include "host.h"
#include "instance.h"

#include <godot_cpp/classes/class_db_singleton.hpp>
#include <godot_cpp/classes/engine.hpp>
#include <godot_cpp/classes/node.hpp>
#include <godot_cpp/classes/scene_tree.hpp>
#include <godot_cpp/classes/scene_tree_timer.hpp>
#include <godot_cpp/core/error_macros.hpp>
#include <godot_cpp/variant/utility_functions.hpp>

using namespace godot;
using namespace gojo;

static StringName name_in(const GojoValue *text) { return String(to_variant(*text)); }

// Whether a signal that sends the first could call a method that takes the second.
static bool could_be(const GojoType &sent, const GojoType &taken) {
    auto is_text = [](Variant::Type t) { return t == Variant::STRING || t == Variant::STRING_NAME || t == Variant::NODE_PATH; };
    auto is_number = [](Variant::Type t) { return t == Variant::INT || t == Variant::FLOAT; };
    if (sent.type == Variant::NIL || taken.any) {  // anything
        return true;
    }
    if (sent.type == Variant::OBJECT && taken.type == Variant::OBJECT) {
        ClassDBSingleton *classes = ClassDBSingleton::get_singleton();
        return !classes->class_exists(sent.class_name) || classes->is_parent_class(sent.class_name, taken.class_name) ||
                classes->is_parent_class(taken.class_name, sent.class_name);
    }
    return sent.type == taken.type || (is_number(sent.type) && is_number(taken.type)) || (is_text(sent.type) && is_text(taken.type)) ||
            (taken.element && sent.type >= Variant::ARRAY);
}

static String object_class(const Variant &value) {
    Object *object = value.get_validated_object();
    return object ? object->get_class() : String("null");
}

static String listed(const std::vector<GojoType> &types) {
    String out;
    for (const GojoType &type : types) {
        out += (out.is_empty() ? "" : ", ") + type.name();
    }
    return "(" + out + ")";
}

// Why a signal can't call a method, or nothing.
static String obstacle(Object *source, const StringName &signal, const ScriptInfo &script, const StringName &name) {
    String path = "res://" + script.path;
    const Method *method = script.find_method(name);
    if (!method) {
        return vformat("%s has no method %s, so %s can't be connected to it", path, name, signal);
    }
    TypedArray<Dictionary> signals = source->get_signal_list();
    for (int i = 0; i < signals.size(); i++) {
        Dictionary found = signals[i];
        if (StringName(found["name"]) != signal) {
            continue;
        }
        std::vector<GojoType> sent;
        Array args = found["args"];
        for (int j = 0; j < args.size(); j++) {
            Dictionary arg = args[j];
            sent.push_back({ Variant::Type(int(arg["type"])), StringName(arg["class_name"]) });
        }
        bool fits = sent.size() == method->types.size();
        for (size_t j = 0; fits && j < sent.size(); j++) {
            fits = could_be(sent[j], method->types[j]);
        }
        return fits ? String() : vformat("%s in %s takes %s, but %s sends %s, so they can't be connected", name, path, listed(method->types), signal, listed(sent));
    }
    return source->has_signal(signal) ? String() : vformat("This %s has no signal %s, so it can't be connected to %s in %s", source->get_class(), signal, name, path);
}

// Godot says nothing when it skips a connection to a method that is gone.
void GojoInstance::check_connections() const {
    TypedArray<Dictionary> connections = owner->get_incoming_connections();
    for (int i = 0; i < connections.size(); i++) {
        Dictionary connection = connections[i];
        Callable callable = connection["callable"];
        Signal signal = connection["signal"];
        StringName method = callable.get_method();
        // Custom ones are Godot's own, or have bound arguments, which change what a method has to take.
        bool nodes_own = !info->find_method(method) && ClassDBSingleton::get_singleton()->class_has_method(owner->get_class(), method);
        if (callable.is_custom() || callable.get_object() != owner || !signal.get_object() || nodes_own) {
            continue;
        }
        String problem = obstacle(signal.get_object(), signal.get_name(), *info, method);
        if (!problem.is_empty()) {
            ScriptHost::get()->report_once(problem);
        }
    }
}

void gojo_host_after(double seconds, uint64_t id, const GojoValue *method_text) {
    StringName name = name_in(method_text);
    Object *object = id ? ObjectDB::get_instance(id) : nullptr;
    SceneTree *tree = Object::cast_to<SceneTree>(Engine::get_singleton()->get_main_loop());
    GojoInstance *script = object ? GojoInstance::on(object) : nullptr;
    const Method *method = script && script->info ? script->info->find_method(name) : nullptr;
    if (!object || !tree) {
        ERR_PRINT(vformat("Godot.after can't call %s: %s", name, object ? "there is no scene tree" : "its object is gone"));
    } else if (!method && !object->has_method(name)) {
        ERR_PRINT(vformat("Godot.after: %s has no method %s", script ? "res://" + script->script->file() : "this " + object->get_class(), name));
    } else if (method && !method->types.empty()) {
        ERR_PRINT(vformat("Godot.after: %s in res://%s takes %s, but it is called with nothing", name, script->script->file(), listed(method->types)));
    } else {
        // A node that runs while the game is paused has its delays go on too.
        Node *node = Object::cast_to<Node>(object);
        while (node && node->get_process_mode() == Node::PROCESS_MODE_INHERIT) {
            node = node->get_parent();
        }
        bool always = node && (node->get_process_mode() == Node::PROCESS_MODE_ALWAYS || node->get_process_mode() == Node::PROCESS_MODE_WHEN_PAUSED);
        tree->create_timer(seconds, always)->connect("timeout", Callable(object, name));
    }
}

void gojo_host_connect(uint64_t id, const GojoValue *signal_text, const GojoValue *method_text, uint8_t connect) {
    StringName signal = name_in(signal_text), method = name_in(method_text);
    Object *source = id ? ObjectDB::get_instance(id) : nullptr;
    GojoInstance *script = GojoInstance::running();
    if (!source) {
        ERR_PRINT(vformat("%s of a freed object can't be connected to %s", signal, method));
    } else if (!script) {
        ERR_PRINT(vformat("%s can only be connected to %s while a method of a script that has a node is running", signal, method));
    } else if (!connect) {
        source->disconnect(signal, Callable(script->owner, method));
    } else if (String problem = obstacle(source, signal, *script->info, method); !problem.is_empty()) {
        ERR_PRINT(problem);
    } else {
        source->connect(signal, Callable(script->owner, method));
    }
}

void gojo_host_emit(uint64_t id, const GojoValue *signal, const GojoValue *args, int32_t count) {
    Array all;
    all.push_back(name_in(signal));
    for (int32_t i = 0; i < count; i++) {
        all.push_back(to_variant(args[i]));  // which uses up the boxes, so this comes before any return
    }
    Object *owner = id ? ObjectDB::get_instance(id) : nullptr;
    if (!owner) {
        ERR_PRINT(vformat("%s was emitted without a node: scripts can't emit in __init__, or after their node is freed", name_in(signal)));
        return;
    }
    owner->callv("emit_signal", all);
}

void gojo_host_call_script(uint64_t target, const GojoValue *method_text, const GojoValue *args, int32_t count, GojoValue *ret) {
    StringName name = name_in(method_text);
    std::vector<Variant> values(static_cast<size_t>(count));
    for (size_t i = 0; i < values.size(); i++) {
        values[i] = to_variant(args[i]);
    }
    Object *object = target ? ObjectDB::get_instance(target) : nullptr;
    if (!object) {
        ERR_PRINT(vformat("%s was called on a node that doesn't exist", name));
        return;
    }
    GojoInstance *script = GojoInstance::on(object);
    const Method *method = script && (script->data || script->stopped) ? script->info->find_method(name) : nullptr;
    std::vector<GojoType> given;
    bool fits = method && method->types.size() == values.size();
    for (size_t i = 0; i < values.size(); i++) {
        given.push_back({ values[i].get_type(), StringName(values[i].get_type() == Variant::OBJECT ? object_class(values[i]) : String()) });
        fits = fits && convert(Variant(values[i]), method->types[i], values[i]);
    }
    if (!fits && !script && Engine::get_singleton()->is_editor_hint()) {
        ERR_PRINT(vformat("%s can't be called in the editor on %s, because its script isn't a ToolScript", name, object->get_class()));
        return;
    }
    if (!fits) {
        ERR_PRINT(vformat("This %s has no script with a method %s that takes %s", object->get_class(), name, listed(given)));
        return;
    }
    Variant result = script->stopped ? UtilityFunctions::type_convert(Variant(), method->returns.type) : script->call_method(*method, values);
    *ret = give(result, method->returns);
}

// The script on an object if it has the field, or else null with an error logged.
static GojoInstance *with_field(uint64_t target, const StringName &name, const char *done) {
    Object *object = target ? ObjectDB::get_instance(target) : nullptr;
    if (!object) {
        ERR_PRINT(vformat("%s of a node that doesn't exist was %s", name, done));
        return nullptr;
    }
    GojoInstance *script = GojoInstance::on(object);
    if (script && (script->data || script->stopped) && script->info->find(name)) {
        return script;
    }
    bool editor = !script && Engine::get_singleton()->is_editor_hint();
    ERR_PRINT(vformat(editor ? "This %s has no script with a field %s that runs in the editor: only a ToolScript does" : "This %s has no script with a field %s", object->get_class(), name));
    return nullptr;
}

void gojo_host_get_field(uint64_t target, const GojoValue *name_text, const GojoValue *type_text, GojoValue *value) {
    StringName name = name_in(name_text);
    GojoInstance *script = with_field(target, name, "read");
    GojoType type = gojo_type(to_variant(*type_text));
    Variant found, wanted;
    if (!script || !script->get(name, found)) {
        return;
    }
    if (!convert(found, type, wanted)) {  // another script, whose field has the same name
        ERR_PRINT(vformat("%s in res://%s is a %s, not a %s", name, script->info->path, script->info->find(name)->type.name(), type.name()));
        return;
    }
    *value = give(wanted, type);
}

void gojo_host_set_field(uint64_t target, const GojoValue *name_text, const GojoValue *value) {
    StringName name = name_in(name_text);
    Variant wanted = to_variant(*value);  // which uses up a box, so this comes before any return
    GojoInstance *script = with_field(target, name, "set");
    if (script && !script->set(name, wanted) && script->info->find(name)->type.type != Variant::OBJECT) {  // for which set logs it
        ERR_PRINT(vformat("%s in res://%s is a %s, not a %s", name, script->info->path, script->info->find(name)->type.name(), Variant::get_type_name(wanted.get_type())));
    }
}
