#include "doctest.h"
#include "trim.h"

#include <fstream>
#include <sstream>

static const std::string &api() {
    static const std::string text = [] {
        std::ostringstream out;
        out << std::ifstream("godot/generated/classes.mojo").rdbuf();
        return out.str();
    }();
    return text;
}

static bool has(const std::string &text, const char *part) { return text.find(part) != std::string::npos; }

TEST_CASE("names are found in code") {
    auto names = names_in("def f(x1: Node2D):  # note\n    x1.set_position(\"A_b\")");
    CHECK(names == std::set<std::string>{ "def", "f", "x1", "Node2D", "note", "set_position", "A_b" });
}

TEST_CASE("only the classes and methods that are named are kept") {
    std::string t = trim_api(api(), { "Node2D", "set_position" });
    CHECK(has(t, "struct Node2D(Node2DMethods):"));
    CHECK(has(t, "    def set_position(self, position: Vector2):"));
    CHECK_FALSE(has(t, "def rotate("));
    CHECK_FALSE(has(t, "struct Timer("));
    CHECK(has(t, "from godot.host import"));
    CHECK(t.size() < 10000);
}

TEST_CASE("parent traits come along, and are valid when nothing in them is used") {
    std::string t = trim_api(api(), { "Node2D" });
    for (const char *trait : { "trait Node2DMethods(CanvasItemMethods):\n    pass\n", "trait CanvasItemMethods(NodeMethods):\n    pass\n",
                 "trait NodeMethods(ObjectMethods):\n    pass\n", "trait ObjectMethods(Handle):\n    pass\n" }) {
        CHECK(has(t, trait));
    }
}

TEST_CASE("types that kept methods mention come along") {
    CHECK(has(trim_api(api(), { "Node2D", "get_tree" }), "struct SceneTree(SceneTreeMethods):"));
    CHECK(has(trim_api(api(), { "Sprite2D", "set_texture" }), "trait Texture2DMethods("));
}

TEST_CASE("singletons and enums are trimmed too") {
    std::string t = trim_api(api(), { "Input", "is_key_pressed", "Key" });
    CHECK(has(t, "struct Input:"));
    CHECK(has(t, "comptime MOUSE_MODE_CAPTURED: Int = 2"));
    CHECK(has(t, "def is_key_pressed(keycode: Int) -> Bool:"));
    CHECK_FALSE(has(t, "def start_joy_vibration("));
    CHECK(has(t, "struct Key:"));
    CHECK_FALSE(has(t, "struct JoyButton:"));
}
