#include "instance.h"

#include "host.h"
#include "language.h"

#include <godot_cpp/classes/canvas_item.hpp>
#include <godot_cpp/classes/class_db_singleton.hpp>
#include <godot_cpp/classes/node.hpp>
#include <godot_cpp/classes/os.hpp>
#include <godot_cpp/core/error_macros.hpp>
#include <godot_cpp/godot.hpp>
#include <godot_cpp/variant/utility_functions.hpp>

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
        list[i] = { GDExtensionVariantType(f.type.type), f.name._native_ptr(), (new StringName(f.type.class_name))->_native_ptr(), uint32_t(f.hint()),
            (new String(f.hint_string()))->_native_ptr(), f.usage() };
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
    return f ? GDExtensionVariantType(f->type.type) : GDEXTENSION_VARIANT_TYPE_NIL;
}

static GDExtensionBool has_method_func(GDExtensionScriptInstanceDataPtr p, GDExtensionConstStringNamePtr name) {
    return self(p)->has_method(name_at(name));
}

static GDExtensionInt get_method_argument_count(GDExtensionScriptInstanceDataPtr p, GDExtensionConstStringNamePtr name, GDExtensionBool *valid) {
    const Method *method = self(p)->info ? self(p)->info->find_method(name_at(name)) : nullptr;
    *valid = method != nullptr;
    return method ? GDExtensionInt(method->types.size()) : 0;
}

static void call_func(GDExtensionScriptInstanceDataPtr p, GDExtensionConstStringNamePtr method, const GDExtensionConstVariantPtr *args, GDExtensionInt count, GDExtensionVariantPtr ret, GDExtensionCallError *error) {
    *static_cast<Variant *>(ret) = self(p)->call(name_at(method), (const Variant **)(args), count, *error);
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
        instance->called = instance->callbacks();  // Godot asks has_method about these itself
    }
    host->add(instance);
    static const GDExtensionScriptInstanceInfo3 functions = instance_info();
    return gdextension_interface::script_instance_create3(&functions, instance);
}

// The methods running now, the newest first. They all run on the main thread.
struct Frame {
    GojoInstance *instance;
    Frame *before;
};
static Frame *frames = nullptr;

GojoInstance *GojoInstance::on(const Object *object) {
    return static_cast<GojoInstance *>(gdextension_interface::object_get_script_instance(object->_owner, GojoLanguage::get()->_owner));
}

GojoInstance *GojoInstance::running() { return frames ? frames->instance : nullptr; }

GojoInstance::~GojoInstance() {
    for (Frame *f = frames; f; f = f->before) {
        f->instance = f->instance == this ? nullptr : f->instance;
    }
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
    if (data) {
        check_connections();
    }
    Node *node = Object::cast_to<Node>(owner);
    if (readied) {
        tell_callbacks();
    } else if (data && node && node->is_node_ready()) {
        tell_callbacks();
        ready();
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

// Godot asks this once, when a node is ready. A node made on another thread has no script object by
// then, but its _ready has to be called to give it one.
bool GojoInstance::has_method(const StringName &method) const { return method == StringName("_ready") || (info && info->find_method(method)); }

enum { PROCESS = 1, PHYSICS_PROCESS = 2, UNHANDLED_INPUT = 4, DRAW = 8 };

uint8_t GojoInstance::callbacks() const {
    static const std::pair<const char *, uint8_t> names[] = { { "process", PROCESS }, { "physics_process", PHYSICS_PROCESS }, { "unhandled_input", UNHANDLED_INPUT }, { "draw", DRAW } };
    uint8_t found = 0;
    for (const auto &[name, bit] : names) {
        found |= info && info->find_method(name) ? bit : 0;
    }
    return found;
}

// Has Godot start or stop calling what the script gained or lost. The rest stays as it is, because
// the script may have turned it on or off itself.
void GojoInstance::tell_callbacks() {
    uint8_t now = callbacks(), changed = now ^ called;
    called = now;
    Node *node = Object::cast_to<Node>(owner);
    if (node && changed & PROCESS) {
        node->set_process(now & PROCESS);
    }
    if (node && changed & PHYSICS_PROCESS) {
        node->set_physics_process(now & PHYSICS_PROCESS);
    }
    if (node && changed & UNHANDLED_INPUT) {
        node->set_process_unhandled_input(now & UNHANDLED_INPUT);
    }
    CanvasItem *item = Object::cast_to<CanvasItem>(owner);
    if (item && (now | changed) & DRAW) {
        item->queue_redraw();
    }
}

bool GojoInstance::set(const StringName &name, const Variant &value) {
    if (!data) {
        kept[name] = value;
        return false;  // it may be one of the node's own properties, such as position
    }
    const Field *field = info->find(name);
    if (!field) {
        return false;
    }
    Variant wanted;
    if (!convert(value, field->type, wanted)) {
        if (field->type.type == Variant::OBJECT) {
            Object *object = value.get_validated_object();
            ERR_PRINT(vformat("%s of res://%s takes a %s, not a %s", name, info->path, field->type.class_name, object ? object->get_class() : Variant::get_type_name(value.get_type())));
        }
        return false;
    }
    CharString text;
    GojoValue v = to_gojo(wanted, text);
    v.type = field->type.type;  // also when it is null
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

Variant GojoInstance::call(const StringName &name, const Variant **args, int64_t count, GDExtensionCallError &error) {
    error.error = GDEXTENSION_CALL_OK;
    if (name == StringName("_ready")) {
        if (!on_main_thread) {
            bool loaded = ScriptHost::get()->load_current();  // which starts only the scripts marked as on this thread
            on_main_thread = true;
            if (loaded) {
                start();
                tell_callbacks();
            }
        }
        if (data) {
            ready();
        }
        return Variant();
    }
    const Method *method = info ? info->find_method(name) : nullptr;
    if (!method || !data) {
        error.error = GDEXTENSION_CALL_ERROR_INVALID_METHOD;
        return Variant();
    }
    int64_t wanted = int64_t(method->types.size());
    if (count != wanted) {
        error.error = count < wanted ? GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS : GDEXTENSION_CALL_ERROR_TOO_MANY_ARGUMENTS;
        error.expected = int32_t(wanted);
        return Variant();
    }
    std::vector<Variant> values(static_cast<size_t>(count));
    for (int64_t i = 0; i < count; i++) {
        if (!convert(*args[i], method->types[size_t(i)], values[size_t(i)])) {
            error.error = GDEXTENSION_CALL_ERROR_INVALID_ARGUMENT;
            error.argument = int32_t(i);
            error.expected = method->types[size_t(i)].type;
            return Variant();
        }
    }
    return call_method(*method, values);
}

void GojoInstance::ready() {
    readied = true;
    if (const Method *method = info->find_method("ready")) {
        call_method(*method, {});
    }
}

static Variant invoke(const Library *library, int32_t script, void *object, const Method &method, const std::vector<Variant> &args) {
    std::vector<CharString> texts(args.size());
    std::vector<GojoValue> values(args.size());
    for (size_t i = 0; i < args.size(); i++) {
        values[i] = to_gojo(args[i], texts[i]);
        if (method.types[i].type == Variant::OBJECT) {
            values[i].type = GOJO_OBJECT;  // also when it is null
        }
    }
    GojoValue ret{};
    library->call(script, object, method.index, values.data(), int32_t(values.size()), &ret);
    return take(ret);
}

Variant GojoInstance::call_method(const Method &method, const std::vector<Variant> &args) {
    if (busy()) {
        if (method.returns.type != Variant::NIL) {
            ERR_PRINT(vformat("%s was called while res://%s was busy, so it can't give a result", method.name, info->path));
            return UtilityFunctions::type_convert(Variant(), method.returns.type);
        }
        waiting.push_back({ method.name, args });
        return Variant();
    }
    // The script may free or replace itself while it runs, so nothing of this is touched afterwards if it did.
    const Library *library = ScriptHost::get()->current_library();
    int32_t index = info->index;
    void *object = data;
    bool gone = false;
    deleted = &gone;
    Frame frame{ this, frames };
    frames = &frame;
    Variant result = invoke(library, index, object, method, args);
    while (!gone && !waiting.empty()) {
        WaitingCall next = std::move(waiting.front());
        waiting.pop_front();
        if (const Method *m = info->find_method(next.method)) {
            invoke(library, index, object, *m, next.args);
        }
    }
    frames = frame.before;
    if (gone) {
        library->destroy(index, object);
    } else {
        deleted = nullptr;
    }
    return result;
}

}  // namespace gojo
