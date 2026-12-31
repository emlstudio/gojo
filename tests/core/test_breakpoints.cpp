#include "breakpoints.h"
#include "build.h"
#include "doctest.h"

static const std::string END = "\nfrom godot.breakpoints import running as gojo_running\n";

TEST_CASE("each statement says where it is, on its own line") {
    std::string text = "struct A(Script):\n    var x: Int\n\n    def go(mut self, n: Int):\n        \"\"\"What.\"\"\"\n        self.x = 1\n        self.add(\n            2)\n\n        self.x = 3\n";
    std::string wanted = "struct A(Script):\n    var x: Int\n\n    def go(mut self, n: Int):\n        \"\"\"What.\"\"\"\n"
                         "        with gojo_running(\"a.mojo\", \"go\", self) as gojo_here:\n"
                         "            gojo_here.stop(6); self.x = 1\n            gojo_here.stop(7); self.add(\n                2)\n"
                         "            gojo_here.stop(10); self.x = 3\n";  // the empty line made room for the `with`
    CHECK(with_breakpoints("a.mojo", text) == wanted + END);
}

TEST_CASE("blocks get a line before them, and else none") {
    std::string text = "def f(n: Int):\n\tif n > 1:\n\t\tprint(1)\n\telif n > 2:\n\t\tprint(2)\n\telse:\n\t\tpass\n\t# more\n\tfor i in range(n):\n\t\tprint(i)\n";
    std::string wanted = "def f(n: Int):\n\twith gojo_running(\"a.mojo\", \"f\") as gojo_here:\n\t\tgojo_here.stop(2)\n\t\tif n > 1:\n\t\t\tgojo_here.stop(3); print(1)\n\t\telif n > 2:\n\t\t\tgojo_here.stop(5); print(2)\n"
                         "\t\telse:\n\t\t\tgojo_here.stop(7); pass\n\t\tgojo_here.stop(9)\n\t\tfor i in range(n):\n\t\t\tgojo_here.stop(10); print(i)\n";
    CHECK(with_breakpoints("a.mojo", text) == wanted + END);
}

TEST_CASE("what can't stop stays as it is") {
    for (std::string text : { "trait T:\n    def a(self):\n        ...\n", "def f(): pass\n", "var text = \"\"\"\ndef f():\n    pass\n\"\"\"\n",
                 "@always_inline(\"builtin\")\ndef f() -> Int:\n    return 1\n", "" }) {
        CHECK(with_breakpoints("a.mojo", text) == text + END);
    }
}

TEST_CASE("text, inner functions and self in methods that can stop") {
    std::string text = "struct B:\n    def __init__(out self):\n        self.a = \"\"\"x\n  y # z\n\"\"\"\n        def inner():\n            print(1)\n        inner()\n";
    std::string wanted = "struct B:\n    def __init__(out self):\n        with gojo_running(\"a.mojo\", \"__init__\") as gojo_here:\n            gojo_here.stop(3); self.a = \"\"\"x\n  y # z\n\"\"\"\n"
                         "            gojo_here.stop(6)\n            def inner():\n                print(1)\n            gojo_here.stop(8); inner()\n";
    CHECK(with_breakpoints("a.mojo", text) == wanted + END);
}
