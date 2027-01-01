// Script libraries call into the plugin. Outside Godot there is nothing to call.
#include "gojo_abi.h"
#include "ok_hsl.h"

void gojo_host_call(int32_t, uint64_t, const void *const *, void *) {}
void gojo_host_text_free(const char *) {}
const char *gojo_host_text_copy(const char *, int32_t) { return nullptr; }
void gojo_host_print(const GojoValue *) {}
void gojo_host_ok_hsl(float *color, uint8_t to_hsl) { ok_hsl(color, to_hsl != 0); }
uint64_t gojo_host_new(const GojoValue *) { return 0; }
void gojo_host_free(uint64_t) {}
uint8_t gojo_host_is_valid(uint64_t) { return 0; }
uint8_t gojo_host_is_class(uint64_t, const GojoValue *) { return 0; }
GojoHere *gojo_host_enter(const char *, int64_t, const char *, int64_t, const void *) {
    static const uint8_t never[GOJO_MOST_LINES] = {};
    static thread_local GojoHere here;
    here.ask = never;
    return &here;
}
void gojo_host_leave(GojoHere *) {}
uint8_t gojo_host_line(GojoHere *) { return 0; }
void gojo_host_local(const char *, int64_t, int64_t, const GojoValue *) {}
void gojo_host_stop(GojoHere *) {}
void gojo_host_retain(uint64_t) {}
void gojo_host_release(uint64_t) {}
void gojo_host_connect(uint64_t, const GojoValue *, const GojoValue *, uint8_t) {}
void gojo_host_emit(uint64_t, const GojoValue *, const GojoValue *, int32_t) {}
void gojo_host_call_script(uint64_t, const GojoValue *, const GojoValue *, int32_t, GojoValue *) {}
void gojo_host_get_field(uint64_t, const GojoValue *, const GojoValue *, GojoValue *) {}
void gojo_host_set_field(uint64_t, const GojoValue *, const GojoValue *) {}
uint64_t gojo_host_box(const GojoValue *) { return 0; }
uint64_t gojo_host_box_copy(uint64_t) { return 0; }
void gojo_host_box_free(uint64_t) {}
void gojo_host_box_type(uint64_t, GojoValue *) {}
uint8_t gojo_host_unbox(uint64_t, const GojoValue *, GojoValue *) { return 0; }
uint64_t gojo_host_box_plain(int32_t, const void *) { return 0; }
void gojo_host_unbox_plain(uint64_t, int32_t, void *) {}
uint64_t gojo_host_box_list(const GojoValue *, int64_t, const void *, int64_t) { return 0; }
uint64_t gojo_host_box_packed(int32_t, int64_t, const void *, int64_t) { return 0; }
int64_t gojo_host_list_size(uint64_t) { return 0; }
void gojo_host_list_read(uint64_t, const GojoValue *, int64_t, void *, int64_t) {}
uint64_t gojo_host_dictionary_new(void) { return 0; }
uint64_t gojo_host_dictionary_get(uint64_t, uint64_t) { return 0; }
void gojo_host_dictionary_set(uint64_t, uint64_t, uint64_t) {}
uint8_t gojo_host_dictionary_has(uint64_t, uint64_t) { return 0; }
void gojo_host_dictionary_erase(uint64_t, uint64_t) {}
uint64_t gojo_host_dictionary_keys(uint64_t) { return 0; }
void gojo_host_after(double, uint64_t, const GojoValue *) {}
uint64_t gojo_host_callable(uint64_t, const GojoValue *) { return 0; }
uint64_t gojo_host_call_boxed(int32_t, uint64_t, const GojoValue *, int32_t) { return 0; }
uint64_t gojo_host_call_function(int32_t, const GojoValue *, int32_t) { return 0; }
