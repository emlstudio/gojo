#include "script.h"

#include "host.h"
#include "instance.h"
#include "language.h"

#include <godot_cpp/classes/engine.hpp>
#include <godot_cpp/godot.hpp>

#include <mutex>
#include <vector>

using namespace godot;

namespace gojo {

const ScriptInfo *GojoScript::info() const {
    const Description *description = ScriptHost::get()->description();
    return description ? description->find(file()) : nullptr;
}

// Scripts run only in the game. The editor uses placeholders.
bool GojoScript::_can_instantiate() const { return !Engine::get_singleton()->is_editor_hint(); }

StringName GojoScript::_get_instance_base_type() const {
    const ScriptInfo *i = info();
    return i ? i->base : StringName();
}

void *GojoScript::_instance_create(Object *object) const { return GojoInstance::create(const_cast<GojoScript *>(this), object); }

// Scripts that have placeholders, which keep them alive. Godot may load scripts and scenes on
// several threads, so this and every script's own set are only touched with the lock held.
static std::mutex shown_lock;
static std::unordered_set<GojoScript *> shown;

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
    std::unordered_set<void *> now;
    {
        std::lock_guard<std::mutex> guard(shown_lock);
        now = placeholders;
    }
    for (void *placeholder : now) {
        update(placeholder);
    }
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
        values[f.name] = f.default_value;
    }
    gdextension_interface::placeholder_script_instance_update(placeholder, properties._native_ptr(), values._native_ptr());
}

void *GojoScript::_placeholder_instance_create(Object *object) const {
    void *placeholder = gdextension_interface::placeholder_script_instance_create(GojoLanguage::get()->_owner, _owner, object->_owner);
    {
        std::lock_guard<std::mutex> guard(shown_lock);
        placeholders.insert(placeholder);
        shown.insert(const_cast<GojoScript *>(this));
    }
    update(placeholder);
    return placeholder;
}

bool GojoScript::_instance_has(Object *object) const { return object->get_script() == Variant(this); }

bool GojoScript::_has_method(const StringName &method) const { return GojoInstance::has_method(method); }

ScriptLanguage *GojoScript::_get_language() const { return GojoLanguage::get(); }

bool GojoScript::_has_property_default_value(const StringName &property) const {
    const ScriptInfo *i = info();
    return i && i->find(property);
}

Variant GojoScript::_get_property_default_value(const StringName &property) const {
    const ScriptInfo *i = info();
    const Field *field = i ? i->find(property) : nullptr;
    return field ? field->default_value : Variant();
}

TypedArray<Dictionary> GojoScript::_get_script_property_list() const {
    TypedArray<Dictionary> list;
    if (const ScriptInfo *i = info()) {
        for (const Field &f : i->fields) {
            Dictionary d;
            d["name"] = f.name;
            d["type"] = f.type;
            d["usage"] = f.usage();
            list.push_back(d);
        }
    }
    return list;
}

}  // namespace gojo
