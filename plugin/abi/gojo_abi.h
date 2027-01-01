// The C interface between the plugin and a compiled script library.
#pragma once
#include "api_hash.h"

#include <stdint.h>

// Type numbers match Godot's Variant types. Every other type goes in a box: `i` is the address of a
// Variant, or 0 for null, which belongs to whoever receives the value.
enum { GOJO_BOX = -1, GOJO_NIL = 0, GOJO_BOOL = 1, GOJO_INT = 2, GOJO_FLOAT = 3, GOJO_STRING = 4, GOJO_VECTOR2 = 5, GOJO_OBJECT = 24 };

typedef struct {
    int32_t type;
    int32_t length;  // bytes, strings only
    union {
        int64_t i;  // also an object's instance ID, 0 for none
        double f;
        float v2[2];
        const char *s;  // UTF-8, not null-terminated, borrowed
    };
} GojoValue;

// Every script library exports these, each with a gojo_ prefix.
//
// describe writes at most `capacity` bytes of JSON and returns the full length.
// A string from get is valid until the instance is next touched, so copy it at once.
// set copies its value, and returns 0 without changing anything if the type is wrong.
// call runs a method by its place in the description, and returns 0 if there is none that takes
// `count` arguments. The caller owns what it returns: text has to go to gojo_host_text_free, and
// an object to gojo_host_release.
#define GOJO_LIBRARY_FUNCTIONS(X) \
    X(uint64_t, api_hash, (void)) \
    X(int64_t, describe, (char *out, int64_t capacity)) \
    X(void *, create, (int32_t script, uint64_t owner_id)) \
    X(void, destroy, (int32_t script, void *instance)) \
    X(uint8_t, get, (int32_t script, void *instance, int32_t field, GojoValue *out)) \
    X(uint8_t, set, (int32_t script, void *instance, int32_t field, const GojoValue *value)) \
    X(uint8_t, call, (int32_t script, void *instance, int32_t method, const GojoValue *args, int32_t count, GojoValue *ret))

// The plugin (and gojo_describe, as stubs) exports these for script libraries to call.
#ifdef __cplusplus
extern "C" {
#endif
#define GOJO_EXPORT __attribute__((visibility("default")))
//
// call: runs row `method` of plugin/generated/methods.inc on an object, by instance ID. If the
// object is gone it logs an error and leaves `ret` alone. Text goes in as GojoValue, and comes
// back as a GojoValue whose string has to be given to text_free.
// new: returns the ID of a new object, with one reference if it is reference counted.
GOJO_EXPORT void gojo_host_call(int32_t method, uint64_t object_id, const void *const *args, void *ret);
GOJO_EXPORT void gojo_host_text_free(const char *text);
// Text that text_free can free.
GOJO_EXPORT const char *gojo_host_text_copy(const char *text, int32_t length);
GOJO_EXPORT void gojo_host_print(const GojoValue *text);
GOJO_EXPORT uint64_t gojo_host_new(const GojoValue *class_name);
GOJO_EXPORT void gojo_host_free(uint64_t object_id);
GOJO_EXPORT uint8_t gojo_host_is_valid(uint64_t object_id);
GOJO_EXPORT uint8_t gojo_host_is_class(uint64_t object_id, const GojoValue *class_name);
// connect: joins a signal of an object to a method of the running script, or parts them.
// emit: sends a signal that belongs to the script on `owner`.
GOJO_EXPORT void gojo_host_connect(uint64_t source, const GojoValue *signal, const GojoValue *method, uint8_t connect);
GOJO_EXPORT void gojo_host_emit(uint64_t owner, const GojoValue *signal, const GojoValue *args, int32_t count);
// call_script: calls a method of the script on `target`. The caller owns the result, as for call.
GOJO_EXPORT void gojo_host_call_script(uint64_t target, const GojoValue *method, const GojoValue *args, int32_t count, GojoValue *ret);
// A field of the script on an object, as the named type. Without one, `value` stays as it is.
GOJO_EXPORT void gojo_host_get_field(uint64_t target, const GojoValue *name, const GojoValue *type, GojoValue *value);
GOJO_EXPORT void gojo_host_set_field(uint64_t target, const GojoValue *name, const GojoValue *value);
// Boxes. The arguments stay the caller's, except that box and box_list use up the boxes in what they
// are given. Results belong to the caller; so does what unbox and list_read write, as for call.
// Types are named as in Mojo, such as "List[Node]". box_plain and unbox_plain copy the bytes of
// types such as Color. Items of a list are `size` bytes each, or GojoValues if that is 0.
GOJO_EXPORT uint64_t gojo_host_box(const GojoValue *value);
GOJO_EXPORT uint64_t gojo_host_box_copy(uint64_t box);
GOJO_EXPORT void gojo_host_box_free(uint64_t box);
GOJO_EXPORT void gojo_host_box_type(uint64_t box, GojoValue *name);
GOJO_EXPORT uint8_t gojo_host_unbox(uint64_t box, const GojoValue *type, GojoValue *out);
GOJO_EXPORT uint64_t gojo_host_box_plain(int32_t type, const void *bytes);
GOJO_EXPORT void gojo_host_unbox_plain(uint64_t box, int32_t type, void *bytes);
// Changes a color's first three numbers to OK HSL, or back.
GOJO_EXPORT void gojo_host_ok_hsl(float *color, uint8_t to_hsl);
GOJO_EXPORT uint64_t gojo_host_box_list(const GojoValue *type, int64_t size, const void *items, int64_t count);
// A packed array of the given Variant type, in one piece unless it is of text.
GOJO_EXPORT uint64_t gojo_host_box_packed(int32_t type, int64_t size, const void *items, int64_t count);
GOJO_EXPORT int64_t gojo_host_list_size(uint64_t box);
GOJO_EXPORT void gojo_host_list_read(uint64_t box, const GojoValue *type, int64_t size, void *items, int64_t count);
GOJO_EXPORT uint64_t gojo_host_dictionary_new(void);
GOJO_EXPORT uint64_t gojo_host_dictionary_get(uint64_t box, uint64_t key);
GOJO_EXPORT void gojo_host_dictionary_set(uint64_t box, uint64_t key, uint64_t value);
GOJO_EXPORT uint8_t gojo_host_dictionary_has(uint64_t box, uint64_t key);
GOJO_EXPORT void gojo_host_dictionary_erase(uint64_t box, uint64_t key);
GOJO_EXPORT uint64_t gojo_host_dictionary_keys(uint64_t box);
// Calls a method or a global function by its number, with any types. The boxes in `args` are used up; the
// result is a new one.
GOJO_EXPORT uint64_t gojo_host_call_boxed(int32_t method, uint64_t object_id, const GojoValue *args, int32_t count);
GOJO_EXPORT uint64_t gojo_host_call_function(int32_t function, const GojoValue *args, int32_t count);
// A method of an object, or of the running script if the object is 0.
// Calls a method without arguments of an object after some seconds of the game.
GOJO_EXPORT void gojo_host_after(double seconds, uint64_t object_id, const GojoValue *method);
GOJO_EXPORT uint64_t gojo_host_callable(uint64_t object_id, const GojoValue *method);
// Scripts built for breakpoints use these. enter: a method begins; `script` is the address of the script's
// struct if it is one of its methods, or 0. The texts are UTF-8 and stay the library's. The method keeps
// `line` up to date in what it gets, and calls host_line before each line for which `ask` isn't 0. That is
// quick enough for every line, which a call isn't. leave: it has ended.
enum { GOJO_MOST_LINES = 65536 };  // in a file; `ask` has this many
typedef struct {
    const uint8_t *ask;
    int64_t line;
} GojoHere;
GOJO_EXPORT GojoHere *gojo_host_enter(const char *path, int64_t path_length, const char *name, int64_t name_length, const void *script);
GOJO_EXPORT void gojo_host_leave(GojoHere *here);
// Whether the game stops at this line. Then come its variables, each as its place in `names`, which has
// commas between them, and then gojo_host_stop, which returns when the game may go on.
GOJO_EXPORT uint8_t gojo_host_line(GojoHere *here);
GOJO_EXPORT void gojo_host_local(const char *names, int64_t names_length, int64_t index, const GojoValue *value);
GOJO_EXPORT void gojo_host_stop(GojoHere *here);
GOJO_EXPORT void gojo_host_retain(uint64_t object_id);
GOJO_EXPORT void gojo_host_release(uint64_t object_id);
#ifdef __cplusplus
}
#endif
