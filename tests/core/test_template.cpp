#include "doctest.h"
#include "stage.h"

TEST_CASE("a new script starts from a template that is a valid script") {
    std::string text = script_template("Player", "Sprite2D");
    CHECK(text ==
          "from godot import *\n\n\nstruct Player(Script):\n    var node: Sprite2D\n\n    def __init__(out self):\n        self.node = Sprite2D()\n\n"
          "    def ready(mut self):\n        pass\n\n    def process(mut self, delta: Float64):\n        pass\n");
    Stage s = make_stage({ { "player.mojo", text } });
    CHECK(s.errors.empty());
    CHECK(s.files["entry.mojo"].find("import Player as Script0") != std::string::npos);
}
