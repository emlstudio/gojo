#include "instance.h"

#include "host.h"
#include "language.h"

#include <godot_cpp/classes/class_db_singleton.hpp>
#include <godot_cpp/classes/node.hpp>
#include <godot_cpp/classes/os.hpp>
#include <godot_cpp/core/error_macros.hpp>
#include <godot_cpp/godot.hpp>

using namespace godot;

namespace gojo {

static GojoInstance *self(GDExtensionScriptInstanceDataPtr p) { return static_cast<GojoInstance *>(p); }
static const StringName &name_at(GDExtensionConstStringNamePtr p) { return *static_cast<const StringName *>(p); }

static GDExtensionBool set_func(GDExtensionScriptInstanceDataPtr p, GDExtensionConstStringNamePtr name, GDExtensionConstVariantPtr value) {
    return self(p)->set(name_at(name), *static_cast<const Variant *>(value));
}

static GDExtensionBool get_func(GDExtensionScriptInstanceDataPtr p, GDExtensionConstStringNamePtr name, GDExtensionVariantPtr ret) {
    return self(p)->get(name_at(name), *static_cast<Variant *>(ret));
}

static const GDExtensionPropertyInfo *get_property_list(GDExtensionScriptInstanceDataPtr p, uint32_t *count) {
    const ScriptInfo *info = self(p)->info;
    *count = info ? uint32_t(info->fields.size()) : 0;
    if (*count == 0) {
        return nullptr;
    }
    auto *list = new GDExtensionPropertyInfo[*count];
    for (uint32_t i = 0; i < *count; i++) {
        const Field &f = info->fields[i];
        list[i] = { GDExtensionVariantType(f.type), f.name._native_ptr(), (new StringName())->_native_ptr(), 0, (new String())->_native_ptr(), f.usage() };
    }
    return list;
}

static void free_property_list(GDExtensionScriptInstanceDataPtr, const GDExtensionPropertyInfo *list, uint32_t count) {
    for (uint32_t i = 0; i < count; i++) {
        delete static_cast<StringName *>(list[i].class_name);
        delete static_cast<String *>(list[i].hint_string);
    }
    delete[] list;
}

static GDExtensionObjectPtr get_owner(GDExtensionScriptInstanceDataPtr p) { return self(p)->owner->_owner; }

static void get_property_state(GDExtensionScriptInstanceDataPtr p, GDExtensionScriptInstancePropertyStateAdd add, void *userdata) {
    if (!self(p)->info) {
        return;
    }
    for (const Field &f : self(p)->info->fields) {
        Variant value;
        if (!f.hidden && self(p)->get(f.name, value)) {
            add(f.name._native_ptr(), value._native_ptr(), userdata);
        }
    }
}

static const GDExtensionMethodInfo *get_method_list(GDExtensionScriptInstanceDataPtr, uint32_t *count) {
    *count = 0;
    return nullptr;
}

static void free_method_list(GDExtensionScriptInstanceDataPtr, const GDExtensionMethodInfo *, uint32_t) {}

static GDExtensionVariantType get_property_type(GDExtensionScriptInstanceDataPtr p, GDExtensionConstStringNamePtr name, GDExtensionBool *valid) {
    const Field *f = self(p)->info ? self(p)->info->find(name_at(name)) : nullptr;
    *valid = f != nullptr;
    return f ? GDExtensionVariantType(f->type) : GDEXTENSION_VARIANT_TYPE_NIL;
}

static GDExtensionBool has_method_func(GDExtensionScriptInstanceDataPtr, GDExtensionConstStringNamePtr name) {
    return GojoInstance::has_method(name_at(name));
}

static GDExtensionInt get_method_argument_count(GDExtensionScriptInstanceDataPtr, GDExtensionConstStringNamePtr name, GDExtensionBool *valid) {
    *valid = GojoInstance::has_method(name_at(name));
    return name_at(name) == StringName("_process") ? 1 : 0;
}

static void call_func(GDExtensionScriptInstanceDataPtr p, GDExtensionConstStringNamePtr method, const GDExtensionConstVariantPtr *args, GDExtensionInt count, GDExtensionVariantPtr, GDExtensionCallError *error) {
    self(p)->call(name_at(method), (const Variant **)(args), count, *error);
}

static void notification(GDExtensionScriptInstanceDataPtr, int32_t, GDExtensionBool) {}
static GDExtensionObjectPtr get_script(GDExtensionScriptInstanceDataPtr p) { return self(p)->script->_owner; }
static GDExtensionBool is_placeholder(GDExtensionScriptInstanceDataPtr) { return false; }
static GDExtensionScriptLanguagePtr get_language(GDExtensionScriptInstanceDataPtr) { return GojoLanguage::get()->_owner; }
static void free_func(GDExtensionScriptInstanceDataPtr p) { delete self(p); }

static GDExtensionScriptInstanceInfo3 instance_info() {
    GDExtensionScriptInstanceInfo3 i{};
    i.set_func = set_func;
    i.get_func = get_func;
    i.get_property_list_func = get_property_list;
    i.free_property_list_func = free_property_list;
    i.get_owner_func = get_owner;
    i.get_property_state_func = get_property_state;
    i.get_method_list_func = get_method_list;
    i.free_method_list_func = free_method_list;
    i.get_property_type_func = get_property_type;
    i.has_method_func = has_method_func;
    i.get_method_argument_count_func = get_method_argument_count;
    i.call_func = call_func;
    i.notification_func = notification;
    i.get_script_func = get_script;
    i.is_placeholder_func = is_placeholder;
    i.get_language_func = get_language;
    i.free_func = free_func;
    return i;
}

// Whether the script may be attached to this node. Logs why not.
static bool fits(const ScriptInfo *info, Object *owner) {
    if (ClassDBSingleton::get_singleton()->is_parent_class(owner->get_class(), info->base)) {
        return true;
    }
    ERR_PRINT(vformat("%s needs a %s, but was attached to a %s", info->path, info->base, owner->get_class()));
    return false;
}

void *GojoInstance::create(const Ref<GojoScript> &script, Object *owner) {
    auto *instance = new GojoInstance{ owner, script };
    OS *os = OS::get_singleton();
    instance->on_main_thread = os->get_thread_caller_id() == os->get_main_thread_id();
    ScriptHost *host = ScriptHost::get();
    if (instance->on_main_thread) {  // otherwise it starts when the node enters the scene
        host->load_current();
        const ScriptInfo *info = script->info();
        if (info && !fits(info, owner)) {
            delete instance;
            return nullptr;
        }
        // Like Godot's own languages: a script given to a node that is already in the scene gets no ready.
        Node *node = Object::cast_to<Node>(owner);
        instance->readied = info && node && node->is_node_ready();
        instance->start();
    }
    host->add(instance);
    static const GDExtensionScriptInstanceInfo3 functions = instance_info();
    return gdextension_interface::script_instance_create3(&functions, instance);
}

GojoInstance::~GojoInstance() {
    ScriptHost *host = ScriptHost::get();
    if (deleted) {
        *deleted = true;  // the running call destroys the script object when it returns
    } else if (data && host) {
        host->current_library()->destroy(info->index, data);
    }
    if (host) {
        host->remove(this);
    }
}

void GojoInstance::start() {
    info = script->info();
    if (!info) {
        ScriptHost::get()->report_absent(script->file());
        return;
    }
    if (!fits(info, owner)) {
        info = nullptr;
        return;
    }
    data = ScriptHost::get()->current_library()->create(info->index, owner->get_instance_id());
    for (const Field &field : info->fields) {
        auto value = kept.find(field.name);
        if (value != kept.end()) {
            set(field.name, value->second);
        }
    }
    kept.clear();
}

void GojoInstance::catch_up() {
    Node *node = Object::cast_to<Node>(owner);
    if (data && !readied && node && node->is_node_ready()) {
        run(true, 0);
    }
}

void GojoInstance::stop() {
    if (!data) {
        return;
    }
    for (const Field &field : info->fields) {
        get(field.name, kept[field.name]);
    }
    ScriptHost::get()->current_library()->destroy(info->index, data);
    data = nullptr;
    info = nullptr;
}

bool GojoInstance::has_method(const StringName &method) { return method == StringName("_ready") || method == StringName("_process"); }

bool GojoInstance::set(const StringName &name, const Variant &value) {
    if (!data) {
        kept[name] = value;
        return false;  // it may be one of the node's own properties, such as position
    }
    const Field *field = info->find(name);
    if (!field) {
        return false;
    }
    Variant wanted = converted(value, field->type);
    if (wanted.get_type() != field->type) {
        return false;
    }
    GojoValue v{};
    v.type = field->type;
    CharString text;
    switch (field->type) {
        case Variant::BOOL: v.i = bool(wanted); break;
        case Variant::INT: v.i = wanted; break;
        case Variant::FLOAT: v.f = wanted; break;
        case Variant::STRING:
            text = String(wanted).utf8();
            v.s = text.get_data();
            v.length = int32_t(text.length());
            break;
        case Variant::VECTOR2: {
            Vector2 xy = wanted;
            v.v2[0] = xy.x;
            v.v2[1] = xy.y;
            break;
        }
        default: return false;
    }
    return ScriptHost::get()->current_library()->set(info->index, data, field->index, &v);
}

bool GojoInstance::get(const StringName &name, Variant &value) const {
    const Field *field = data ? info->find(name) : nullptr;
    GojoValue v{};
    if (!field || !ScriptHost::get()->current_library()->get(info->index, data, field->index, &v)) {
        return false;
    }
    value = to_variant(v);
    return true;
}

void GojoInstance::call(const StringName &method, const Variant **args, int64_t count, GDExtensionCallError &error) {
    error.error = GDEXTENSION_CALL_OK;
    if (!has_method(method)) {
        error.error = GDEXTENSION_CALL_ERROR_INVALID_METHOD;
        return;
    }
    bool ready = method == StringName("_ready");
    if (!ready && count != 1) {
        error.error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS;
        error.expected = 1;
        return;
    }
    if (ready && !on_main_thread) {
        bool loaded = ScriptHost::get()->load_current();  // which starts only the scripts marked as on this thread
        on_main_thread = true;
        if (loaded) {
            start();
        }
    }
    if (data) {
        run(ready, ready ? 0.0 : double(*args[0]));
    }
}

// The script may free or replace itself while it runs, so nothing here is touched afterwards if it did.
void GojoInstance::run(bool ready, double delta) {
    const Library *library = ScriptHost::get()->current_library();
    int32_t index = info->index;
    void *object = data;
    bool gone = false;
    bool *outer = deleted;
    if (!outer) {
        deleted = &gone;
    }
    if (ready) {
        readied = true;
        library->ready(index, object);
    } else {
        library->process(index, object, delta);
    }
    if (gone) {
        library->destroy(index, object);
    } else if (!outer) {
        deleted = nullptr;
    }
}

}  // namespace gojo
