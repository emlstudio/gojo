#include "doctest.h"
#include "highlight.h"

// One letter under each character, and a dot for plain text and spaces.
static std::string colors(const std::u32string &line, char32_t *open = nullptr) {
    char32_t none = 0;
    std::string out(line.size(), '.');
    for (const Token &t : highlight(line, open ? *open : none)) {
        out.replace(size_t(t.start), size_t(t.length), size_t(t.length), ".KFSCNYcDTMA"[int(t.color)]);
    }
    return out;
}

TEST_CASE("a script's usual lines") {
    CHECK(colors(U"from std.math import sin") == "KKKK....YMMMM.KKKKKK....");
    CHECK(colors(U"struct Player(Script):  # hi") == "KKKKKK.TTTTTTYTTTTTTYY..CCCC");
    CHECK(colors(U"    var speed: Float64") == "....KKK......Y.TTTTTTT");
    CHECK(colors(U"    def ready(mut self):") == "....KKK.DDDDDYKKK.KKKKYY");
    CHECK(colors(U"        if self.a >= 1.5e-3:") == "........FF.KKKKYM.YY.NNNNNNY");
    CHECK(colors(U"        self.node.move(x)") == "........KKKKYMMMMYccccY.Y");
    CHECK(colors(U"@fieldwise_init") == "AAAAAAAAAAAAAAA");
}

TEST_CASE("strings") {
    CHECK(colors(U"a = \"x \\\" # y\" # z") == "..Y.SSSSSSSSSS.CCC");
    CHECK(colors(U"'don' + r\"\\d\"") == "SSSSS.Y.SSSSS");
    CHECK(colors(U"x = \"never closed") == "..Y.SSSSSSSSSSSSS");
    CHECK(colors(U"\u00e9 = \"\u00e9\" if") == "..Y.SSS.FF");
}

TEST_CASE("a triple-quoted string runs on until it is closed") {
    char32_t open = 0;
    CHECK(colors(U"x = \"\"\"one", &open) == "..Y.SSSSSS");
    CHECK(open == U'"');
    CHECK(colors(U"if ''' it's", &open) == "SSSSSSSSSSS");
    CHECK(colors(U"", &open) == "");
    CHECK(colors(U"end\"\"\" if", &open) == "SSSSSS.FF");
    CHECK(open == 0);
    CHECK(colors(U"\"\"\"all\"\"\" if", &open) == "SSSSSSSSS.FF");
    CHECK(open == 0);
}
