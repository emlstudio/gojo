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

TEST_CASE("a name that another script doesn't have") {
    auto d = parse_diagnostics("game/a.mojo:22:18: error: no matching method in call to '__getattr__'\n        self.ball.serv(2)\n"
                               "game/nodes.mojo:5:9: note: candidate not viable: value passed to 'name' cannot be converted from 'StringLiteral[\"serv\"]' to 'StringLiteral[\"speed\"]'\n"
                               "game/a.mojo:23:5: error: no matching method in call to '__getattr__'\n", "/p/stage");
    REQUIRE(d.size() == 2);
    CHECK(d[0].message == "neither this node nor its script has a `serv` that other scripts can use");
    CHECK(d[0].line == 22);
    CHECK(d[1].message == "no matching method in call to '__getattr__'");
}

TEST_CASE("the summary is kept only when no error has a place") {
    auto d = parse_diagnostics("mojo: error: linking failed\n", "/p/stage");
    REQUIRE(d.size() == 1);
    CHECK(d[0].path == "");
    CHECK(d[0].message == "linking failed");
}

TEST_CASE("what Mojo says when it ends a program") {
    Diagnostic d = parse_crash("hello\nAt: /p/.godot/gojo/stage/game/scripts/a.mojo:9:26: Assert Error: index 9 is out of bounds\n");
    CHECK(d.path == "scripts/a.mojo");
    CHECK(d.line == 9);
    CHECK(d.column == 26);
    CHECK(d.message == "index 9 is out of bounds");
    d = parse_crash("At: /x/stage/game/a.mojo:1:1: Assert Error: old\nABORT: stage/game/b.mojo:19:2: mine: 1:2\n");
    CHECK(d.path == "b.mojo");
    CHECK(d.line == 19);
    CHECK(d.message == "mine: 1:2");
    d = parse_crash("ABORT: /somewhere/std/list.mojo:3:4: no\n");
    CHECK(d.path.empty());
    CHECK(d.message == "no");
    CHECK(parse_crash("hello\n").message.empty());
}
