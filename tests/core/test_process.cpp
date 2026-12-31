#include "doctest.h"
#include "process.h"

TEST_CASE("a process returns its output and exit code") {
    ProcessResult r = run_process({ "/bin/sh", "-c", "pwd; echo \"$GOJO_X\" >&2; exit 3" }, "/usr", { { "GOJO_X", "a b" } }, 5.0);
    CHECK(r.code == 3);
    CHECK(r.output == "/usr\na b\n");
}

TEST_CASE("a process that takes too long is stopped") {
    ProcessResult r = run_process({ "/bin/sleep", "20" }, "/", {}, 0.2);
    CHECK(r.timed_out);
}
