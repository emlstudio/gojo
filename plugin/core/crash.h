#pragma once
#include <string>

// Mojo ends the whole program at a mistake such as reading past the end of a list: it writes what is
// wrong and stops with a trap. These end only the call into the script library instead.
//
// Only for the main thread, and only while nothing but the library's own code would be skipped.

// Call once for each library, with the address of something in it: its traps can be caught, and what it
// writes can be read, from then on.
void watch_library(const void *inside);
void forget_library(const void *inside);

// Runs f(data), which should do nothing but call the library. False if the library trapped or called itself
// without end; `said` has what it wrote, if anything. What was running in the library is never cleaned up.
bool run_safely(void (*f)(void *), void *data, std::string &said);

// While this exists, a trap ends the program as usual. For calls from plugin code that a trap must not skip.
struct NotSafely {
    NotSafely();
    ~NotSafely();
    NotSafely(const NotSafely &) = delete;
    void *before;
};
