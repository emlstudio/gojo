#include "breakpoints.h"
#include "build.h"
#include "doctest.h"

static const std::string END = "\nfrom godot.breakpoints import running as gojo_running\n";

TEST_CASE("each statement says where it is, on its own line") {
    std::string text = "struct A(Script):\n    var x: Int\n\n    def go(mut self, n: Int):\n        \"\"\"What.\"\"\"\n        self.x = 1\n        self.add(\n            2)\n\n        self.x = 3\n";
    std::string wanted = "struct A(Script):\n    var x: Int\n\n    def go(mut self, n: Int):\n        \"\"\"What.\"\"\"\n"
                         "        with gojo_running(\"a.mojo\", \"go\", self) as gojo_here:\n"
                         "            gojo_here.stop[\"n\"](6, n); self.x = 1\n            gojo_here.stop[\"n\"](7, n); self.add(\n                2)\n"
                         "            gojo_here.stop[\"n\"](10, n); self.x = 3\n";  // the empty line made room for the `with`
    CHECK(with_breakpoints("a.mojo", text) == wanted + END);
}

TEST_CASE("blocks get a line before them, and else none") {
    std::string text = "def f(n: Int):\n\tif n > 1:\n\t\tprint(1)\n\telif n > 2:\n\t\tprint(2)\n\telse:\n\t\tpass\n\t# more\n\tfor i in range(n):\n\t\tprint(i)\n";
    std::string wanted = "def f(n: Int):\n\twith gojo_running(\"a.mojo\", \"f\") as gojo_here:\n\t\tgojo_here.stop[\"n\"](2, n)\n\t\tif n > 1:\n\t\t\tgojo_here.stop[\"n\"](3, n); print(1)\n\t\telif n > 2:\n\t\t\tgojo_here.stop[\"n\"](5, n); print(2)\n"
                         "\t\telse:\n\t\t\tgojo_here.stop[\"n\"](7, n); pass\n\t\tgojo_here.stop[\"n\"](9, n)\n\t\tfor i in range(n):\n\t\t\tgojo_here.stop[\"n,i\"](10, n, i); print(i)\n";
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

// The variables that each stop passes on, one line each.
static std::string variables(const std::string &text) {
    std::string code = with_breakpoints("a.mojo", text), out;
    for (size_t at = 0; (at = code.find("gojo_here.stop", at)) != std::string::npos;) {
        at += 14;
        size_t end = code[at] == '[' ? code.find(']', at) : at;
        out += (end > at ? code.substr(at + 2, end - at - 3) : "") + "\n";
    }
    return out;
}

TEST_CASE("stops know the variables that have a value there") {
    CHECK(variables("def f[T: A](a: Int, mut b: List[Int], var c: D[E, F] = g(1, 2), *d: Int, e: Int = 3):\n    x = a == b\n    var y: Int\n    y = 2\n    a += 1\n    b[0] = 1\n    pass\n") ==
            "a,b,c,e\na,b,c,e,x\na,b,c,e,x\na,b,c,e,x,y\na,b,c,e,x,y\na,b,c,e,x,y\n");
    CHECK(variables("def f(out self, out r: Int):\n    r = 1\n    pass\n") == "\nr\n");
    CHECK(variables("def f():\n    if c:\n        x = 1\n        pass\n    else:\n        pass\n    var x, y = g()\n    pass\n") == "\n\nx\n\n\nx,y\n");
    CHECK(variables("def f():\n    for i, ref v in g():\n        pass\n    with h() as w, k() as z:\n        pass\n    try:\n        pass\n    except e:\n        pass\n    pass\n") ==
            "\ni,v\n\nw,z\n\n\ne\n\n");
    CHECK(variables("def f():\n    ref r = a[0]\n    comptime n = 1\n    _ = g()\n    pass\n") == "\n\n\n\n");
}

TEST_CASE("stops leave out variables that were given away") {
    CHECK(variables("def f(a: A, b: B):\n    g(a^)\n    pass\n    a = A()\n    pass\n") == "a,b\nb\nb\nb,a\n");
    CHECK(variables("def f(a: A, b: B):\n    x = (a^ if b else A())\n    pass\n") == "a,b\nb,x\n");
    CHECK(variables("def f(a: Int, b: Int):\n    x = a ^ b\n    pass\n") == "a,b\na,b,x\n");
    CHECK(variables("def f(a: A, b: B):\n    while b:\n        pass\n        if c:\n            g(a.x^)\n            break\n    pass\n") == "b\nb\nb\nb\nb\nb\n");
}
