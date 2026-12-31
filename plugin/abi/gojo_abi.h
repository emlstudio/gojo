// The C interface between the plugin and a compiled script library.
#pragma once
#include <stdint.h>

// Type numbers match Godot's Variant types.
enum { GOJO_NIL = 0, GOJO_BOOL = 1, GOJO_INT = 2, GOJO_FLOAT = 3, GOJO_STRING = 4, GOJO_VECTOR2 = 5 };

typedef struct {
    int32_t type;
    int32_t length;  // bytes, strings only
    union {
        int64_t i;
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
#define GOJO_LIBRARY_FUNCTIONS(X) \
    X(uint64_t, api_hash, (void)) \
    X(int64_t, describe, (char *out, int64_t capacity)) \
    X(void *, create, (int32_t script, uint64_t owner_id)) \
    X(void, destroy, (int32_t script, void *instance)) \
    X(uint8_t, get, (int32_t script, void *instance, int32_t field, GojoValue *out)) \
    X(uint8_t, set, (int32_t script, void *instance, int32_t field, const GojoValue *value)) \
    X(void, ready, (int32_t script, void *instance)) \
    X(void, process, (int32_t script, void *instance, double delta))

// Must equal API_HASH in godot/host.mojo.
#define GOJO_API_HASH 1ull

// The plugin (and gojo_describe, as stubs) exports these for script libraries to call.
#ifdef __cplusplus
extern "C" {
#endif
#define GOJO_EXPORT __attribute__((visibility("default")))
// Calls method number `method` of the generated table on an object, by instance ID.
// `ret` is left alone if the object no longer exists.
GOJO_EXPORT void gojo_host_call(int32_t method, uint64_t object_id, const void *const *args, void *ret);
#ifdef __cplusplus
}
#endif
