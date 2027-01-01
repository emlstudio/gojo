#include "values.h"

#include "instance.h"

#include "ok_hsl.h"

#include <godot_cpp/classes/class_db_singleton.hpp>
#include <godot_cpp/core/error_macros.hpp>
#include <godot_cpp/core/object.hpp>
#include <godot_cpp/godot.hpp>
#include <godot_cpp/variant/utility_functions.hpp>

#include <cmath>
#include <cstring>
#include <type_traits>

using namespace godot;

namespace gojo {

String GojoType::name() const {
    return any ? String("Variant") : type == Variant::OBJECT ? String(class_name) : element ? "Array[" + element->name() + "]" : Variant::get_type_name(type);
}

PropertyHint GojoType::hint() const {
    if (element) {
        return type == Variant::ARRAY && !element->any ? PROPERTY_HINT_TYPE_STRING : PROPERTY_HINT_NONE;
    }
    if (type != Variant::OBJECT) {
        return PROPERTY_HINT_NONE;
    }
    ClassDBSingleton *classes = ClassDBSingleton::get_singleton();
    return classes->is_parent_class(class_name, "Node") ? PROPERTY_HINT_NODE_TYPE
            : classes->is_parent_class(class_name, "Resource") ? PROPERTY_HINT_RESOURCE_TYPE
                                                               : PROPERTY_HINT_NONE;
}

bool GojoType::shown() const {
    return element ? element->any || element->shown() : !any && type != Variant::CALLABLE && type != Variant::RID && (type != Variant::OBJECT || hint() != PROPERTY_HINT_NONE);
}

String GojoType::hint_string() const {
    if (hint() != PROPERTY_HINT_TYPE_STRING) {
        return hint() == PROPERTY_HINT_NONE ? String() : String(class_name);
    }
    // An array says what is in it as type:hint_string, or type/hint:hint_string.
    PropertyHint inner = element->hint();
    String of = String::num_int64(element->type);
    if (inner != PROPERTY_HINT_NONE && inner != PROPERTY_HINT_TYPE_STRING) {
        of += "/" + String::num_int64(inner);
    }
    return of + ":" + element->hint_string();
}

Array GojoType::array() const {
    Array made;
    if (!any) {
        made.set_typed(type, class_name, Variant());
    }
    return made;
}

GojoType gojo_type(const String &name) {
    static const std::pair<const char *, Variant::Type> plain[] = { { "", Variant::NIL }, { "Bool", Variant::BOOL }, { "Int", Variant::INT },
        { "Float64", Variant::FLOAT }, { "String", Variant::STRING }, { "UInt8", Variant::INT } };
    for (const auto &[mojo_name, type] : plain) {
        if (name == mojo_name) {
            return { type };
        }
    }
    if (name == "Variant") {
        return { Variant::NIL, {}, true };
    }
    if (name.begins_with("List[")) {
        return { name == "List[UInt8]" ? Variant::PACKED_BYTE_ARRAY : Variant::ARRAY, {}, false, std::make_shared<GojoType>(gojo_type(name.substr(5, name.length() - 6))) };
    }
    for (int i = Variant::VECTOR2; i < Variant::ARRAY; i++) {  // the others have Godot's names
        if (i != Variant::OBJECT && name == Variant::get_type_name(Variant::Type(i))) {
            return { Variant::Type(i) };
        }
    }
    return { Variant::OBJECT, StringName(name == "GodotScript" ? String("Script") : name) };
}

// The type of a packed array's elements, or nil.
static Variant::Type packed_element(Variant::Type type) {
    switch (type) {
        case Variant::PACKED_BYTE_ARRAY:
        case Variant::PACKED_INT32_ARRAY:
        case Variant::PACKED_INT64_ARRAY: return Variant::INT;
        case Variant::PACKED_FLOAT32_ARRAY:
        case Variant::PACKED_FLOAT64_ARRAY: return Variant::FLOAT;
        case Variant::PACKED_STRING_ARRAY: return Variant::STRING;
        case Variant::PACKED_VECTOR2_ARRAY: return Variant::VECTOR2;
        case Variant::PACKED_VECTOR3_ARRAY: return Variant::VECTOR3;
        case Variant::PACKED_COLOR_ARRAY: return Variant::COLOR;
        case Variant::PACKED_VECTOR4_ARRAY: return Variant::VECTOR4;
        default: return Variant::NIL;
    }
}

Variant converted(const Variant &value, Variant::Type type) {
    if (value.get_type() == type) {
        return value;
    }
    if (type == Variant::INT && value.get_type() == Variant::FLOAT) {
        return int64_t(double(value));
    }
    if (type == Variant::FLOAT && value.get_type() == Variant::INT) {
        return double(int64_t(value));
    }
    if (type == Variant::STRING && (value.get_type() == Variant::STRING_NAME || value.get_type() == Variant::NODE_PATH)) {
        return String(value);
    }
    if (type > Variant::STRING && type != Variant::OBJECT && gdextension_interface::variant_can_convert_strict(GDExtensionVariantType(value.get_type()), GDExtensionVariantType(type))) {
        return UtilityFunctions::type_convert(value, type);
    }
    return Variant();
}

bool convert(const Variant &value, const GojoType &type, Variant &out) {
    if (type.any) {
        out = value;
        return true;
    }
    if (type.element) {
        Variant::Type packed = packed_element(value.get_type());
        if (value.get_type() != Variant::ARRAY && packed == Variant::NIL) {
            return false;
        }
        if (type.element->any || (packed != Variant::NIL && packed == type.element->type)) {
            out = value;
            return true;
        }
        Array from = value, to = type.element->array();
        to.resize(from.size());
        for (int64_t i = 0; i < from.size(); i++) {
            Variant item;
            if (!convert(from[i], *type.element, item)) {
                return false;
            }
            to[i] = item;
        }
        out = to;
        return true;
    }
    if (type.type != Variant::OBJECT) {
        out = converted(value, type.type);
        return out.get_type() == type.type;
    }
    Object *object = value.get_validated_object();
    out = object ? value : Variant();
    return object ? object->is_class(type.class_name) : value.get_type() == Variant::NIL || value.get_type() == Variant::OBJECT;
}

GojoValue to_gojo(const Variant &value, const GojoType &type, CharString &text) {
    GojoValue v{};
    v.type = type.any ? int32_t(GOJO_BOX) : int32_t(type.type);
    switch (v.type) {
        case GOJO_NIL: break;
        case GOJO_BOOL: v.i = bool(value); break;
        case GOJO_INT: v.i = value; break;
        case GOJO_FLOAT: v.f = value; break;
        case GOJO_STRING:
            text = String(value).utf8();
            v.s = text.get_data();
            v.length = int32_t(text.length());
            break;
        case GOJO_VECTOR2: {
            Vector2 xy = value;
            v.v2[0] = xy.x;
            v.v2[1] = xy.y;
            break;
        }
        case GOJO_OBJECT:
            if (Object *object = value.get_validated_object()) {
                v.i = int64_t(object->get_instance_id());
            }
            break;
        default:
            v.type = GOJO_BOX;
            v.i = value.get_type() == Variant::NIL ? 0 : int64_t(reinterpret_cast<intptr_t>(memnew(Variant(value))));
    }
    return v;
}

GojoValue give(const Variant &value, const GojoType &type) {
    CharString text;
    GojoValue v = to_gojo(value, type, text);
    if (v.type == GOJO_STRING) {
        v.s = gojo_host_text_copy(text.get_data(), v.length);
    } else if (v.type == GOJO_OBJECT && v.i) {
        gojo_host_retain(uint64_t(v.i));
    }
    return v;
}

Variant to_variant(const GojoValue &value) {
    switch (value.type) {
        case GOJO_BOX: {
            Variant *box = reinterpret_cast<Variant *>(intptr_t(value.i));
            Variant out = box ? *box : Variant();
            if (box) {
                memdelete(box);
            }
            return out;
        }
        case GOJO_BOOL: return value.i != 0;
        case GOJO_INT: return value.i;
        case GOJO_FLOAT: return value.f;
        case GOJO_STRING: return value.length > 0 ? String::utf8(value.s, value.length) : String();
        case GOJO_VECTOR2: return Vector2(value.v2[0], value.v2[1]);
        case GOJO_OBJECT: return value.i ? Variant(ObjectDB::get_instance(uint64_t(value.i))) : Variant();
        default: return Variant();
    }
}

Variant take(const GojoValue &value) {
    Variant out = to_variant(value);
    if (value.type == GOJO_STRING) {
        gojo_host_text_free(value.s);
    } else if (value.type == GOJO_OBJECT && value.i) {
        gojo_host_release(uint64_t(value.i));
    }
    return out;
}

static Variant &in(uint64_t box) {
    static_assert(sizeof(uint64_t) == sizeof(Variant *));
    return *reinterpret_cast<Variant *>(box);
}

uint64_t boxed(const Variant &value) { return value.get_type() == Variant::NIL ? 0 : uint64_t(reinterpret_cast<uintptr_t>(memnew(Variant(value)))); }

void copy_out(const Variant &value, Variant::Type type, void *bytes) {
    static GDExtensionTypeFromVariantConstructorFunc functions[Variant::VARIANT_MAX];
    if (!functions[type]) {
        functions[type] = gdextension_interface::get_variant_to_type_constructor(GDExtensionVariantType(type));
    }
    functions[type](bytes, const_cast<Variant &>(value)._native_ptr());
}

Variant copy_in(Variant::Type type, const void *bytes) {
    static GDExtensionVariantFromTypeConstructorFunc functions[Variant::VARIANT_MAX];
    if (!functions[type]) {
        functions[type] = gdextension_interface::get_variant_from_type_constructor(GDExtensionVariantType(type));
    }
    Variant value;
    functions[type](value._native_ptr(), const_cast<void *>(bytes));
    return value;
}

// gojo_describe writes numbers that JSON can't hold as text.
static double number(const Variant &value) {
    if (value.get_type() != Variant::STRING) {
        return value;
    }
    String text = value;
    return text == "inf" ? INFINITY : text == "-inf" ? -INFINITY : NAN;
}

Variant from_json(const Variant &json, const GojoType &type) {
    if (type.element) {
        Array from = json, to = type.element->array();
        for (int64_t i = 0; i < from.size(); i++) {
            to.push_back(from_json(from[i], *type.element));
        }
        return type.type == Variant::ARRAY ? Variant(to) : Variant(PackedByteArray(to));
    }
    switch (type.type) {
        case Variant::NIL:
        case Variant::OBJECT: return Variant();
        case Variant::FLOAT: return number(json);
        case Variant::BOOL:
        case Variant::INT:
        case Variant::STRING: return converted(json, type.type);
        case Variant::DICTIONARY: return Dictionary();
        case Variant::CALLABLE: return Callable();
        default: break;
    }
    Array words = json;  // the bytes of the others
    uint32_t bytes[16] = {};
    for (int64_t i = 0; i < words.size() && i < 16; i++) {
        bytes[i] = uint32_t(int64_t(words[i]));
    }
    return copy_in(type.type, bytes);
}

// --- What scripts call, in terms of the above

static GojoType type_in(const GojoValue *name) { return gojo_type(to_variant(*name)); }

static Dictionary dictionary_in(uint64_t box) { return box && in(box).get_type() == Variant::DICTIONARY ? Dictionary(in(box)) : Dictionary(); }

}  // namespace gojo

using namespace gojo;

uint64_t gojo_host_box(const GojoValue *value) { return value->type == GOJO_BOX ? uint64_t(value->i) : boxed(to_variant(*value)); }
uint64_t gojo_host_box_copy(uint64_t box) { return box ? boxed(in(box)) : 0; }

void gojo_host_box_free(uint64_t box) {
    if (box) {
        memdelete(&in(box));
    }
}

void gojo_host_box_type(uint64_t box, GojoValue *name) { *name = give(Variant::get_type_name(box ? in(box).get_type() : Variant::NIL), { Variant::STRING }); }

uint8_t gojo_host_unbox(uint64_t box, const GojoValue *type_name, GojoValue *out) {
    GojoType type = type_in(type_name);
    Variant value;
    if ((!box && !type.any) || !convert(box ? in(box) : Variant(), type, value) || (type.type == Variant::OBJECT && value.get_type() == Variant::NIL)) {
        return 0;
    }
    *out = give(value, type);
    return 1;
}

uint64_t gojo_host_box_plain(int32_t type, const void *bytes) { return boxed(copy_in(Variant::Type(type), bytes)); }

void gojo_host_ok_hsl(float *color, uint8_t to_hsl) { ok_hsl(color, to_hsl != 0); }

void gojo_host_unbox_plain(uint64_t box, int32_t type, void *bytes) {
    if (box && in(box).get_type() == type) {
        copy_out(in(box), Variant::Type(type), bytes);
    }
}

uint64_t gojo_host_box_list(const GojoValue *type_name, int64_t size, const void *items, int64_t count) {
    if (size == 1) {
        PackedByteArray bytes;
        bytes.resize(count);
        memcpy(bytes.ptrw(), items, size_t(count));
        return boxed(bytes);
    }
    GojoType type = type_in(type_name);
    Array list = type.array();
    list.resize(count);
    for (int64_t i = 0; i < count; i++) {
        const char *item = static_cast<const char *>(items) + i * size;
        if (size == 0) {
            list[i] = to_variant(static_cast<const GojoValue *>(items)[i]);
        } else if (size == 4) {  // Int32 or Float32; Godot's own are twice that
            list[i] = type.type == Variant::INT ? Variant(*reinterpret_cast<const int32_t *>(item)) : Variant(*reinterpret_cast<const float *>(item));
        } else {
            list[i] = copy_in(type.type, item);
        }
    }
    return boxed(list);
}

// Copies numbers or vectors, which may be of another size.
template <typename To, typename From>
static void copy_all(const From *from, void *to, int64_t count) {
    if constexpr (std::is_same_v<To, From>) {
        memcpy(to, from, size_t(count) * sizeof(To));
    } else {
        for (int64_t i = 0; i < count; i++) {
            static_cast<To *>(to)[i] = To(from[i]);
        }
    }
}

// Calls `use` with an empty packed array of the type. False if it isn't a packed array, or one of text.
template <typename Use>
static bool with_packed(Variant::Type type, Use use) {
    switch (type) {
        case Variant::PACKED_BYTE_ARRAY: use(PackedByteArray()); return true;
        case Variant::PACKED_INT32_ARRAY: use(PackedInt32Array()); return true;
        case Variant::PACKED_INT64_ARRAY: use(PackedInt64Array()); return true;
        case Variant::PACKED_FLOAT32_ARRAY: use(PackedFloat32Array()); return true;
        case Variant::PACKED_FLOAT64_ARRAY: use(PackedFloat64Array()); return true;
        case Variant::PACKED_VECTOR2_ARRAY: use(PackedVector2Array()); return true;
        case Variant::PACKED_VECTOR3_ARRAY: use(PackedVector3Array()); return true;
        case Variant::PACKED_COLOR_ARRAY: use(PackedColorArray()); return true;
        case Variant::PACKED_VECTOR4_ARRAY: use(PackedVector4Array()); return true;
        default: return false;
    }
}

uint64_t gojo_host_box_packed(int32_t type, int64_t size, const void *items, int64_t count) {
    uint64_t box = 0;
    bool numbers = with_packed(Variant::Type(type), [&](auto array) {
        using Item = std::remove_pointer_t<decltype(array.ptrw())>;
        array.resize(count);
        if (count == 0) {
        } else if constexpr (std::is_integral_v<Item>) {
            size == 1 ? copy_all<Item>(static_cast<const uint8_t *>(items), array.ptrw(), count)
                    : size == 4 ? copy_all<Item>(static_cast<const int32_t *>(items), array.ptrw(), count)
                                : copy_all<Item>(static_cast<const int64_t *>(items), array.ptrw(), count);
        } else if constexpr (std::is_floating_point_v<Item>) {
            size == 4 ? copy_all<Item>(static_cast<const float *>(items), array.ptrw(), count) : copy_all<Item>(static_cast<const double *>(items), array.ptrw(), count);
        } else {
            copy_all<Item>(static_cast<const Item *>(items), array.ptrw(), count);
        }
        box = boxed(array);
    });
    if (numbers) {
        return box;
    }
    PackedStringArray texts;
    for (int64_t i = 0; i < count; i++) {
        texts.push_back(to_variant(static_cast<const GojoValue *>(items)[i]));
    }
    return boxed(texts);
}

int64_t gojo_host_list_size(uint64_t box) {
    if (!box) {
        return 0;
    }
    const Variant &value = in(box);
    if (value.get_type() == Variant::DICTIONARY) {
        return Dictionary(value).size();
    }
    if (value.get_type() == Variant::PACKED_STRING_ARRAY) {
        return PackedStringArray(value).size();
    }
    int64_t count = 0;
    bool packed = with_packed(value.get_type(), [&](auto array) { count = decltype(array)(value).size(); });
    return packed ? count : value.get_type() == Variant::ARRAY ? Array(value).size() : 0;
}

void gojo_host_list_read(uint64_t box, const GojoValue *type_name, int64_t size, void *items, int64_t count) {
    if (count == 0) {
        return;
    }
    GojoType type = type_in(type_name);
    const Variant &value = in(box);
    if (size != 0 && packed_element(value.get_type()) == type.type) {
        with_packed(value.get_type(), [&](auto empty) {
            const decltype(empty) array = value;
            using Item = std::remove_cv_t<std::remove_pointer_t<decltype(array.ptr())>>;
            if constexpr (std::is_integral_v<Item>) {
                size == 1 ? copy_all<uint8_t>(array.ptr(), items, count) : size == 4 ? copy_all<int32_t>(array.ptr(), items, count) : copy_all<int64_t>(array.ptr(), items, count);
            } else if constexpr (std::is_floating_point_v<Item>) {
                size == 4 ? copy_all<float>(array.ptr(), items, count) : copy_all<double>(array.ptr(), items, count);
            } else {
                copy_all<Item>(array.ptr(), items, count);
            }
        });
        return;
    }
    const Array list = value;
    for (int64_t i = 0; i < count; i++) {
        Variant item;
        convert(list[i], type, item);
        if (size == 0) {
            static_cast<GojoValue *>(items)[i] = give(item, type);
        } else if (size == 1) {
            static_cast<uint8_t *>(items)[i] = uint8_t(int64_t(item));
        } else if (size == 4 && type.type == Variant::INT) {
            static_cast<int32_t *>(items)[i] = int32_t(int64_t(item));
        } else if (size == 4) {
            static_cast<float *>(items)[i] = float(double(item));
        } else {
            copy_out(item, type.type, static_cast<char *>(items) + i * size);
        }
    }
}

uint64_t gojo_host_dictionary_new(void) { return boxed(Dictionary()); }

uint64_t gojo_host_dictionary_get(uint64_t box, uint64_t key) {
    return boxed(dictionary_in(box).get(key ? in(key) : Variant(), Variant()));
}

void gojo_host_dictionary_set(uint64_t box, uint64_t key, uint64_t value) {
    ERR_FAIL_COND_MSG(!box, "a Dictionary that is an argument's default can't be changed");
    Dictionary dictionary = dictionary_in(box);
    dictionary[key ? in(key) : Variant()] = value ? in(value) : Variant();
}

uint8_t gojo_host_dictionary_has(uint64_t box, uint64_t key) { return dictionary_in(box).has(key ? in(key) : Variant()); }
void gojo_host_dictionary_erase(uint64_t box, uint64_t key) { dictionary_in(box).erase(key ? in(key) : Variant()); }
uint64_t gojo_host_dictionary_keys(uint64_t box) { return boxed(dictionary_in(box).keys()); }

uint64_t gojo_host_callable(uint64_t object_id, const GojoValue *method_text) {
    StringName method = String(to_variant(*method_text));
    GojoInstance *running = GojoInstance::running();
    Object *object = object_id ? ObjectDB::get_instance(object_id) : running ? running->owner : nullptr;
    if (!object) {
        ERR_PRINT(vformat("Callable(\"%s\") needs an object that exists, or a running method of a script that has a node", method));
        return 0;
    }
    if (!object->has_method(method)) {
        ERR_PRINT(vformat("Callable: this %s has no method %s", object->get_class(), method));
        return 0;
    }
    return boxed(Callable(object, method));
}
