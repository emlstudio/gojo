#include "script.h"

#include "host.h"
#include "instance.h"
#include "language.h"

#include <godot_cpp/classes/engine.hpp>

using namespace godot;

namespace gojo {

const ScriptInfo *GojoScript::info() const {
    const Description *description = ScriptHost::get()->description();
    return description ? description->find(file) : nullptr;
}

// Scripts run only in the game. The editor uses placeholders.
bool GojoScript::_can_instantiate() const { return !Engine::get_singleton()->is_editor_hint(); }

StringName GojoScript::_get_instance_base_type() const {
    const ScriptInfo *i = info();
    return i ? i->base : StringName();
}

void *GojoScript::_instance_create(Object *object) const { return GojoInstance::create(const_cast<GojoScript *>(this), object); }

void *GojoScript::_placeholder_instance_create(Object *object) const { return nullptr; }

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
