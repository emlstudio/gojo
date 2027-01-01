#include "trim.h"

#include <cctype>
#include <map>
#include <string_view>
#include <vector>

template <typename F>
static void each_name(std::string_view code, F f) {
    size_t i = 0;
    while (i < code.size()) {
        if (isalpha((unsigned char)code[i]) || code[i] == '_') {
            size_t start = i;
            while (i < code.size() && (isalnum((unsigned char)code[i]) || code[i] == '_')) {
                i++;
            }
            f(code.substr(start, i - start));
        } else {
            // A digit starts a number, whose letters aren't a name.
            bool number = isdigit((unsigned char)code[i]);
            i++;
            while (number && i < code.size() && (isalnum((unsigned char)code[i]) || code[i] == '_')) {
                i++;
            }
        }
    }
}

static std::vector<std::string_view> split(std::string_view text, std::string_view separator) {
    std::vector<std::string_view> parts;
    size_t start = 0;
    for (size_t end; (end = text.find(separator, start)) != std::string_view::npos; start = end + separator.size()) {
        parts.push_back(text.substr(start, end - start));
    }
    parts.push_back(text.substr(start));
    return parts;
}

static std::string_view first_name_after(std::string_view text, std::string_view word) {
    size_t at = text.find(word);
    std::string_view found;
    if (at != std::string_view::npos) {
        each_name(text.substr(at + word.size(), 200), [&](std::string_view name) { found = found.empty() ? name : found; });
    }
    return found;
}

std::set<std::string> names_in(const std::string &code) {
    std::set<std::string> names;
    each_name(code, [&](std::string_view name) { names.emplace(name); });
    return names;
}

ClassList::ClassList(std::string classes) : text(std::move(classes)) {
    for (size_t at = text.find("\n\n\n"); at != std::string::npos; at = text.find("\n\n\n", at + 1)) {
        std::string_view start = std::string_view(text).substr(at + 3, 200);
        if (start.substr(0, 7) == "struct ") {
            names.emplace(first_name_after(start, "struct "));
        } else if (start.substr(0, 6) == "trait ") {
            traits.emplace(first_name_after(start, "trait "), at + 3);
        }
    }
}

bool ClassList::counts(const std::string &class_name) const {
    size_t start = text.find("\n\n\nstruct " + class_name + "(");
    return start != std::string::npos && text.find("taken: UInt64", start) < text.find("\n\n\n", start + 3);
}

bool ClassList::has_method(const std::string &class_name, const std::string &method) const {
    static const std::set<std::string> handle = { "instance_id", "from_id", "class_name", "is_valid", "free", "cast", "connect", "disconnect" };
    if (handle.count(method)) {
        return true;
    }
    auto trait = traits.find(class_name + "Methods");
    while (trait != traits.end()) {
        std::string_view block = std::string_view(text).substr(trait->second);
        block = block.substr(0, block.find("\n\n\n"));
        for (const char *end : { "(", "[" }) {
            if (block.find("    def " + method + end) != std::string_view::npos) {
                return true;
            }
        }
        trait = traits.find(std::string(first_name_after(block, "(")));
    }
    return false;
}

// tools/gen_api.py separates top-level blocks with two empty lines, and methods with one.
std::string trim_api(const std::string &classes, const std::set<std::string> &names) {
    std::vector<std::string_view> blocks = split(classes, "\n\n\n");
    std::map<std::string_view, std::string_view> by_name;
    for (size_t i = 1; i < blocks.size(); i++) {
        by_name[first_name_after(blocks[i], blocks[i].substr(0, 5) == "trait" ? "trait " : "struct ")] = blocks[i];
    }
    std::map<std::string_view, std::string> kept;
    std::vector<std::string_view> wanted;
    for (const std::string &name : names) {
        if (auto block = by_name.find(name); block != by_name.end()) {
            wanted.push_back(block->first);
        }
    }
    while (!wanted.empty()) {
        std::string_view name = wanted.back();
        wanted.pop_back();
        if (kept.count(name)) {
            continue;
        }
        std::vector<std::string_view> parts = split(by_name[name], "\n\n");
        bool whole = parts[0].find("    var id: UInt64") != std::string_view::npos;  // a handle's own few methods
        std::string text(parts[0]);
        for (size_t i = 1; i < parts.size(); i++) {
            if (whole || names.count(std::string(first_name_after(parts[i], "def ")))) {
                text += "\n\n";
                text += parts[i];
            }
        }
        if (text.back() == ':') {
            text += "\n    pass";
        }
        const std::string &stored = kept[name] = std::move(text);
        each_name(stored, [&](std::string_view word) {
            if (auto block = by_name.find(word); block != by_name.end() && !kept.count(word)) {
                wanted.push_back(block->first);
            }
        });
    }
    std::string out(blocks[0]);
    for (auto &[name, text] : kept) {
        out += "\n\n\n" + text;
    }
    while (out.back() == '\n') {
        out.pop_back();
    }
    return out + "\n";
}
