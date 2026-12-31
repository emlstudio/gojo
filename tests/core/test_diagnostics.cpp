#include "diagnostics.h"
#include "doctest.h"

TEST_CASE("compiler errors are located in the project") {
    auto d = parse_diagnostics(
            "Imported from /p/stage/entry.mojo:2:\n"
            "/p/stage/game/scripts/player.mojo:9:13: error: 'Player' value has no attribute 'speeed'\n"
            "        self.speeed += delta\n"
            "        ~~~~^\n"
            "/p/stage/game/scripts/player.mojo:3:1: note: declared here\n"
            "game/a.mojo:4:5: error: use of unknown declaration 'nope'\n"
            "mojo: error: failed to parse the provided Mojo source module\n",
            "/p/stage");
    REQUIRE(d.size() == 2);
    CHECK(d[0].path == "scripts/player.mojo");
    CHECK(d[0].line == 9);
    CHECK(d[0].column == 13);
    CHECK(d[0].message == "'Player' value has no attribute 'speeed'");
    CHECK(d[1].path == "a.mojo");
}

TEST_CASE("errors outside the project's own files keep no project path") {
    auto d = parse_diagnostics("/p/stage/entry.mojo:4:1: error: one\n/x/godot/runtime.mojo:5:1: error: two\n", "/p/stage");
    REQUIRE(d.size() == 2);
    CHECK(d[0].path == "");
    CHECK(d[0].message == "one (/p/stage/entry.mojo:4)");
    CHECK(d[1].path == "");
    CHECK(d[1].message == "two (/x/godot/runtime.mojo:5)");
}

TEST_CASE("the summary is kept only when no error has a place") {
    auto d = parse_diagnostics("mojo: error: linking failed\n", "/p/stage");
    REQUIRE(d.size() == 1);
    CHECK(d[0].path == "");
    CHECK(d[0].message == "linking failed");
}
