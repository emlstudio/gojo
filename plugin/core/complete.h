#pragma once
#include <map>
#include <string>
#include <unordered_map>
#include <vector>

// Suggests how to go on in a Mojo script. It reads code loosely, because code that is being
// typed is rarely valid, and suggests nothing where it can't tell.

struct Suggestion {
    enum Kind { Class, Function, Variable, Member, Constant, Word } kind;
    std::string name;
    std::string insert;
};

struct Member {
    enum Kind { Field, Method, Constant } kind;
    std::string name;
    std::string type;                      // of the field, or what the method returns
    std::string parameters;                // as written, without self
    std::vector<std::string> type_names;   // T in cast[T: Handle]
    bool is_static = false;
};

struct TypeInfo {
    std::vector<std::string> type_names;  // T in List[T]
    std::vector<std::string> bases;
    std::vector<Member> members;
    bool is_trait = false;
};

struct Api {
    std::unordered_map<std::string, TypeInfo> types;
    std::vector<Member> functions;
    std::map<std::string, std::vector<std::string>> modules;  // names in std.math and so on; functions end in (
};

// Adds what some code declares: godot/*.mojo, plugin/std_api.txt or a script.
void read_api(Api &api, const std::string &code);

struct Completion {
    std::vector<Suggestion> suggestions;
    std::string hint;                        // the call around the cursor, such as move(offset: Vector2)
    size_t argument = 0, argument_end = 0;   // which part of the hint is being typed
};

// `cursor` is a place in `code`, in bytes.
Completion complete(const Api &api, const std::string &code, size_t cursor);
