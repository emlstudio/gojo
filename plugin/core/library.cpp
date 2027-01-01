#include "library.h"

#include "crash.h"
#include "system.h"

#include <dlfcn.h>
#include <utility>

std::optional<Library> Library::open(const std::string &path, uint64_t expected_hash, std::string &error) {
    share_functions(reinterpret_cast<const void *>(&run_safely));  // it needs the gojo_host_ functions beside this one
    Library library;
    library.handle = dlopen(path.c_str(), RTLD_NOW | RTLD_LOCAL);
    if (!library.handle) {
        error = dlerror();
        return std::nullopt;
    }
#define GOJO_LOAD(result, name, parameters)                                                \
    library.name = reinterpret_cast<result(*) parameters>(dlsym(library.handle, "gojo_" #name)); \
    if (!library.name) {                                                                   \
        error = path + " has no gojo_" #name " function";                                  \
        return std::nullopt;                                                               \
    }
    GOJO_LIBRARY_FUNCTIONS(GOJO_LOAD)
#undef GOJO_LOAD
    if (library.api_hash() != expected_hash) {
        error = path + " was built for a different version of Gojo";
        return std::nullopt;
    }
    watch_library(reinterpret_cast<const void *>(library.api_hash));
    return library;
}

Library::Library(Library &&other) noexcept { swap(other); }

Library &Library::operator=(Library &&other) noexcept {
    Library taken(std::move(other));
    swap(taken);
    return *this;
}

Library::~Library() {
    if (handle) {
        forget_library(reinterpret_cast<const void *>(api_hash));
        dlclose(handle);
    }
}

void Library::swap(Library &other) noexcept {
    std::swap(handle, other.handle);
#define GOJO_SWAP(result, name, parameters) std::swap(name, other.name);
    GOJO_LIBRARY_FUNCTIONS(GOJO_SWAP)
#undef GOJO_SWAP
}

std::string Library::description() const {
    std::string text(size_t(describe(nullptr, 0)), '\0');
    describe(text.data(), int64_t(text.size()));
    return text;
}
