#include "complete.h"
#include "doctest.h"

#include <algorithm>
#include <chrono>
#include <fstream>
#include <sstream>

static const Api &api() {
    static const Api made = [] {
        Api a;
        for (const char *path : { "godot/generated/classes.mojo", "godot/values.mojo", "godot/variant.mojo", "godot/host.mojo", "godot/script.mojo", "godot/functions.mojo", "godot/generated/functions.mojo", "godot/signal.mojo", "plugin/std_api.txt" }) {
            std::ostringstream text;
            text << std::ifstream(path).rdbuf();
            read_api(a, text.str());
        }
        return a;
    }();
    return made;
}

// The | is the cursor.
static Completion at(std::string code) {
    size_t cursor = code.find('|');
    return complete(api(), code.erase(cursor, 1), cursor);
}

static const Suggestion *find(const Completion &c, const std::string &name) {
    auto s = std::find_if(c.suggestions.begin(), c.suggestions.end(), [&](const Suggestion &x) { return x.name == name; });
    return s == c.suggestions.end() ? nullptr : &*s;
}

static std::string insert_of(const Completion &c, const std::string &name) {
    const Suggestion *s = find(c, name);
    return s ? s->insert : "(not suggested)";
}

static bool has(const Completion &c, const std::string &name) { return find(c, name) != nullptr; }

static Completion in_script(const std::string &line) {
    return at("from std.math import sin\nfrom godot import *\n\nLIMIT: Int = 3\n\ndef helper(a: Int) -> Vector2:\n    return Vector2(a, a)\n\n"
              "struct Player(Script):\n    \"\"\"def fake(self): not code.\"\"\"\n    var node: Sprite2D\n    var speed: Float64\n    var names: List[String]\n    var _time: Float64\n\n"
              "    def __init__(out self):\n        self.node = Sprite2D()\n        self.speed = 5\n        self.names = []\n        self._time = 0\n\n"
              "    def jump(mut self, height: Float64) -> Bool:\n        return True\n\n"
              "    def process(mut self, delta: Float64):\n        var place = self.node.get_position()\n        for name in self.names:\n            pass\n        " + line + "\n");
}

TEST_CASE("a script's own fields and methods") {
    Completion c = in_script("self.|");
    CHECK(has(c, "node"));
    CHECK(has(c, "_time"));
    CHECK(has(c, "jump"));
    CHECK(!has(c, "fake"));
    CHECK(!has(c, "__init__"));
    CHECK(insert_of(c, "jump") == "jump(");
    CHECK(insert_of(c, "speed") == "speed");
    CHECK(has(in_script("self.sp|"), "speed"));
}

TEST_CASE("Godot's classes") {
    Completion c = in_script("self.node.|");
    CHECK(has(c, "set_texture"));
    CHECK(has(c, "set_position"));  // from Node2D
    CHECK(has(c, "get_parent"));    // from Node
    CHECK(has(c, "is_valid"));      // from Handle
    CHECK(!has(c, "class_name"));   // static
    CHECK(insert_of(c, "get_position") == "get_position()");  // it takes nothing
    CHECK(has(in_script("self.node.get_texture().|"), "get_width"));
    CHECK(has(in_script("self.node.get_position().|"), "x"));
    CHECK(has(in_script("self.node.get_node_or_null(\"a.b\").|"), "get_parent"));
    CHECK(has(in_script("self.node.get_parent().cast[Node2D]().value().|"), "set_position"));
    CHECK(has(in_script("Sprite2D.|"), "new"));
    CHECK(!has(in_script("Sprite2D.|"), "set_texture"));
    CHECK(has(in_script("Side.|"), "SIDE_LEFT"));
}

TEST_CASE("the types of names are worked out") {
    CHECK(has(in_script("place.|"), "x"));
    CHECK(has(in_script("name.|"), "split"));
    CHECK(has(in_script("helper(1).|"), "y"));
    CHECK(has(in_script("var a = Node2D.new()\n        a.|"), "set_position"));
    CHECK(has(in_script("var a = self.node.get_position() * 2\n        a.|"), "x"));
    CHECK(has(in_script("var a: Timer = x\n        a.|"), "start"));
    CHECK(has(in_script("self.names.|"), "append"));
    CHECK(has(in_script("self.names[0].|"), "split"));
    CHECK(has(in_script("\"text\".|"), "split"));
    CHECK(in_script("unknown.|").suggestions.empty());
    CHECK(in_script("1.|").suggestions.empty());
}

TEST_CASE("names") {
    Completion c = in_script("s|");
    CHECK(has(c, "self"));
    CHECK(has(c, "sin"));
    CHECK(insert_of(c, "sin") == "sin(");
    CHECK(has(c, "struct"));
    CHECK(!has(c, "delta"));  // has no s
    CHECK(has(in_script("de|"), "delta"));
    CHECK(has(in_script("pl|"), "place"));
    CHECK(has(in_script("LI|"), "LIMIT"));
    CHECK(has(in_script("hel|"), "helper"));
    CHECK(has(in_script("Spr|"), "Sprite2D"));
    CHECK(has(in_script("Li|"), "List"));
    CHECK(!has(in_script("Spr|"), "Sprite2DMethods"));
    CHECK(has(in_script("var a: Tim|"), "Timer"));
}

TEST_CASE("imports") {
    CHECK(has(at("from std.math import s|"), "sin"));
    CHECK(has(at("from std.math import cos, |"), "sin"));
    CHECK(insert_of(at("from std.math import |"), "sin") == "sin");
    CHECK(has(at("from std.|"), "math"));
    CHECK(has(at("from |"), "godot"));
    CHECK(has(at("from godot import Sp|"), "Sprite2D"));
}

TEST_CASE("the calls Gojo makes") {
    Completion c = at("from godot import *\nstruct A(Script):\n\tvar node: Node\n\tdef |\n");
    REQUIRE(has(c, "process"));
    CHECK(insert_of(c, "process") == "process(mut self, delta: Float64):");
    CHECK(insert_of(c, "physics_process") == "physics_process(mut self, delta: Float64):");
    CHECK(insert_of(c, "unhandled_input") == "unhandled_input(mut self, event: InputEvent):");
    CHECK(insert_of(c, "notification") == "notification(mut self, what: Int):");
    CHECK(!has(c, "draw"));
    c = at("from godot import *\nstruct A(Script):\n\tvar node: Button\n\tdef |\n");
    CHECK(insert_of(c, "draw") == "draw(mut self):");
    CHECK(insert_of(c, "toggled") == "toggled(mut self, toggled_on: Bool):");
    CHECK(insert_of(c, "can_drop_data") == "can_drop_data(mut self, at_position: Vector2, data: Variant) -> Bool:");
    CHECK(!has(at("struct A(Script):\n    def ready(mut self):\n        pass\n    def |\n"), "ready"));
}

TEST_CASE("printing to Godot's Output panel") {
    CHECK(insert_of(in_script("Godot.|"), "print") == "print(");
}

TEST_CASE("Godot's functions, arrays and dictionaries") {
    CHECK(insert_of(in_script("Godot.|"), "randf_range") == "randf_range(");
    CHECK(insert_of(in_script("Godot.|"), "randi") == "randi()");
    CHECK(in_script("Godot.randf_range(|").hint.find("randf_range(from_: Float64, to: Float64)") != std::string::npos);
    CHECK(has(in_script("self.node.get_children()[0].|"), "get_parent"));
    CHECK(has(in_script("self.node.get_children().|"), "append"));
    CHECK(has(in_script("for kid in self.node.get_children():\n            kid.|"), "get_parent"));
    CHECK(has(in_script("var d = Dictionary()\n        d.|"), "keys"));
    CHECK(has(in_script("var d = Dictionary()\n        d[\"a\"].|"), "type_name"));
    CHECK(has(in_script("var d = Dictionary()\n        d.get[String](\"a\").value().|"), "split"));
    CHECK(has(in_script("var d = Dictionary()\n        d.keys()[0].|"), "is_null"));
    CHECK(!has(in_script("var d = Dictionary()\n        d.|"), "_store"));
}

static std::string argument(const Completion &c) { return c.hint.substr(c.argument, c.argument_end - c.argument); }

TEST_CASE("signals") {
    std::string start = "from godot import *\nstruct A(Script):\n    var node: Node2D\n    var hit: Signal[Int, Vector2]\n    def go(self):\n        self.";
    Completion c = at(start + "hit.|\n");
    CHECK(insert_of(c, "emit") == "emit(");
    CHECK(c.suggestions.size() == 1);
    c = at(start + "hit.emit(1, |\n");
    CHECK(c.hint == "emit(Int, Vector2)");
    CHECK(argument(c) == "Vector2");
    CHECK(insert_of(at(start + "node.con|\n"), "connect") == "connect(");
}

TEST_CASE("other scripts") {
    Api with = api();
    read_nodes(with, "struct OldNode(NodeMethods):\n    var id: UInt64\n");
    read_nodes(with, "from godot import *\n\n\nstruct BallNode(Area2DMethods):\n    var _gojo_id: UInt64\n\n    def __getattr__(self, name: type_of(\"home\")) -> Vector2:\n        return x\n\n    def __setattr__(self, name: type_of(\"home\"), value: Vector2):\n        x\n\n    def serve(self, side: Int):\n        pass\n");
    auto at = [&](std::string code) {
        size_t cursor = code.find('|');
        return complete(with, code.erase(cursor, 1), cursor);
    };
    CHECK(has(at("from game.nodes import |"), "BallNode"));
    CHECK(!has(at("from game.nodes import |"), "OldNode"));
    CHECK(has(at("from |"), "game"));
    CHECK(has(at("from game.|"), "nodes"));
    std::string start = "from godot import *\nfrom game.nodes import BallNode\nstruct A(Script):\n    var node: Node2D\n    var ball: BallNode\n    def go(self):\n        ";
    CHECK(insert_of(at(start + "self.ball.|\n"), "serve") == "serve(");
    CHECK(insert_of(at(start + "self.ball.ho|\n"), "home") == "home");
    CHECK(has(at(start + "self.ball.home.norm|\n"), "normalized"));
    CHECK(!has(at(start + "self.ball.|\n"), "__getattr__"));
    CHECK(has(at(start + "self.ball.set_pos|\n"), "set_position"));
    CHECK(at(start + "self.ball.serve(|\n").hint == "serve(side: Int)");
    CHECK(has(at(start + "Ball|\n"), "BallNode"));
    CHECK(!has(at("from godot import *\nstruct A(Script):\n    var node: Node2D\n    def go(self):\n        Ball|\n"), "BallNode"));
}

TEST_CASE("nothing in comments, strings and new names") {
    CHECK(in_script("# self.|").suggestions.empty());
    CHECK(in_script("var a = \"self.|\"").suggestions.empty());
    CHECK(in_script("var a = \"self.|").suggestions.empty());
    CHECK(in_script("var pl|").suggestions.empty());
    CHECK(at("struct S|").suggestions.empty());
}

TEST_CASE("the call around the cursor") {
    Completion c = in_script("self.node.set_position(|)");
    CHECK(c.hint == "set_position(position: Vector2)");
    CHECK(argument(c) == "position: Vector2");
    CHECK(argument(in_script("Vector2(1, sin(2), |")) == "");
    CHECK(in_script("Vector2(1, |").hint == "Vector2(x: Real, y: Real)");
    CHECK(argument(in_script("Vector2(sin(1), |")) == "y: Real");
    CHECK(in_script("self.jump(|").hint == "jump(height: Float64) -> Bool");
    CHECK(in_script("self.node.set_texture(|").hint == "set_texture(texture: Texture2D)");
    CHECK(in_script("self.|").hint == "");
}

TEST_CASE("half-written code is no problem") {
    const std::string code = "from godot import *\nstruct A(Script):\n    var node: Sprite2D\n    def process(mut self, d: Float64):\n        var x = self.node.get_position()[(\"a\", 'b\n        x.y.(]\n";
    for (size_t i = 0; i <= code.size(); i++) {
        complete(api(), code.substr(0, i), i);
        complete(api(), code, i);
    }
    CHECK(at("|").hint == "");
    CHECK(complete(api(), "x", 99).suggestions.empty());
    in_script("var a = a\n        a.|");  // refers to itself
}

TEST_CASE("it is quick enough to run on every key") {
    api();
    auto start = std::chrono::steady_clock::now();
    for (int i = 0; i < 20; i++) {
        in_script("self.node.get_texture().|");
        in_script("S|");
    }
    double ms = std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - start).count() / 40;
    MESSAGE("a request takes ", ms, " ms");
    CHECK(ms < 10);
}

TEST_CASE("a tool script is offered the methods Godot calls, too") {
    std::string code = "struct Grid(ToolScript):\n    var node: Node2D\n\n    def ";
    Completion found = complete(Api{}, code, code.size());
    CHECK(std::any_of(found.suggestions.begin(), found.suggestions.end(), [](const Suggestion &s) { return s.name == "draw"; }));
}

TEST_CASE("the project's own modules") {
    Api with = api();
    std::vector<std::pair<std::string, std::string>> files = {
        { "scripts/lib/math.mojo", "from godot import *\n\ncomptime MOST = 3\n\ndef doubled(n: Int) -> Int:\n    return n\n\nstruct Pace[T: A]:\n    var length: Float64\n    def twice(self, by: Int) -> Stride:\n        pass\n\nstruct Stride:\n    var steps: Int\n\ndef _inner():\n    pass\n" },
        { "scripts/old.mojo", "def gone():\n    pass\n" }, { "top.mojo", "struct Top:\n    var size: Int\n" } };
    read_project(with, files);
    files.erase(files.begin() + 1);
    read_project(with, files);
    auto at = [&](std::string code) {
        size_t cursor = code.find('|');
        return complete(with, code.erase(cursor, 1), cursor, "scripts/player.mojo");
    };
    CHECK(has(at("from game.|"), "scripts"));
    CHECK(has(at("from game.|"), "nodes"));
    CHECK(has(at("from game.|"), "top"));
    CHECK(has(at("from game.scripts.|"), "lib"));
    CHECK(!has(at("from game.scripts.|"), "old"));
    CHECK(has(at("from game.scripts.lib.ma|"), "math"));
    CHECK(has(at("from .|"), "lib"));
    CHECK(has(at("from .lib.|"), "math"));
    CHECK(has(at("from ..|"), "top"));
    for (std::string module : { "game.scripts.lib.math", ".lib.math", "..scripts.lib.math" }) {
        CHECK(has(at("from " + module + " import |"), "Pace"));
        CHECK(insert_of(at("from " + module + " import Pace, dou|"), "doubled") == "doubled");
        CHECK(has(at("from " + module + " import |"), "MOST"));
        CHECK(!has(at("from " + module + " import |"), "_inner"));
        std::string start = "from " + module + " import Pace, doubled\nstruct A(Script):\n    var node: Node2D\n    var pace: Pace[Int]\n    def go(self):\n        ";
        CHECK(has(at(start + "self.pace.|\n"), "length"));
        CHECK(insert_of(at(start + "self.pace.|\n"), "twice") == "twice(");
        CHECK(has(at(start + "self.pace.twice(1).|\n"), "steps"));
        CHECK(at(start + "self.pace.twice(|\n").hint == "twice(by: Int) -> Stride");
        CHECK(at(start + "doubled(|\n").hint == "doubled(n: Int) -> Int");
        CHECK(insert_of(at(start + "dou|\n"), "doubled") == "doubled(");
        CHECK(has(at(start + "Pa|\n"), "Pace"));
        CHECK(!has(at(start + "Str|\n"), "Stride"));
    }
    std::string rest = "\n\ndef go():\n    ";
    CHECK(has(at("from ..top import Top as Big" + rest + "var b = Big()\n    b.|\n"), "size"));
    CHECK(at("from .lib.math import *" + rest + "doubled(|\n").hint == "doubled(n: Int) -> Int");
    CHECK(has(at("from .lib.math import *" + rest + "Pa|\n"), "Pace"));
    CHECK(!has(at("import std.math" + rest + "dou|\n"), "doubled"));
    CHECK(!has(at("import std.math" + rest + "To|\n"), "Top"));
}

TEST_CASE("vector methods") {
    CHECK(has(in_script("var way = Vector2(1, 2)\n        way.norm|"), "normalized"));
    CHECK(has(in_script("var way = Vector2(1, 2)\n        way.normalized().dist|"), "distance_to"));
    CHECK(has(in_script("Vector2.|"), "UP"));
    CHECK(has(in_script("Vector3.FOR|"), "FORWARD"));
}

TEST_CASE("the methods of a file, for the list beside it") {
    std::string code = "def helper(a: Int):\n    pass\n\n\nstruct Pace:\n    var x: Int\n\n    def twice(self):\n        pass\n\n\n"
                       "struct Hero(Script):\n    var node: Node\n\n    def __init__(out self):\n        pass\n\n    def ready(\n        mut self):\n        def inner():\n            pass\n\n    @staticmethod\n    def last():\n        pass\n";
    CHECK(methods_in(code) == std::vector<std::string>{ "helper:1", "Pace.twice:8", "__init__:15", "ready:18", "last:24" });
    CHECK(methods_in("").empty());
}
