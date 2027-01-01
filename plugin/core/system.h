// What each system does its own way. system_macos.cpp and system_linux.cpp each have all of it.
#pragma once
#include <cstdint>
#include <string>
#include <vector>

// How the names of libraries end, and the names of the system's programs in the add-on.
#ifdef __APPLE__
#define LIBRARY_ENDING ".dylib"
#define DESCRIBE_PROGRAM "gojo_describe"
#elif defined(__x86_64__)
#define LIBRARY_ENDING ".so"
#define DESCRIBE_PROGRAM "gojo_describe.linux.x86_64"
#else
#define LIBRARY_ENDING ".so"
#define DESCRIBE_PROGRAM "gojo_describe.linux.arm64"
#endif

bool on_main_thread();
// The program a process runs, or nothing if there is no such process.
std::string program_of(int process);

// What `mojo build` needs besides, so that the library also runs on other, and older, computers of this kind.
std::vector<std::string> compiler_options();

// Lets libraries that are opened from now on call this one's functions.
void share_functions(const void *inside);

#ifdef __linux__
// Changes a library's file, so that it looks for others only in its own folder, and gives the names of those
// that aren't part of Linux. False, with an error, if it can't.
bool load_from_own_folder(const std::string &file, std::vector<std::string> &needs, std::string &error);
#endif

// --- For crash.cpp, which goes on after a trap in a library

// Where the code of the library is that the address belongs to.
bool find_code(const void *inside, uintptr_t &start, uintptr_t &end);
// Has that library call another function instead of the one it was linked with.
void replace_call(const void *inside, const char *name, void *with);
// The lowest address of the main thread's stack.
uintptr_t main_stack_start();
// In a signal handler: where the program was, and having it go on elsewhere, maybe with another stack.
uintptr_t interrupted_at(const void *context);
void go_on_at(void *context, void (*function)(), uintptr_t stack);
