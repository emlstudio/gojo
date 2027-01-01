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
    bool raises = false;
    int line = 0;                          // from 1
};

struct TypeInfo {
    std::vector<std::string> type_names;  // T in List[T]
    std::vector<std::string> bases;
    std::vector<Member> members;
    bool is_trait = false;
    bool is_script = false;  // from game/nodes.mojo, which has to be imported
};

struct Api {
    std::unordered_map<std::string, TypeInfo> types;
    std::vector<Member> functions;
    std::map<std::string, std::vector<std::string>> modules;  // names in std.math and so on; functions end in (
    std::map<std::string, Api> project;  // what the project's own modules declare, such as game.scripts.player
};

// Splits at commas that aren't inside brackets or quotes.
std::vector<std::string> split_list(const std::string &text);
// The type of a parameter or field written as "name: Type = default".
std::string declared_type(const std::string &text);

// Adds what some code declares: godot/*.mojo, plugin/std_api.txt or a script.
void read_api(Api &api, const std::string &code);

// Adds the types in game/nodes.mojo, instead of those from before.
void read_nodes(Api &api, const std::string &code);

// Adds the project's files, as their paths in it and their code, instead of those from before.
void read_project(Api &api, const std::vector<std::pair<std::string, std::string>> &files);

// The functions and methods in some code as "name:line", in their order. Those of structs that aren't
// scripts are written as Struct.name.
std::vector<std::string> methods_in(const std::string &code);

struct Completion {
    std::vector<Suggestion> suggestions;
    std::string hint;                        // the call around the cursor, such as move(offset: Vector2)
    size_t argument = 0, argument_end = 0;   // which part of the hint is being typed
};

// `cursor` is a place in `code`, in bytes, and `path` says where the code is in the project.
Completion complete(const Api &api, const std::string &code, size_t cursor, const std::string &path = "");
