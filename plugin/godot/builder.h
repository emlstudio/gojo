#pragma once
#include "build.h"

#include <godot_cpp/classes/ref_counted.hpp>

#include <future>
#include <map>

namespace gojo {

// Builds the project's scripts when they change, without blocking the editor.
class GojoBuilder : public godot::RefCounted {
    GDCLASS(GojoBuilder, godot::RefCounted)

public:
    // Call often: notices changed files, starts a build, and picks up its result.
    void poll();
    // Where the compiler is, or would be.
    static std::string find_mojo();
    // Makes sure the files as they are now have been built. True if that worked.
    bool build_and_wait() { return build_now(breakpoints); }
    // The same, but never for breakpoints. The next poll goes back to those.
    bool build_to_export() { return build_now(false); }
    // Whether scripts have to be able to stop at breakpoints, which makes them slower.
    void set_breakpoints(bool needed) { breakpoints = needed; }
    // The same, but only if a script changed after the newest build, or there is none.
    void catch_up();
    bool is_building() const { return running.valid(); }
    const std::vector<Diagnostic> &errors() const { return last.errors; }
    godot::Array get_errors() const;  // dictionaries with path, line, column and message

protected:
    static void _bind_methods();

private:
    using Files = std::map<std::string, std::pair<int64_t, uint64_t>>;  // path to change time and size

    Files scan() const;
    bool build_now(bool for_breakpoints);
    void start(const Files &files, bool for_breakpoints);
    void finish();
    void report() const;

    std::future<BuildResult> running;
    Files built;             // what the last or running build was made from
    std::string built_with;  // and the compiler it used, as in find_compiler
    bool built_for_breakpoints = false;
    bool breakpoints = false;
    BuildResult last;
    bool any_build = false;
    uint64_t next_scan = 0;  // milliseconds
    bool waiting_for_missing = false;
};

}  // namespace gojo
