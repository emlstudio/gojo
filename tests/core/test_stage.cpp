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
                           "game/actors/sea/enemy.mojo", "game/nodes.mojo", "game/scripts/__init__.mojo", "game/scripts/player.mojo", "game/util.mojo" });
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
    for (const char *bad : { "my-player.mojo", "sea level/a.mojo", "2d.mojo", "struct.mojo", "global.mojo" }) {
        Stage s = make_stage({ { bad, PLAYER }, { "scripts/player.mojo", PLAYER } });
        REQUIRE(s.errors.size() == 1);
        CHECK(s.errors[0].path == bad);
        CHECK(s.errors[0].message == "file and folder names must be valid Mojo names");
        CHECK(s.usable);
        CHECK(s.files.count("game/scripts/player.mojo") == 1);
        CHECK(s.files["entry.mojo"].find("Script1") == std::string::npos);
    }
}

static std::vector<ScriptMethod> methods_of(const std::string &body, std::vector<Diagnostic> &warnings) {
    static const std::set<std::string> classes = { "Area2D", "Node2D", "Timer" };
    return script_methods("from godot import *\n\nstruct A(Script):\n    var node: Node2D\n\n" + body, "A", classes, warnings);
}

TEST_CASE("a script's methods are read with their types") {
    std::vector<Diagnostic> warnings;
    auto found = methods_of("    def on_hit(mut self, area: Area2D, power: Float64):\n        pass\n\n"
                            "    def far(\n        self,\n        a: Int,\n        b: String = \"x, y\",\n    ) -> Vector2:\n        return Vector2()\n", warnings);
    REQUIRE(found.size() == 2);
    CHECK(found[0].name == "on_hit");
    CHECK(found[0].types == std::vector<std::string>{ "Area2D", "Float64" });
    CHECK(found[0].returns == "");
    CHECK(found[0].line == 6);
    CHECK(found[1].name == "far");
    CHECK(found[1].types == std::vector<std::string>{ "Int", "String" });
    CHECK(found[1].returns == "Vector2");
    CHECK(found[1].line == 9);
    CHECK(warnings.empty());
}

TEST_CASE("methods nothing outside could call are left out") {
    std::vector<Diagnostic> warnings;
    auto found = methods_of("    def __init__(out self):\n        self.node = Node2D()\n\n    @staticmethod\n    def make() -> Int:\n        return 1\n\n"
                            "    def _own(self):\n        pass\n\n    def any[T: Writable](self, a: T):\n        pass\n\n"
                            "    def many(self, a: Dict[Int, Int]):\n        pass\n\n    def gives(self) -> Set[Int]:\n        return {}\n\n"
                            "    def swap(self, mut a: Int):\n        pass\n\n    def risky(self) raises:\n        pass\n", warnings);
    CHECK(found.empty());
    CHECK(warnings.empty());
}

TEST_CASE("a handler that can't be called gets a warning") {
    std::vector<Diagnostic> warnings;
    CHECK(methods_of("    def on_hit(mut self, all: Dict[Int, Int]):\n        pass\n\n    def on_out(mut self) raises:\n        pass\n", warnings).empty());
    REQUIRE(warnings.size() == 2);
    CHECK(warnings[0].message == "on_hit can't be called by a signal, because Gojo can't pass a Dict[Int, Int]");
    CHECK(warnings[0].line == 6);
    CHECK(warnings[0].warning);
    CHECK(warnings[1].message == "on_out can't be called by a signal, because it raises");
}

TEST_CASE("a callback with the wrong arguments gets a warning") {
    std::vector<Diagnostic> warnings;
    CHECK(methods_of("    def process(mut self):\n        pass\n", warnings).empty());
    REQUIRE(warnings.size() == 1);
    CHECK(warnings[0].message == "Godot can't call this process: it has to be `def process(mut self, delta: Float64)`");
}

TEST_CASE("a type of the script's own isn't taken for Godot's") {
    std::vector<Diagnostic> warnings;
    std::string code = "struct Timer:\n    var a: Int\n\nstruct A(Script):\n    var node: Node2D\n    def wait(self, t: Timer):\n        pass\n";
    CHECK(script_methods(code, "A", { "Timer", "Node2D" }, warnings).empty());
}

TEST_CASE("the entry file calls methods by number") {
    Stage s = make_stage({ { "a.mojo", "from godot import *\nstruct A(Script):\n    var node: Node2D\n    def hit(mut self, by: Area2D, hard: Bool) -> Int:\n        return 1\n" } },
            { "Area2D", "Node2D" });
    const std::string &entry = s.files["entry.mojo"];
    CHECK(entry.find("from godot.generated.classes import Area2D\n") != std::string::npos);
    CHECK(entry.find("if method == 0 and count == 2:\n            give(ret, s.hit(arg[Area2D](args, 0), arg[Bool](args, 1)))\n") != std::string::npos);
}

TEST_CASE("a script's signals are described with their types") {
    std::string code = "from godot import *\nstruct A(Script):\n    var node: Node2D\n    var hit: Signal[Area2D, Int]\n    var over: Signal[]\n    var odd: Signal[Set[Int]]\n";
    Stage s = make_stage({ { "a.mojo", code } }, { "Area2D", "Node2D" });
    CHECK(s.files["entry.mojo"].find(R"(\"name\": \"hit\", \"types\": [\"Area2D\", \"Int\"])") != std::string::npos);
    CHECK(s.files["entry.mojo"].find(R"(\"name\": \"over\", \"types\": [])") != std::string::npos);
    REQUIRE(s.errors.size() == 1);
    CHECK(s.errors[0].message == "the signal odd can't be sent, because Gojo can't pass a Set[Int]");
    CHECK(s.errors[0].path == "a.mojo");
    CHECK(s.errors[0].line == 6);
}

static const char *BALL = "from godot import *\nstruct Ball(Script):\n    var node: Area2D\n    def serve(mut self, side: Int, name: String = \"a\", far: Float64 = SPEED):\n        pass\n"
                          "    def process(mut self, delta: Float64):\n        pass\n    def hits(self) -> Int:\n        return 1\n";

TEST_CASE("each script gets a handle that other scripts can use") {
    Stage s = make_stage({ { "ball.mojo", BALL }, { "a/main.mojo", "from godot import *\nfrom game.nodes import BallNode\nstruct Main(Script):\n    var node: Node2D\n    def give(self, to: BallNode):\n        pass\n" } },
            { "Area2D", "Node2D" });
    CHECK(s.errors.empty());
    const std::string &nodes = s.files["game/nodes.mojo"];
    CHECK(nodes.find("struct BallNode(Area2DMethods):\n") != std::string::npos);
    CHECK(nodes.find("    def serve(self, side: Int, name: String, far: Float64):\n") != std::string::npos);
    CHECK(nodes.find("    def hits(self) -> Int:\n") != std::string::npos);
    CHECK(nodes.find("def process") == std::string::npos);
    CHECK(nodes.find("struct MainNode(Node2DMethods):\n") != std::string::npos);
    CHECK(nodes.find("    def give(self, to: BallNode):\n") != std::string::npos);
    CHECK(s.files["entry.mojo"].find("from game.nodes import BallNode\n") != std::string::npos);
    CHECK(s.files["entry.mojo"].find(R"(\"name\": \"give\", \"types\": [\"Area2D\"])") != std::string::npos);
}

TEST_CASE("a method the node already has isn't added to the handle") {
    std::string classes = "# API\n\n\ntrait NodeMethods(Handle):\n\n    def get_name(self) -> String:\n        ...\n\n\ntrait Area2DMethods(NodeMethods):\n    pass\n\n\nstruct Area2D(Area2DMethods):\n    var id: UInt64\n";
    Stage s = make_stage({ { "ball.mojo", "from godot import *\nstruct Ball(Script):\n    var node: Area2D\n    def get_name(self) -> String:\n        return \"\"\n    def free(self):\n        pass\n    def hit(self):\n        pass\n" } }, ClassList(classes));
    REQUIRE(s.errors.size() == 2);
    CHECK(s.errors[0].message == "get_name is also a method of Area2D, so other scripts call that one");
    CHECK(s.errors[0].line == 4);
    CHECK(s.errors[0].warning);
    CHECK(s.files["game/nodes.mojo"].find("def get_name") == std::string::npos);
    CHECK(s.files["game/nodes.mojo"].find("def hit(self):") != std::string::npos);
}

TEST_CASE("two scripts with one name, and a file in the way of the handles") {
    Stage s = make_stage({ { "a.mojo", BALL }, { "b.mojo", BALL } }, { "Area2D" });
    REQUIRE(s.errors.size() == 1);
    CHECK(s.errors[0].path == "b.mojo");
    CHECK(s.errors[0].line == 2);
    CHECK(s.errors[0].warning);
    CHECK(s.errors[0].message == "a.mojo has a script called Ball too, so BallNode is that one");
    for (const char *path : { "nodes.mojo", "nodes/a.mojo" }) {
        s = make_stage({ { path, "" }, { "a.mojo", BALL } }, { "Area2D" });
        REQUIRE(s.errors.size() == 1);
        CHECK(s.errors[0].path == path);
        CHECK(s.errors[0].message == "Gojo needs the name `nodes` in the project's main folder, for `from game.nodes import ...`; choose another one");
        CHECK(!s.usable);
    }
}

TEST_CASE("methods can take and give any of Godot's values") {
    std::vector<Diagnostic> warnings;
    auto found = methods_of("    def a(self, c: Color, v: Variant, d: Dictionary) -> List[List[Area2D]]:\n        pass\n\n    def b(self, x: List[Odd]):\n        pass\n", warnings);
    REQUIRE(found.size() == 1);
    CHECK(found[0].types == std::vector<std::string>{ "Color", "Variant", "Dictionary" });
    CHECK(found[0].returns == "List[List[Area2D]]");
}

TEST_CASE("tool scripts get an entry file of their own") {
    const char *grid = "from godot import *\n\nstruct Grid(ToolScript):\n    var node: Node2D\n\n    def draw(mut self):\n        pass\n";
    Stage s = make_stage({ { "a/player.mojo", PLAYER }, { "grid.mojo", grid } }, { "Node2D" });
    CHECK(s.errors.empty());
    REQUIRE(s.files.count("tools_entry.mojo") == 1);
    const std::string &entry = s.files["entry.mojo"], &tools = s.files["tools_entry.mojo"];
    CHECK(entry.find("import Player as Script0\n") != std::string::npos);
    CHECK(entry.find("import Grid as Script1\n") != std::string::npos);
    CHECK(tools.find("Player") == std::string::npos);
    CHECK(tools.find("import Grid as Script0\n") != std::string::npos);
    CHECK(tools.find("s.draw()") != std::string::npos);
    CHECK(make_stage({ { "a/player.mojo", PLAYER } }, { "Node2D" }).files.count("tools_entry.mojo") == 0);
}

TEST_CASE("a script's fields are read from code that may not build") {
    auto fields = script_fields("from godot import *\n\nstruct Other:\n    var x: Int\n\nstruct A(ToolScript):\n    \"\"\"var no: Int\"\"\"\n    var node: Node2D\n"
                                "    var speed: Float64  # fast\n    var all: List[List[Label]]\n    var hit: Signal[Int]\n    var _own: Dictionary\n\n"
                                "    def ready(mut self):\n        var inside: Int = nope(\n");
    REQUIRE(fields.size() == 3);
    CHECK(fields[0].name == "speed");
    CHECK(fields[0].type == "Float64");
    CHECK(fields[1].type == "List[List[Label]]");
    CHECK(fields[2].name == "_own");
    CHECK(script_fields("struct A:\n    var x: Int\n").empty());
}

TEST_CASE("a comment after a signal isn't part of its type") {
    std::vector<Diagnostic> warnings;
    auto found = script_signals("struct A(Script):\n    var node: Node2D\n    var hit: Signal[Int]  # how hard = 1\n", "A", { "Node2D" }, warnings);
    REQUIRE(found.size() == 1);
    CHECK(found[0].types == std::vector<std::string>{ "Int" });
}
