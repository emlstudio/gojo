#pragma once
#include "gojo_abi.h"

#include <optional>
#include <string>

// A compiled script library. It stays loaded for as long as this object lives.
struct Library {
    static std::optional<Library> open(const std::string &path, uint64_t api_hash, std::string &error);

    Library(Library &&other) noexcept;
    Library &operator=(Library &&other) noexcept;
    ~Library();

    std::string description() const;  // JSON

#define GOJO_POINTER(result, name, parameters) result(*name) parameters = nullptr;
    GOJO_LIBRARY_FUNCTIONS(GOJO_POINTER)
#undef GOJO_POINTER

private:
    Library() = default;
    void swap(Library &other) noexcept;
    void *handle = nullptr;
};
