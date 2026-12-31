// Writes a script library's description to a file. It runs as its own process so
// that broken script code can't take the editor down.
#include "library.h"

#include <cstdio>
#include <fstream>

int main(int argc, char **argv) {
    if (argc != 3) {
        fprintf(stderr, "usage: gojo_describe <library> <output.json>\n");
        return 1;
    }
    std::string error;
    auto library = Library::open(argv[1], GOJO_API_HASH, error);
    if (!library) {
        fprintf(stderr, "%s\n", error.c_str());
        return 1;
    }
    std::ofstream out(argv[2], std::ios::binary);
    out << library->description();
    out.close();
    if (!out) {
        fprintf(stderr, "can't write %s\n", argv[2]);
        return 1;
    }
    return 0;
}
