// Script libraries call into the plugin. Outside Godot there is nothing to call.
#include "gojo_abi.h"

void gojo_host_call(int32_t, uint64_t, const void *const *, void *) {}
