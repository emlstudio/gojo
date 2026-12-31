// The C interface between the plugin and a compiled script library.
#pragma once
#include "api_hash.h"

#include <stdint.h>

// Type numbers match Godot's Variant types.
enum { GOJO_NIL = 0, GOJO_BOOL = 1, GOJO_INT = 2, GOJO_FLOAT = 3, GOJO_STRING = 4, GOJO_VECTOR2 = 5, GOJO_OBJECT = 24 };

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
GOJO_EXPORT void gojo_host_retain(uint64_t object_id);
GOJO_EXPORT void gojo_host_release(uint64_t object_id);
#ifdef __cplusplus
}
#endif
