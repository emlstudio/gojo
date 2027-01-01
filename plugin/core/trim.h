#pragma once
#include <initializer_list>
#include <map>
#include <set>
#include <string>

// Every word in some Mojo code that could be a name.
std::set<std::string> names_in(const std::string &code);

// The classes in godot/generated/classes.mojo.
class ClassList {
public:
    ClassList() = default;
    ClassList(std::initializer_list<std::string> known) : names(known) {}  // with no methods, for tests
    explicit ClassList(std::string classes);

    std::set<std::string> names;
    // Whether objects of the class are reference counted, which its handles then do.
    bool counts(const std::string &class_name) const;
    bool has_method(const std::string &class_name, const std::string &method) const;

private:
    std::string text;
    std::map<std::string, size_t> traits;  // where each starts in the text
};

// Godot's whole API takes the compiler most of a second to load, on every build. This keeps
// the parts of godot/generated/classes.mojo that scripts using these names could need: classes
// that are named, methods that are named, and the classes those mention.
std::string trim_api(const std::string &classes, const std::set<std::string> &names);
