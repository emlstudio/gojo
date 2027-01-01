#include "doctest.h"
#include "library.h"
#include "system.h"

#include <cstring>
#include <string>

// Built from tests/fixtures by tests/run.sh. Field order: node, speed, title, _time.
static const char *V1 = "build/fixtures/player_v1/.godot/gojo/build/game_1" LIBRARY_ENDING;
static const char *V2 = "build/fixtures/player_v2/.godot/gojo/build/game_1" LIBRARY_ENDING;
enum { SPEED = 1, TITLE = 2, TIME = 3 };

static Library open_ok(const char *path) {
    std::string error;
    auto library = Library::open(path, GOJO_API_HASH, error);
    REQUIRE_MESSAGE(library.has_value(), error);
    return std::move(*library);
}

static double get_float(const Library &l, void *instance, int field) {
    GojoValue v{};
    REQUIRE(l.get(0, instance, field, &v) == 1);
    REQUIRE(v.type == GOJO_FLOAT);
    return v.f;
}

static uint8_t process(const Library &l, void *instance, double delta) {
    GojoValue v{};
    v.type = GOJO_FLOAT;
    v.f = delta;
    return l.call(0, instance, 0, &v, 1, nullptr);
}

static GojoValue text(const char *s) {
    GojoValue v{};
    v.type = GOJO_STRING;
    v.length = int32_t(strlen(s));
    v.s = s;
    return v;
}

TEST_CASE("describe lists supported fields with their defaults") {
    Library l = open_ok(V1);
    CHECK(l.description() ==
          R"({"api": ")" + std::to_string(GOJO_API_HASH) + R"(", "scripts": [{"path": "scripts/player.mojo", "name": "Player", "base": "Node2D", "fields": [)"
          R"({"index": 1, "name": "speed", "type": "Float64", "default": 5.0, "hidden": false}, )"
          R"({"index": 2, "name": "title", "type": "String", "default": "gull", "hidden": false}, )"
          R"({"index": 3, "name": "_time", "type": "Float64", "default": 0.0, "hidden": true}], )"
          R"("methods": [{"name": "process", "types": ["Float64"], "returns": "", "line": 16, "callback": true}], "signals": []}]})");
}

TEST_CASE("set fields are used by process") {
    Library l = open_ok(V1);
    void *p = l.create(0, 42);
    GojoValue speed{};
    speed.type = GOJO_FLOAT;
    speed.f = 2.0;
    CHECK(l.set(0, p, SPEED, &speed) == 1);
    CHECK(process(l, p, 0.5) == 1);
    CHECK(get_float(l, p, TIME) == 1.0);
    l.destroy(0, p);
}

TEST_CASE("strings keep their UTF-8 bytes") {
    Library l = open_ok(V1);
    void *p = l.create(0, 42);
    GojoValue in = text("été 🌊");
    CHECK(l.set(0, p, TITLE, &in) == 1);
    GojoValue out{};
    REQUIRE(l.get(0, p, TITLE, &out) == 1);
    CHECK(std::string(out.s, out.length) == "été 🌊");
    l.destroy(0, p);
}

TEST_CASE("a value of the wrong type is refused") {
    Library l = open_ok(V1);
    void *p = l.create(0, 42);
    GojoValue in = text("fast");
    CHECK(l.set(0, p, SPEED, &in) == 0);
    CHECK(get_float(l, p, SPEED) == 5.0);
    l.destroy(0, p);
}

TEST_CASE("the node field and unknown fields are not values") {
    Library l = open_ok(V1);
    void *p = l.create(0, 42);
    GojoValue out{};
    CHECK(l.get(0, p, 0, &out) == 0);
    CHECK(l.get(0, p, 99, &out) == 0);
    l.destroy(0, p);
}

TEST_CASE("a call that fits no method does nothing") {
    Library l = open_ok(V1);
    void *p = l.create(0, 42);
    GojoValue v{};
    CHECK(l.call(0, p, 0, &v, 0, nullptr) == 0);
    CHECK(l.call(0, p, 7, &v, 1, nullptr) == 0);
    CHECK(get_float(l, p, TIME) == 0.0);
    l.destroy(0, p);
}

TEST_CASE("libraries can be swapped 200 times") {
    Library current = open_ok(V1);
    for (int i = 0; i < 200; i++) {
        bool second = i % 2;
        Library next = open_ok(second ? V2 : V1);
        current = std::move(next);
        void *p = current.create(0, 42);
        process(current, p, 1.0);
        CHECK(get_float(current, p, TIME) == (second ? 500.0 : 5.0));
        current.destroy(0, p);
    }
}

TEST_CASE("a library for another API version is refused") {
    std::string error;
    CHECK_FALSE(Library::open(V1, GOJO_API_HASH + 1, error).has_value());
    CHECK(error.find("built for a different version of Gojo") != std::string::npos);
}

TEST_CASE("a missing library gives a reason") {
    std::string error;
    CHECK_FALSE(Library::open("build/fixtures/none.dylib", GOJO_API_HASH, error).has_value());
    CHECK(error.find("none.dylib") != std::string::npos);
}
