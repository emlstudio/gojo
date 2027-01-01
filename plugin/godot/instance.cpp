#include "instance.h"

#include "crash.h"
#include "debugger.h"
#include "host.h"
#include "language.h"

#include <godot_cpp/classes/multiplayer_api.hpp>
#include <godot_cpp/classes/canvas_item.hpp>
#include <godot_cpp/classes/class_db_singleton.hpp>
#include <godot_cpp/classes/engine.hpp>
#include <godot_cpp/classes/node.hpp>
#include <godot_cpp/classes/os.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/error_macros.hpp>
#include <godot_cpp/godot.hpp>
#include <godot_cpp/variant/utility_functions.hpp>

#include <algorithm>

using namespace godot;

namespace gojo {

enum { PROCESS = 1, PHYSICS_PROCESS = 2, UNHANDLED_INPUT = 4, DRAW = 8, INPUT = 16, SHORTCUT_INPUT = 32, UNHANDLED_KEY_INPUT = 64 };

static bool here_is_main() {
    OS *os = OS::get_singleton();
    return os->get_thread_caller_id() == os->get_main_thread_id();
}

static GojoInstance *self(GDExtensionScriptInstanceDataPtr p) {
    GojoInstance *instance = static_cast<GojoInstance *>(p);
    instance->wake();
    return instance;
}
static const StringName &name_at(GDExtensionConstStringNamePtr p) { return *static_cast<const StringName *>(p); }

static GDExtensionBool set_func(GDExtensionScriptInstanceDataPtr p, GDExtensionConstStringNamePtr name, GDExtensionConstVariantPtr value) {
    return self(p)->set(name_at(name), *static_cast<const Variant *>(value));
}

static GDExtensionBool get_func(GDExtensionScriptInstanceDataPtr p, GDExtensionConstStringNamePtr name, GDExtensionVariantPtr ret) {
    GojoInstance *instance = self(p);
    if (instance->get(name_at(name), *static_cast<Variant *>(ret))) {
        return true;
    }
    // As in GDScript, signals and methods are there as properties, unless the node has its own of that name.
    bool is_signal = instance->script->_has_script_signal(name_at(name));
    const ScriptInfo *info = instance->script->info();
    if ((!is_signal && !(info && info->find_method(name_at(name)))) ||
            ClassDBSingleton::get_singleton()->class_get_property_getter(instance->owner->get_class(), name_at(name)) != StringName()) {
        return false;
    }
    *static_cast<Variant *>(ret) = is_signal ? Variant(Signal(instance->owner, name_at(name))) : Variant(Callable(instance->owner, name_at(name)));
    return true;
}

static const GDExtensionPropertyInfo *get_property_list(GDExtensionScriptInstanceDataPtr p, uint32_t *count) {
    std::vector<PropertyInfo> all = self(p)->info ? properties(self(p)->script->fields()) : std::vector<PropertyInfo>();
    *count = uint32_t(all.size());
    if (*count == 0) {
        return nullptr;
    }
    auto *list = new GDExtensionPropertyInfo[*count];
    for (uint32_t i = 0; i < *count; i++) {
        const PropertyInfo &f = all[i];
        list[i] = { GDExtensionVariantType(f.type), (new StringName(f.name))->_native_ptr(), (new StringName(f.class_name))->_native_ptr(), f.hint,
            (new String(f.hint_string))->_native_ptr(), f.usage };
    }
    return list;
}

static void free_property_list(GDExtensionScriptInstanceDataPtr, const GDExtensionPropertyInfo *list, uint32_t count) {
    for (uint32_t i = 0; i < count; i++) {
        delete static_cast<StringName *>(list[i].name);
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
    for (const Field &f : self(p)->script->fields()) {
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

static void notification(GDExtensionScriptInstanceDataPtr p, int32_t what, GDExtensionBool) { self(p)->notify(what); }
static GDExtensionObjectPtr get_script(GDExtensionScriptInstanceDataPtr p) { return self(p)->script->_owner; }
static GDExtensionBool is_placeholder(GDExtensionScriptInstanceDataPtr) { return false; }
static GDExtensionScriptLanguagePtr get_language(GDExtensionScriptInstanceDataPtr) { return GojoLanguage::get()->_owner; }
static void free_func(GDExtensionScriptInstanceDataPtr p) { delete static_cast<GojoInstance *>(p); }

// Without this, Godot takes it that the script still needs its object, and never frees it.
static GDExtensionBool may_go(GDExtensionScriptInstanceDataPtr) { return true; }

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
    i.refcount_decremented_func = may_go;
    i.get_script_func = get_script;
    i.is_placeholder_func = is_placeholder;
    i.get_language_func = get_language;
    i.free_func = free_func;
    return i;
}

bool GojoInstance::fits(const ScriptInfo *info, Object *owner) {
    return ClassDBSingleton::get_singleton()->is_parent_class(owner->get_class(), info->base);
}

// The same, but logs why not.
static bool check_fits(const ScriptInfo *info, Object *owner) {
    if (GojoInstance::fits(info, owner)) {
        return true;
    }
    ERR_PRINT(vformat("%s needs a %s, but was attached to a %s", info->path, info->base, owner->get_class()));
    return false;
}

void *GojoInstance::create(const Ref<GojoScript> &script, Object *owner) {
    auto *instance = new GojoInstance{ owner, script };
    instance->on_main_thread = here_is_main();
    ScriptHost *host = ScriptHost::get();
    if (instance->on_main_thread) {  // otherwise it starts when the node enters the scene
        host->load_current();
        const ScriptInfo *info = script->runnable();
        if (info && !check_fits(info, owner)) {
            delete instance;
            return nullptr;
        }
        // Like Godot's own languages: a script given to a node that is already in the scene gets no ready.
        Node *node = Object::cast_to<Node>(owner);
        instance->readied = info && node && node->is_node_ready();
        instance->start();
        instance->called = instance->callbacks();  // Godot asks has_method about these itself
        if (instance->readied && Engine::get_singleton()->is_editor_hint()) {
            instance->late = true;  // it does start there, a moment later
            host->has_late = true;
        }
    }
    host->add(instance);
    static const GDExtensionScriptInstanceInfo3 functions = instance_info();
    return instance->godots = gdextension_interface::script_instance_create3(&functions, instance);
}

// The methods running now, the newest first. They all run on the main thread.
struct Frame {
    GojoInstance *instance;
    Frame *before;
    const void *data;
    bool ended = false;  // by a mistake
};
static Frame *frames = nullptr;

GojoInstance *GojoInstance::on(const Object *object) {
    if (Engine::get_singleton()->is_editor_hint()) {  // where Godot would also return its placeholders, as if they were these
        GojoInstance *instance = ScriptHost::get()->find(object);
        if (instance) {
            instance->wake();
        }
        return instance;
    }
    void *found = gdextension_interface::object_get_script_instance(object->_owner, GojoLanguage::get()->_owner);
    return found ? self(found) : nullptr;
}

GojoInstance *GojoInstance::running() { return frames ? frames->instance : nullptr; }

GojoInstance *GojoInstance::running_with(const void *data) {
    for (Frame *f = frames; f; f = f->before) {
        if (f->instance && f->data == data) {
            return f->instance;
        }
    }
    return nullptr;
}

bool GojoInstance::any_running() { return frames != nullptr; }

GojoInstance::~GojoInstance() {
    for (Frame *f = frames; f; f = f->before) {
        f->instance = f->instance == this ? nullptr : f->instance;
    }
    ScriptHost *host = ScriptHost::get();
    if (deleted) {
        *deleted = true;  // the running call destroys the script object when it returns
    } else if (data && host) {
        NotSafely outside;
        host->current_library()->destroy(info->index, data);
    }
    if (host) {
        host->remove(this);
    }
}

void GojoInstance::start() {
    info = script->runnable();
    if (!info) {
        ScriptHost::get()->report_absent(script->file());
        return;
    }
    if (!check_fits(info, owner)) {
        info = nullptr;
        return;
    }
    NotSafely outside;
    data = ScriptHost::get()->current_library()->create(info->index, owner->get_instance_id());
    for (const Field &field : info->fields) {
        auto value = kept.find(field.name);
        if (value != kept.end()) {
            Variant keep = value->second;
            kept.erase(value);
            set(field.name, keep);
        }
    }
    if (!Engine::get_singleton()->is_editor_hint()) {  // where the rest may be for fields that aren't built yet
        kept.clear();
    }
}

void GojoInstance::catch_up() {
    if (Engine::get_singleton()->is_editor_hint()) {
        owner->notify_property_list_changed();  // for the Inspector
    }
    if (data) {
        check_connections();
    }
    Node *node = Object::cast_to<Node>(owner);
    if (readied) {
        tell_callbacks();
    } else if (data && node && node->is_node_ready()) {
        tell_callbacks();
        uint64_t id = node->get_instance_id();
        if (const Method *enter = node->is_inside_tree() ? info->find_method("enter_tree") : nullptr) {
            call_method(*enter, {});
        }
        node = Object::cast_to<Node>(ObjectDB::get_instance(id));
        if (node && on(node) == this && data) {  // it may have freed the node, or taken itself off
            ready();
        }
    }
}

void GojoInstance::begin() {
    late = false;
    readied = false;
    Node *node = Object::cast_to<Node>(owner);
    if (node && node->is_node_ready() && !node->is_inside_tree()) {
        node->request_ready();  // its scene is in another tab; Godot calls ready when that is opened
        return;
    }
    called = 0;
    catch_up();
}

void GojoInstance::abandon() {
    for (const Field &field : info->fields) {
        bool whole = field.type.type < Variant::STRING || (field.type.type > Variant::STRING && field.type.type <= Variant::COLOR) || (field.type.type == Variant::OBJECT && !field.type.any);
        Variant value;
        if (whole && get(field.name, value)) {
            kept[field.name] = value;
        }
    }
    data = nullptr;
    stopped = true;
    waiting.clear();
}

void GojoInstance::stop() {
    if (stopped) {
        stopped = false;
        info = nullptr;
    }
    if (!data) {
        return;
    }
    bool editor = Engine::get_singleton()->is_editor_hint();
    for (const Field &field : info->fields) {
        Variant value;
        // While editing, a field that has its default follows the script when that changes.
        if (get(field.name, value) && !(editor && field.known_default() && value == field.default_value)) {
            kept[field.name] = value;
        }
    }
    NotSafely outside;
    ScriptHost::get()->current_library()->destroy(info->index, data);
    data = nullptr;
    info = nullptr;
}

// Godot asks this once, when a node is ready. A node made on another thread has no script object by
// then, but its _ready has to be called to give it one.
bool GojoInstance::has_method(const StringName &method) const { return method == StringName("_ready") || (info && info->find_method(method)); }

uint8_t GojoInstance::callbacks() const {
    static const std::pair<const char *, uint8_t> names[] = { { "shortcut_input", SHORTCUT_INPUT }, { "unhandled_key_input", UNHANDLED_KEY_INPUT },
        { "process", PROCESS }, { "physics_process", PHYSICS_PROCESS }, { "input", INPUT }, { "unhandled_input", UNHANDLED_INPUT }, { "draw", DRAW } };
    uint8_t found = 0;
    for (const auto &[name, bit] : names) {
        const Method *method = info ? info->find_method(name) : nullptr;
        found |= method && method->godot_name != method->name ? bit : 0;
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
    if (node && changed & INPUT) {
        node->set_process_input(now & INPUT);
    }
    if (node && changed & UNHANDLED_INPUT) {
        node->set_process_unhandled_input(now & UNHANDLED_INPUT);
    }
    if (node && changed & SHORTCUT_INPUT) {
        node->set_process_shortcut_input(now & SHORTCUT_INPUT);
    }
    if (node && changed & UNHANDLED_KEY_INPUT) {
        node->set_process_unhandled_key_input(now & UNHANDLED_KEY_INPUT);
    }
    CanvasItem *item = Object::cast_to<CanvasItem>(owner);
    if (item && (now | changed) & DRAW) {
        item->queue_redraw();
    }
}

bool GojoInstance::set(const StringName &name, const Variant &value) {
    if (!data) {
        kept[name] = value;
        if (stopped && info->find(name)) {
            return true;
        }
        return false;  // it may be one of the node's own properties, such as position
    }
    const Field *field = info->find(name);
    if (!field) {
        if (!script->waits_for_build(name)) {
            return false;
        }
        kept[name] = value;
        return true;
    }
    Variant wanted;
    if (!convert(value, field->type, wanted)) {
        if (field->type.type == Variant::OBJECT) {
            Object *object = value.get_validated_object();
            ERR_PRINT(vformat("%s of res://%s takes a %s, not a %s", name, info->path, field->type.class_name, object ? object->get_class() : Variant::get_type_name(value.get_type())));
        }
        return false;
    }
    if (busy()) {  // Mojo relies on a method's fields staying as they are while it runs
        waiting.push_back({ name, { wanted }, true });
        return true;
    }
    store(*field, wanted);
    return true;
}

void GojoInstance::store(const Field &field, const Variant &value) {
    CharString text;
    GojoValue v = to_gojo(value, field.type, text);
    NotSafely outside;
    ScriptHost::get()->current_library()->set(info->index, data, field.index, &v);
    CanvasItem *item = called & DRAW ? Object::cast_to<CanvasItem>(owner) : nullptr;
    if (item && Engine::get_singleton()->is_editor_hint()) {
        item->queue_redraw();  // to show a change in the Inspector at once
    }
}

bool GojoInstance::get(const StringName &name, Variant &value) const {
    if (const Field *known = stopped ? info->find(name) : nullptr) {
        auto found = kept.find(name);
        value = found == kept.end() ? known->own_default() : found->second;
        return true;
    }
    if (!on_main_thread) {
        auto found = kept.find(name);
        value = found == kept.end() ? Variant() : found->second;
        return found != kept.end();
    }
    const Field *field = data ? info->find(name) : nullptr;
    if (data && !field) {
        auto waits = kept.find(name);
        value = waits == kept.end() ? Variant() : waits->second;
        return script->waits_for_build(name);
    }
    GojoValue v{};
    NotSafely outside;
    if (!field || !ScriptHost::get()->current_library()->get(info->index, data, field->index, &v)) {
        return false;
    }
    value = to_variant(v);
    return true;
}

void GojoInstance::notify(int32_t what) {
    static const StringName name("_notification");
    if (const Method *method = data ? info->find_method(name) : nullptr) {
        call_method(*method, { what });
    }
}

// What a method gives when it couldn't run.
static Variant nothing_from(const Method &method) { return method.returns.nothing() ? Variant() : UtilityFunctions::type_convert(Variant(), method.returns.type); }

Variant GojoInstance::call(const StringName &name, const Variant **args, int64_t count, GDExtensionCallError &error) {
    error.error = GDEXTENSION_CALL_OK;
    bool is_ready = name == StringName("_ready");
    if (!on_main_thread && (is_ready || name == StringName("_enter_tree"))) {
        start_here();
    }
    if (is_ready) {
        if (data) {
            ready();
        }
        return Variant();
    }
    const Method *method = info ? info->find_method(name) : nullptr;
    if (method && stopped) {
        return nothing_from(*method);
    }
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

void GojoInstance::wake() {
    if (!on_main_thread && !waking && here_is_main() && !Object::cast_to<Node>(owner)) {
        waking = true;
        start_here();
        waking = false;
    }
}

// For what was made on another thread. A node's script starts when it enters the scene, any other when it is first used.
void GojoInstance::start_here() {
    bool loaded = ScriptHost::get()->load_current();  // which starts only the scripts marked as on this thread
    on_main_thread = true;
    if (loaded) {
        start();
        tell_callbacks();
    }
}

void GojoInstance::ready() {
    readied = true;
    if (const Method *method = info->find_method("ready")) {
        call_method(*method, {});
    }
}

// Logs a mistake in a method that Mojo ended the program for, if Gojo hadn't caught it.
static void report_mistake(const ScriptInfo &script, const Method &method, const std::string &said) {
    GojoInstance *instance = GojoInstance::running();
    frames->ended = true;
    if (instance) {
        instance->abandon();
    }
    Diagnostic found = parse_crash(said);
    RunningMethod where{ "res://" + script.path, method.name, method.line, instance };
    if (!found.path.empty()) {
        where.path = "res://" + String::utf8(found.path.c_str());
        where.line = found.line;
    }
    RunningMethod last = running_methods() ? running_method(0) : RunningMethod();
    if (last.path == where.path) {  // in a build for breakpoints, which has other lines
        where.line = last.line;
        where.name = last.name;
    }
    where.instance = instance;
    String message = found.message.empty() ? String("a mistake ended this method") : String::utf8(found.message.c_str());
    if (ScriptHost::get()->is_new(where.path + ":" + String::num_int64(where.line) + message)) {
        Node *node = instance ? Object::cast_to<Node>(instance->owner) : nullptr;
        String name = node ? String(node->get_name()) : String("a node");
        String text = vformat("%s:%d: %s (in %s). The script on %s stops here", where.path, where.line, message, where.name, name);
        _err_print_error(String(where.name).utf8().get_data(), where.path.utf8().get_data(), where.line, text);
        stop_at_mistake(where, message);
    }
}

static Variant invoke(const Library *library, const ScriptInfo &script, void *object, const Method &method, const std::vector<Variant> &args) {
    std::vector<CharString> texts(args.size());
    std::vector<GojoValue> values(args.size());
    for (size_t i = 0; i < args.size(); i++) {
        values[i] = to_gojo(args[i], method.types[i], texts[i]);
    }
    GojoValue ret{};
    struct Call {
        const Library *library;
        int32_t script;
        void *object;
        int32_t method;
        const GojoValue *args;
        int32_t count;
        GojoValue *ret;
    } call{ library, script.index, object, method.index, values.data(), int32_t(values.size()), &ret };
    int before = running_methods();
    std::string said;
    if (!run_safely([](void *data) {
            Call &c = *static_cast<Call *>(data);
            c.library->call(c.script, c.object, c.method, c.args, c.count, c.ret);
        }, &call, said)) {
        report_mistake(script, method, said);
        methods_ended(before);
        return nothing_from(method);
    }
    return take(ret);
}

// Whether Godot is calling the node's script because of the node's own rpc().
static bool in_local_rpc(Object *owner) {
    Node *node = Object::cast_to<Node>(owner);
    Ref<MultiplayerAPI> multiplayer = node && node->is_inside_tree() ? node->get_multiplayer() : Ref<MultiplayerAPI>();
    return multiplayer.is_valid() && multiplayer->has_multiplayer_peer() && multiplayer->get_remote_sender_id() == multiplayer->get_unique_id();
}

Variant GojoInstance::call_method(const Method &method, const std::vector<Variant> &args) {
    if (busy() && repeats) {
        *repeats = false;
        repeats = nullptr;
        return invoke(ScriptHost::get()->current_library(), *info, data, method, args);
    }
    if (busy()) {
        bool local = method.rpc.call_local && in_local_rpc(owner);
        if (!method.returns.nothing() && !local) {
            ERR_PRINT(vformat("%s was called while res://%s was busy, so it can't give a result", method.name, info->path));
            return nothing_from(method);
        }
        waiting.push_back({ method.name, args, false, local });
        return Variant();
    }
    Variant keep = Object::cast_to<RefCounted>(owner) ? Variant(owner) : Variant();  // or else its last user may let it go meanwhile
    // The script may free or replace itself while it runs, so nothing of this is touched afterwards if it did.
    const Library *library = ScriptHost::get()->current_library();
    const ScriptInfo &script_info = *info;
    void *object = data;
    bool gone = false;
    deleted = &gone;
    Frame frame{ this, frames, object };
    frames = &frame;
    Variant result = invoke(library, script_info, object, method, args);
    // What was called in the meantime always ends, but these calls may cause more, and so on.
    static const size_t MOST = 100000;
    size_t left = waiting.size() + MOST;
    while (!gone && !stopped && !waiting.empty()) {
        WaitingCall next = std::move(waiting.front());
        waiting.pop_front();
        if (!next.sets && left-- == 0) {
            ERR_PRINT(vformat("res://%s keeps setting off its own %s, so Gojo stopped it after %d times", info->path, next.method, int64_t(MOST)));
            waiting.erase(std::remove_if(waiting.begin(), waiting.end(), [](const WaitingCall &call) { return !call.sets; }), waiting.end());
            left = MOST;
            continue;
        }
        if (next.sets) {
            store(*info->find(next.method), next.args[0]);
        } else if (const Method *m = info->find_method(next.method)) {
            // Only Godot can set get_remote_sender_id for the call, so it has to make it again.
            Node *node = next.local_rpc ? Object::cast_to<Node>(owner) : nullptr;
            bool waits = true;
            if (node && node->is_inside_tree() && node->get_multiplayer().is_valid() && node->get_multiplayer()->has_multiplayer_peer()) {
                Array all;
                all.push_back(node->get_multiplayer()->get_unique_id());
                all.push_back(next.method);
                for (const Variant &arg : next.args) {
                    all.push_back(arg);
                }
                repeats = &waits;
                node->callv("rpc_id", all);
                if (gone || stopped) {
                    break;
                }
                repeats = nullptr;
            }
            if (!waits) {
                continue;
            }
            invoke(library, script_info, object, *m, next.args);
        }
    }
    frames = frame.before;
    if (!gone) {
        deleted = nullptr;
        repeats = nullptr;
    } else if (!frame.ended) {  // or else see abandon()
        NotSafely outside;
        library->destroy(script_info.index, object);
    }
    return result;
}

}  // namespace gojo
