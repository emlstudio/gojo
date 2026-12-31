#include "doctest.h"
#include "stage.h"

static const char *PLAYER = "from godot import *\n\n\nstruct Player(Script):\n    var node: Node2D\n";
static const char *ENEMY = "from godot import *\nstruct Enemy(Movable, Script):\n    var node: Node2D\n";

TEST_CASE("scripts are staged as a package with an entry file") {
    Stage s = make_stage({ { "scripts/player.mojo", PLAYER }, { "actors/sea/enemy.mojo", ENEMY }, { "util.mojo", "def f():\n    pass\n" } });
    CHECK(s.errors.empty());
    std::vector<std::string> names;
    for (auto &f : s.files) {
        names.push_back(f.first);
    }
    CHECK(names == std::vector<std::string>{ "entry.mojo", "game/__init__.mojo", "game/actors/__init__.mojo", "game/actors/sea/__init__.mojo",
                           "game/actors/sea/enemy.mojo", "game/scripts/__init__.mojo", "game/scripts/player.mojo", "game/util.mojo" });
    CHECK(s.files["game/scripts/player.mojo"] == PLAYER);
    const std::string &entry = s.files["entry.mojo"];
    CHECK(entry.find("from game.actors.sea.enemy import Enemy as Script0\n") != std::string::npos);
    CHECK(entry.find("from game.scripts.player import Player as Script1\n") != std::string::npos);
    CHECK(entry.find("util") == std::string::npos);
}

TEST_CASE("two scripts in one file are refused on the second one's line") {
    Stage s = make_stage({ { "two.mojo", std::string(PLAYER) + "\n\nstruct Other(Script):\n    var node: Node2D\n" } });
    REQUIRE(s.errors.size() == 1);
    CHECK(s.errors[0].path == "two.mojo");
    CHECK(s.errors[0].line == 8);
    CHECK(s.errors[0].message == "only one Script per file");
    CHECK_FALSE(s.usable);  // building without this script would stop its nodes in a running game
}

TEST_CASE("a script without a node field is refused on its struct's line") {
    Stage s = make_stage({ { "a.mojo", "from godot import *\nstruct A(Script):\n    var speed: Int\n" } });
    REQUIRE(s.errors.size() == 1);
    CHECK(s.errors[0].line == 2);
    CHECK(s.errors[0].message == "a Script needs a node field, such as `var node: Node2D`");
}

TEST_CASE("a script named like its own node type is refused, because Mojo can't tell them apart") {
    Stage s = make_stage({ { "label.mojo", "from godot import *\nstruct Label(Script):\n    var node: Label\n" } });
    REQUIRE(s.errors.size() == 1);
    CHECK(s.errors[0].line == 2);
    CHECK(s.errors[0].message == "a Script can't have the same name as its node's type; rename it, for example to LabelScript");
}

TEST_CASE("a folder's own __init__.mojo is kept") {
    Stage s = make_stage({ { "util/__init__.mojo", "comptime top_speed = 9\n" }, { "util/a.mojo", "" }, { "__init__.mojo", "comptime x = 1\n" } });
    CHECK(s.files["game/util/__init__.mojo"] == "comptime top_speed = 9\n");
    CHECK(s.files["game/__init__.mojo"] == "comptime x = 1\n");
}

TEST_CASE("names Mojo can't import are refused, and other scripts still staged") {
    for (const char *bad : { "my-player.mojo", "sea level/a.mojo", "2d.mojo", "struct.mojo" }) {
        Stage s = make_stage({ { bad, PLAYER }, { "scripts/player.mojo", PLAYER } });
        REQUIRE(s.errors.size() == 1);
        CHECK(s.errors[0].path == bad);
        CHECK(s.errors[0].message == "file and folder names must be valid Mojo names");
        CHECK(s.usable);
        CHECK(s.files.count("game/scripts/player.mojo") == 1);
        CHECK(s.files["entry.mojo"].find("Script1") == std::string::npos);
    }
}
