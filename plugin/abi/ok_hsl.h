// Between sRGB and OK HSL, with the code Godot itself uses for it. Inside Godot and outside it, where
// the editor finds out what a script's fields start as.
#pragma once

// Rounds as Godot does, or greys get another hue, which they have only by rounding.
#pragma clang fp contract(off)
#include "../../godot-cpp/include/godot_cpp/thirdparty/misc/ok_color.h"

// Changes the first three numbers: to hue, saturation and lightness, or from them.
inline void ok_hsl(float *color, bool to_hsl) {
    if (to_hsl) {
        ok_color::HSL hsl = ok_color::srgb_to_okhsl({ color[0], color[1], color[2] });
        color[0] = hsl.h, color[1] = hsl.s, color[2] = hsl.l;
    } else {
        ok_color::RGB rgb = ok_color::okhsl_to_srgb({ color[0], color[1], color[2] });
        color[0] = rgb.r, color[1] = rgb.g, color[2] = rgb.b;
    }
}
