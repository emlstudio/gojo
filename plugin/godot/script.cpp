#include "script.h"

#include "host.h"
#include "instance.h"
#include "language.h"
#include "stage.h"

#include <godot_cpp/classes/class_db_singleton.hpp>
#include <godot_cpp/classes/engine.hpp>
#include <godot_cpp/classes/file_access.hpp>
#include <godot_cpp/classes/os.hpp>
#include <godot_cpp/classes/project_settings.hpp>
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

// The type of a field that isn't built, or nothing if it isn't one of Godot's.
static GojoType written_type(const String &name) {
    if (name.begins_with("List[")) {
        GojoType element = written_type(name.substr(5, name.length() - 6));
        return element.nothing() ? GojoType() : gojo_type("List[" + (element.type == Variant::OBJECT ? String(element.class_name) : name.substr(5, name.length() - 6)) + "]");
    }
    GojoType type = gojo_type(name);
    if (type.type != Variant::OBJECT || ClassDBSingleton::get_singleton()->class_exists(type.class_name)) {
        return type;
    }
    return name.ends_with("Node") ? gojo_type("Node") : GojoType();  // another script's, from game.nodes
}

std::vector<Field> GojoScript::fields() const {
    const ScriptInfo *i = info();
    std::vector<Field> all = i ? i->fields : std::vector<Field>();
    if (!Engine::get_singleton()->is_editor_hint()) {
        return all;
    }
    std::lock_guard<std::mutex> guard(written_lock);
    String path = "res://" + file();
    std::error_code gone;
    auto changed = std::filesystem::last_write_time(ProjectSettings::get_singleton()->globalize_path(path).utf8().get_data(), gone);
    if (!gone && changed != written_at) {
        written_at = changed;
        written.clear();
        for (const ScriptField &field : script_fields(FileAccess::get_file_as_string(path).utf8().get_data())) {
            GojoType type = written_type(String::utf8(field.type.c_str()));
            if (!type.nothing()) {
                String name = String::utf8(field.name.c_str());
                written.push_back({ -1, StringName(name), type, Variant(), name.begins_with("_"), false });
            }
        }
    }
    for (const Field &field : written) {
        if (std::none_of(all.begin(), all.end(), [&](const Field &built) { return built.name == field.name; })) {
            all.push_back(field);
        }
    }
    return all;
}

bool GojoScript::waits_for_build(const StringName &field) const {
    if (!Engine::get_singleton()->is_editor_hint()) {
        return false;
    }
    std::vector<Field> all = fields();
    return std::any_of(all.begin(), all.end(), [&](const Field &f) { return !f.built && f.name == field; });
}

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
        for (const Field &field : node.script->fields()) {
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
    std::vector<Field> all = fields();
    if (all.empty() && !info()) {
        return;
    }
    Array properties = _get_script_property_list();
    Dictionary values;
    for (const Field &f : all) {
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
    std::vector<Field> all = fields();
    return std::any_of(all.begin(), all.end(), [&](const Field &f) { return f.name == property; });
}

Variant GojoScript::_get_property_default_value(const StringName &property) const {
    for (const Field &field : fields()) {
        if (field.name == property) {
            return field.own_default();
        }
    }
    return Variant();
}

TypedArray<Dictionary> GojoScript::_get_script_property_list() const {
    TypedArray<Dictionary> list;
    for (const Field &f : fields()) {
        Dictionary d;
        d["name"] = f.name;
        d["type"] = f.type.type;
        d["class_name"] = f.type.class_name;
        d["hint"] = f.type.hint();
        d["hint_string"] = f.type.hint_string();
        d["usage"] = f.usage();
        list.push_back(d);
    }
    return list;
}

}  // namespace gojo
