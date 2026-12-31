#include "callbacks.h"

#include <map>

static const std::multimap<std::string, Callback> &all() {
    static const std::multimap<std::string, Callback> table = {
#include "callbacks.inc"
    };
    return table;
}

static const std::map<std::string, std::string> &parents() {
    static const std::map<std::string, std::string> table = {
#include "parents.inc"
    };
    return table;
}

std::string Callback::signature() const {
    std::string out = "def " + name + "(mut self";
    for (const std::string &parameter : parameters) {
        out += ", " + parameter;
    }
    return out + (returns.empty() ? ")" : ") -> " + returns);
}

std::vector<Callback> callbacks_of(const std::string &class_name) {
    std::vector<Callback> found;
    for (std::string name = class_name; !name.empty();) {
        auto [first, last] = all().equal_range(name);
        for (auto it = first; it != last; ++it) {
            found.push_back(it->second);
        }
        auto parent = parents().find(name);
        name = parent == parents().end() ? "" : parent->second;
    }
    return found;
}
