// Calls from script libraries into Godot. Everything a script could get wrong about an
// object's lifetime is checked here: scripts only ever hold instance IDs.
#include "gojo_abi.h"
#include "values.h"

#include <godot_cpp/classes/class_db_singleton.hpp>
#include <godot_cpp/classes/engine.hpp>
#include <godot_cpp/classes/node.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/error_macros.hpp>
#include <godot_cpp/core/object.hpp>
#include <godot_cpp/godot.hpp>
#include <godot_cpp/variant/utility_functions.hpp>

#include <cstdlib>
#include <cstring>
#include <initializer_list>
#include <iterator>
#include <vector>

using namespace godot;

enum { GOJO_STATIC = 1, GOJO_SINGLETON = 2 };

// Kinds of argument and result: p is passed as it is, s String, n StringName, h NodePath,
// o object, r a new reference to a RefCounted object, v nothing. b is any other type, and a method
// with one is called through gojo_host_call_boxed.
struct GojoMethod {
    const char *class_name, *name;
    int64_t hash;
    const char *arguments;
    char result;
    int flags;
};

static constexpr GojoMethod METHODS[] = {
#include "methods.inc"
};

// Godot's global functions. Types are numbers of Variant types, -1 for a Variant and 0 for no result.
struct GojoFunction {
    const char *name;
    int64_t hash;
    std::initializer_list<int> arguments;
    int result;
    bool any_number;
};

static const GojoFunction FUNCTIONS[] = {
#include "functions.inc"
};

static const int MAX_ARGUMENTS = 24;
static_assert([] {
    for (const GojoMethod &m : METHODS) {
        int count = 0;
        for (const char *c = m.arguments; *c; c++) {
            count++;
        }
        if (count > MAX_ARGUMENTS) {
            return false;
        }
    }
    return true;
}());

static String text(const void *value) {
    const GojoValue *v = static_cast<const GojoValue *>(value);
    return v->length > 0 ? String::utf8(v->s, v->length) : String();
}

static void return_text(const String &string, void *ret) {
    CharString bytes = string.utf8();
    GojoValue *v = static_cast<GojoValue *>(ret);
    v->type = GOJO_STRING;
    v->length = int32_t(bytes.length());
    v->s = gojo_host_text_copy(bytes.get_data(), v->length);
}

// A String, StringName or NodePath being passed to Godot.
struct TextArgument {
    alignas(8) char storage[8];
    char kind = 0;

    void set(char k, const void *value) {
        kind = k;
        switch (kind) {
            case 's': new (storage) String(text(value)); break;
            case 'n': new (storage) StringName(text(value)); break;
            case 'h': new (storage) NodePath(text(value)); break;
        }
    }
    ~TextArgument() {
        switch (kind) {
            case 's': reinterpret_cast<String *>(storage)->~String(); break;
            case 'n': reinterpret_cast<StringName *>(storage)->~StringName(); break;
            case 'h': reinterpret_cast<NodePath *>(storage)->~NodePath(); break;
        }
    }
};
static_assert(sizeof(String) == 8 && sizeof(StringName) == 8 && sizeof(NodePath) == 8);

static GDExtensionObjectPtr find(uint64_t id) { return id ? gdextension_interface::object_get_instance_from_id(id) : nullptr; }

// Finds what to call, and logs an error if it can't be.
static bool prepare(int32_t number, uint64_t object_id, GDExtensionMethodBindPtr &bind, GDExtensionObjectPtr &object) {
    const GojoMethod &m = METHODS[number];
    static GDExtensionMethodBindPtr binds[std::size(METHODS)];
    if (!binds[number]) {
        StringName class_name(m.class_name), name(m.name);
        binds[number] = gdextension_interface::classdb_get_method_bind(class_name._native_ptr(), name._native_ptr(), m.hash);
        ERR_FAIL_NULL_V_MSG(binds[number], false, vformat("This version of Godot has no %s.%s that fits Gojo's", m.class_name, m.name));
    }

    bind = binds[number];
    if (m.flags & GOJO_SINGLETON) {
        StringName name(m.class_name);
        object = gdextension_interface::global_get_singleton(name._native_ptr());
    } else if (!(m.flags & GOJO_STATIC)) {
        object = find(object_id);
    }
    if (!object && !(m.flags & GOJO_STATIC)) {
        ERR_PRINT(vformat("%s.%s called on a freed object", m.class_name, m.name));
        return false;
    }
    return true;
}

void gojo_host_call(int32_t number, uint64_t object_id, const void *const *arguments, void *ret) {
    const GojoMethod &m = METHODS[number];
    GDExtensionMethodBindPtr bind = nullptr;
    GDExtensionObjectPtr object = nullptr;
    if (!prepare(number, object_id, bind, object)) {
        return;
    }

    TextArgument texts[MAX_ARGUMENTS];
    GDExtensionObjectPtr objects[MAX_ARGUMENTS];
    GDExtensionConstTypePtr passed[MAX_ARGUMENTS];
    for (int i = 0; m.arguments[i]; i++) {
        char kind = m.arguments[i];
        if (kind == 'p') {
            passed[i] = arguments[i];
        } else if (kind == 'o') {
            uint64_t id = *static_cast<const uint64_t *>(arguments[i]);
            objects[i] = find(id);
            if (id && !objects[i]) {
                ERR_PRINT(vformat("%s.%s was given a freed object", m.class_name, m.name));
                return;
            }
            passed[i] = &objects[i];
        } else {
            texts[i].set(kind, arguments[i]);
            passed[i] = texts[i].storage;
        }
    }

    auto call = [&](void *result) { gdextension_interface::object_method_bind_ptrcall(bind, object, passed, result); };
    switch (m.result) {
        case 's': {
            String result;
            call(&result);
            return_text(result, ret);
            break;
        }
        case 'n': {
            StringName result;
            call(&result);
            return_text(result, ret);
            break;
        }
        case 'h': {
            NodePath result;
            call(&result);
            return_text(String(result), ret);
            break;
        }
        case 'o':
        case 'r': {  // an 'r' result comes with a reference, which now belongs to the script's handle
            GDExtensionObjectPtr result = nullptr;
            call(&result);
            *static_cast<uint64_t *>(ret) = result ? gdextension_interface::object_get_instance_id(result) : 0;
            break;
        }
        default: call(ret);
    }
}

// Takes the arguments out of their boxes. False if one is an object that is gone.
static bool open_all(const GojoValue *args, int32_t count, std::vector<Variant> &values) {
    bool all = true;
    for (int32_t i = 0; i < count; i++) {
        values.push_back(gojo::to_variant(args[i]));
        all = all && !(args[i].type == GOJO_OBJECT && args[i].i && !values.back().get_validated_object());
    }
    return all;
}

uint64_t gojo_host_call_boxed(int32_t number, uint64_t object_id, const GojoValue *args, int32_t count) {
    const GojoMethod &m = METHODS[number];
    std::vector<Variant> values;
    bool alive = open_all(args, count, values);
    GDExtensionMethodBindPtr bind = nullptr;
    GDExtensionObjectPtr object = nullptr;
    if (!prepare(number, object_id, bind, object)) {
        return 0;
    }
    if (!alive) {
        ERR_PRINT(vformat("%s.%s was given a freed object", m.class_name, m.name));
        return 0;
    }
    std::vector<GDExtensionConstVariantPtr> passed;
    for (const Variant &value : values) {
        passed.push_back(value._native_ptr());
    }
    Variant result;
    GDExtensionCallError error{};
    gdextension_interface::object_method_bind_call(bind, object, passed.data(), count, result._native_ptr(), &error);
    String problem;
    switch (error.error) {
        case GDEXTENSION_CALL_OK: return gojo::boxed(result);
        case GDEXTENSION_CALL_ERROR_INVALID_METHOD: problem = "there is no such method"; break;
        case GDEXTENSION_CALL_ERROR_INVALID_ARGUMENT:
            problem = vformat("argument %d has to be a %s", error.argument + 1, Variant::get_type_name(Variant::Type(error.expected)));
            break;
        case GDEXTENSION_CALL_ERROR_TOO_MANY_ARGUMENTS: problem = vformat("it takes %d arguments at most", error.expected); break;
        case GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS: problem = vformat("it needs %d arguments", error.expected); break;
        default: problem = "the call failed";
    }
    ERR_PRINT(vformat("%s.%s: %s", m.class_name, m.name, problem));
    return 0;
}

// Room for any type a global function takes.
struct Native {
    alignas(8) char bytes[16] = {};
    Variant::Type type = Variant::NIL;

    ~Native() {
        if (auto destroy = type == Variant::NIL ? nullptr : gdextension_interface::variant_get_ptr_destructor(GDExtensionVariantType(type))) {
            destroy(bytes);
        }
    }
};
static_assert(sizeof(PackedByteArray) == 16 && sizeof(PackedInt64Array) == 16 && sizeof(RID) == 8);

uint64_t gojo_host_call_function(int32_t number, const GojoValue *args, int32_t count) {
    const GojoFunction &f = FUNCTIONS[number];
    static GDExtensionPtrUtilityFunction functions[std::size(FUNCTIONS)];
    std::vector<Variant> values;
    open_all(args, count, values);  // is_instance_valid may be given an object that is gone
    if (!functions[number]) {
        StringName name(f.name);
        functions[number] = gdextension_interface::variant_get_ptr_utility_function(name._native_ptr(), f.hash);
        ERR_FAIL_NULL_V_MSG(functions[number], 0, vformat("This version of Godot has no %s that fits Gojo's", f.name));
    }
    std::vector<Native> natives(size_t(count) + 1);
    std::vector<GDExtensionConstTypePtr> passed;
    for (int32_t i = 0; i < count; i++) {
        int type = f.any_number ? -1 : f.arguments.begin()[i];
        if (type == -1) {
            passed.push_back(values[i]._native_ptr());
        } else {
            gojo::copy_out(values[i], Variant::Type(type), natives[i].bytes);
            natives[i].type = Variant::Type(type);
            passed.push_back(natives[i].bytes);
        }
    }
    if (f.result <= 0) {
        Variant result;
        functions[number](f.result ? result._native_ptr() : nullptr, passed.data(), count);
        return gojo::boxed(result);
    }
    Native &result = natives.back();
    Variant::Type type = Variant::Type(f.result);
    gdextension_interface::variant_get_ptr_constructor(GDExtensionVariantType(type), 0)(result.bytes, nullptr);
    result.type = type;
    functions[number](result.bytes, passed.data(), count);
    return gojo::boxed(gojo::copy_in(type, result.bytes));
}

const char *gojo_host_text_copy(const char *bytes, int32_t length) {
    char *copy = static_cast<char *>(malloc(size_t(length) + 1));
    memcpy(copy, bytes, size_t(length));
    copy[length] = 0;
    return copy;
}

void gojo_host_print(const GojoValue *line) { UtilityFunctions::print(text(line)); }

void gojo_host_text_free(const char *returned) { free(const_cast<char *>(returned)); }

uint64_t gojo_host_new(const GojoValue *class_name) {
    Variant made = ClassDBSingleton::get_singleton()->instantiate(text(class_name));
    Object *object = made;
    if (!object) {
        return 0;
    }
    if (RefCounted *counted = Object::cast_to<RefCounted>(object)) {
        counted->reference();  // for the script's handle; `made` drops its own
    }
    return object->get_instance_id();
}

uint8_t gojo_host_is_valid(uint64_t id) { return find(id) != nullptr; }

uint8_t gojo_host_is_class(uint64_t id, const GojoValue *class_name) {
    Object *object = id ? ObjectDB::get_instance(id) : nullptr;
    return object && object->is_class(text(class_name));
}

void gojo_host_free(uint64_t id) {
    Object *object = id ? ObjectDB::get_instance(id) : nullptr;
    if (!object) {
        ERR_PRINT("free called on a freed object");
    } else if (Node *node = Object::cast_to<Node>(object)) {
        node->queue_free();
    } else if (Object::cast_to<RefCounted>(object)) {
        ERR_PRINT(vformat("a %s is reference counted, so it can't be freed by hand", object->get_class()));
    } else {
        object->call("free");
    }
}

void gojo_host_retain(uint64_t id) {
    if (RefCounted *object = Object::cast_to<RefCounted>(ObjectDB::get_instance(id))) {
        object->reference();
    }
}

void gojo_host_release(uint64_t id) {
    RefCounted *object = Object::cast_to<RefCounted>(ObjectDB::get_instance(id));
    if (object && object->unreference()) {
        gdextension_interface::object_destroy(object->_owner);
    }
}
