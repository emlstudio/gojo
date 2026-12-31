// Script libraries call into the plugin. Outside Godot there is nothing to call.
#include "gojo_abi.h"

void gojo_host_call(int32_t, uint64_t, const void *const *, void *) {}
void gojo_host_text_free(const char *) {}
const char *gojo_host_text_copy(const char *, int32_t) { return nullptr; }
void gojo_host_print(const GojoValue *) {}
uint64_t gojo_host_new(const GojoValue *) { return 0; }
void gojo_host_free(uint64_t) {}
uint8_t gojo_host_is_valid(uint64_t) { return 0; }
uint8_t gojo_host_is_class(uint64_t, const GojoValue *) { return 0; }
void gojo_host_retain(uint64_t) {}
void gojo_host_release(uint64_t) {}
void gojo_host_connect(uint64_t, const GojoValue *, const GojoValue *, uint8_t) {}
void gojo_host_emit(uint64_t, const GojoValue *, const GojoValue *, int32_t) {}
void gojo_host_call_script(uint64_t, const GojoValue *, const GojoValue *, int32_t, GojoValue *) {}
