#include "script.h"

#include "host.h"
#include "instance.h"
#include "language.h"

#include <godot_cpp/classes/engine.hpp>
#include <godot_cpp/classes/os.hpp>
#include <godot_cpp/godot.hpp>

#include <algorithm>
#include <map>
#include <mutex>
#include <set>
#include <vector>

using namespace godot;

namespace gojo {

const ScriptInfo *GojoScript::info() const {
    const Description *description = ScriptHost::get()->description();
    return description ? description->find(file()) : nullptr;
}

const ScriptInfo *GojoScript::runnable() const { return ScriptHost::get()->runnable(file()); }

// The editor runs only tool scripts, and uses placeholders for the others.
bool GojoScript::_can_instantiate() const { return !Engine::get_singleton()->is_editor_hint() || runnable(); }

StringName GojoScript::_get_instance_base_type() const {
    OS *os = OS::get_singleton();
    if (!info() && !Engine::get_singleton()->is_editor_hint() && os->get_thread_caller_id() == os->get_main_thread_id()) {
        ScriptHost::get()->load_current();  // Godot asks this about autoloads before anything has a script
    }
    const ScriptInfo *i = info();
    return i ? i->base : StringName();
}

void *GojoScript::_instance_create(Object *object) const {
    void *instance = GojoInstance::create(const_cast<GojoScript *>(this), object);
    // On a node of the wrong type, a placeholder keeps the values until that is put right.
    return instance || !Engine::get_singleton()->is_editor_hint() ? instance : _placeholder_instance_create(object);
}

// Scripts that have placeholders, which keep them alive. Godot may load scripts and scenes on
// several threads, so this and every script's own set are only touched with the lock held.
static std::mutex shown_lock;
static std::set<GojoScript *> shown;

void GojoScript::refresh_all() {
    std::vector<Ref<GojoScript>> scripts;
    {
        std::lock_guard<std::mutex> guard(shown_lock);
        for (GojoScript *script : shown) {
            scripts.push_back(Ref<GojoScript>(script));
        }
    }
    for (const Ref<GojoScript> &script : scripts) {
        script->_update_exports();
    }
}

void GojoScript::_update_exports() {
    std::unordered_map<void *, uint64_t> now;
    {
        std::lock_guard<std::mutex> guard(shown_lock);
        now = placeholders;
    }
    for (auto &[placeholder, owner] : now) {
        update(placeholder);
    }
}

void GojoScript::reattach() {
    struct Node {
        Ref<GojoScript> script;
        uint64_t id;
        std::map<StringName, Variant> values;
    };
    std::vector<Node> nodes;
    {
        std::lock_guard<std::mutex> guard(shown_lock);
        for (GojoScript *script : shown) {
            for (auto &[placeholder, owner] : script->placeholders) {
                nodes.push_back({ Ref<GojoScript>(script), owner, {} });
            }
        }
    }
    nodes.erase(std::remove_if(nodes.begin(), nodes.end(), [](Node &node) {
        Object *owner = ObjectDB::get_instance(node.id);
        const ScriptInfo *info = node.script->runnable();
        if (!owner || !info || !GojoInstance::fits(info, owner)) {
            return true;
        }
        for (const Field &field : info->fields) {
            Variant value = owner->get(field.name);
            if (value != field.default_value) {  // or else what __init__ makes would be replaced by what the description knows of it
                node.values[field.name] = value;
            }
        }
        return false;
    }), nodes.end());
    for (GojoInstance *instance : ScriptHost::get()->all_instances()) {
        if (!instance->info && instance->on_main_thread) {
            nodes.push_back({ instance->script, instance->owner->get_instance_id(), instance->kept });
        }
    }
    for (Node &node : nodes) {
        Object *owner = ObjectDB::get_instance(node.id);
        if (!owner || owner->get_script() != Variant(node.script)) {
            continue;  // a script that has just started may have changed it
        }
        owner->set_script(Variant());
        owner->set_script(node.script);
        for (auto &[name, value] : node.values) {
            owner->set(name, value);
        }
    }
    ScriptHost::get()->begin_late();  // now that they are all there to be called
}

void GojoScript::_placeholder_erased(void *placeholder) {
    std::lock_guard<std::mutex> guard(shown_lock);
    placeholders.erase(placeholder);
    if (placeholders.empty()) {
        shown.erase(this);
    }
}

void GojoScript::update(void *placeholder) const {
    const ScriptInfo *i = info();
    if (!i) {
        return;
    }
    Array properties = _get_script_property_list();
    Dictionary values;
    for (const Field &f : i->fields) {
        values[f.name] = f.own_default();
    }
    gdextension_interface::placeholder_script_instance_update(placeholder, properties._native_ptr(), values._native_ptr());
}

void *GojoScript::_placeholder_instance_create(Object *object) const {
    void *placeholder = gdextension_interface::placeholder_script_instance_create(GojoLanguage::get()->_owner, _owner, object->_owner);
    {
        std::lock_guard<std::mutex> guard(shown_lock);
        placeholders.emplace(placeholder, object->get_instance_id());
        shown.insert(const_cast<GojoScript *>(this));
    }
    update(placeholder);
    return placeholder;
}

bool GojoScript::_instance_has(Object *object) const { return object->get_script() == Variant(this); }

bool GojoScript::_has_method(const StringName &method) const {
    const ScriptInfo *i = info();
    return method == StringName("_ready") || (i && i->find_method(method));
}

// Mojo's signals have no names for what they send, and Godot wants some.
static Dictionary godot_info(const StringName &name, const std::vector<GojoType> &types, const GojoType &returns = {}) {
    auto property = [](const GojoType &type, const String &called) {
        return PropertyInfo(type.type, called, PROPERTY_HINT_NONE, "", type.any ? PROPERTY_USAGE_DEFAULT | PROPERTY_USAGE_NIL_IS_VARIANT : PROPERTY_USAGE_DEFAULT, type.class_name);
    };
    MethodInfo info;
    info.name = name;
    info.return_val = property(returns, "");
    for (size_t i = 0; i < types.size(); i++) {
        info.arguments.push_back(property(types[i], types.size() == 1 ? String("value") : "value" + String::num_int64(int64_t(i) + 1)));
    }
    return info;
}

Dictionary GojoScript::_get_method_info(const StringName &method) const {
    const ScriptInfo *i = info();
    const Method *m = i ? i->find_method(method) : nullptr;
    return m ? godot_info(m->name, m->types, m->returns) : Dictionary();
}

TypedArray<Dictionary> GojoScript::_get_script_method_list() const {
    TypedArray<Dictionary> list;
    if (const ScriptInfo *i = info()) {
        for (const Method &m : i->methods) {
            list.push_back(godot_info(m.name, m.types, m.returns));
        }
    }
    return list;
}

TypedArray<Dictionary> GojoScript::_get_script_signal_list() const {
    TypedArray<Dictionary> list;
    if (const ScriptInfo *i = info()) {
        for (const SignalInfo &s : i->signals) {
            list.push_back(godot_info(s.name, s.types));
        }
    }
    return list;
}

bool GojoScript::_has_script_signal(const StringName &signal) const {
    const ScriptInfo *i = info();
    return i && std::any_of(i->signals.begin(), i->signals.end(), [&](const SignalInfo &s) { return s.name == signal; });
}

int32_t GojoScript::_get_member_line(const StringName &member) const { return GojoLanguage::find_function(member, source); }

ScriptLanguage *GojoScript::_get_language() const { return GojoLanguage::get(); }

bool GojoScript::_has_property_default_value(const StringName &property) const {
    const ScriptInfo *i = info();
    return i && i->find(property);
}

Variant GojoScript::_get_property_default_value(const StringName &property) const {
    const ScriptInfo *i = info();
    const Field *field = i ? i->find(property) : nullptr;
    return field ? field->own_default() : Variant();
}

TypedArray<Dictionary> GojoScript::_get_script_property_list() const {
    TypedArray<Dictionary> list;
    if (const ScriptInfo *i = info()) {
        for (const Field &f : i->fields) {
            Dictionary d;
            d["name"] = f.name;
            d["type"] = f.type.type;
            d["class_name"] = f.type.class_name;
            d["hint"] = f.type.hint();
            d["hint_string"] = f.type.hint_string();
            d["usage"] = f.usage();
            list.push_back(d);
        }
    }
    return list;
}

}  // namespace gojo
