#ifdef __linux__
#include "system.h"

#include <dlfcn.h>
#include <elf.h>
#include <link.h>
#include <pthread.h>
#include <signal.h>
#include <sys/mman.h>
#include <sys/ucontext.h>
#include <unistd.h>

#include <cstring>
#include <filesystem>
#include <fstream>
#include <sstream>

bool on_main_thread() {
    static thread_local const bool is = gettid() == getpid();
    return is;
}

std::string program_of(int process) {
    std::error_code gone;
    return process > 0 ? std::filesystem::read_symlink("/proc/" + std::to_string(process) + "/exe", gone).string() : "";
}

// For the same processors as Godot itself: without this, an exported game may need this computer's.
// An exported game has Mojo's libraries beside this one; see also load_from_own_folder.
std::vector<std::string> compiler_options() {
#ifdef __x86_64__
    return { "--target-cpu", "x86-64-v2", "-Xlinker", "-rpath", "-Xlinker", "$ORIGIN" };
#else
    return { "--target-cpu", "generic", "-Xlinker", "-rpath", "-Xlinker", "$ORIGIN" };
#endif
}

// Godot opens the plugin so that only Godot sees its functions.
void share_functions(const void *inside) {
    Dl_info info{};
    if (dladdr(inside, &info) && info.dli_fname) {
        if (void *opened = dlopen(info.dli_fname, RTLD_NOW | RTLD_NOLOAD | RTLD_GLOBAL)) {
            dlclose(opened);  // it stays open, and shared, through Godot
        }
    }
}

bool load_from_own_folder(const std::string &file, std::vector<std::string> &needs, std::string &error) {
    std::ifstream in(file, std::ios::binary);
    std::ostringstream all;
    all << in.rdbuf();
    std::string bytes = all.str();
    error = file + " isn't a library that Gojo can read";
    // Each of these gives where something is in `bytes`, after checking that it is in there.
    auto inside = [&](uint64_t at, uint64_t size) { return at <= bytes.size() && size <= bytes.size() - at; };
    if (!inside(0, sizeof(ElfW(Ehdr))) || memcmp(bytes.data(), ELFMAG, SELFMAG) != 0 || bytes[EI_CLASS] != ELFCLASS64) {
        return false;
    }
    ElfW(Ehdr) header;
    memcpy(&header, bytes.data(), sizeof header);
    if (header.e_phentsize != sizeof(ElfW(Phdr)) || !inside(header.e_phoff, uint64_t(header.e_phnum) * sizeof(ElfW(Phdr)))) {
        return false;
    }
    std::vector<ElfW(Phdr)> parts(header.e_phnum);
    memcpy(parts.data(), bytes.data() + header.e_phoff, parts.size() * sizeof(ElfW(Phdr)));
    std::vector<ElfW(Dyn)> entries;
    for (const ElfW(Phdr) &part : parts) {
        if (part.p_type == PT_DYNAMIC && inside(part.p_offset, part.p_filesz)) {
            entries.resize(part.p_filesz / sizeof(ElfW(Dyn)));
            memcpy(entries.data(), bytes.data() + part.p_offset, entries.size() * sizeof(ElfW(Dyn)));
        }
    }
    uint64_t names = 0, size = 0;
    for (const ElfW(Dyn) &entry : entries) {
        if (entry.d_tag == DT_STRSZ) {
            size = entry.d_un.d_val;
        } else if (entry.d_tag == DT_STRTAB) {  // an address once it is loaded
            for (const ElfW(Phdr) &part : parts) {
                if (part.p_type == PT_LOAD && entry.d_un.d_ptr >= part.p_vaddr && entry.d_un.d_ptr < part.p_vaddr + part.p_filesz) {
                    names = entry.d_un.d_ptr - part.p_vaddr + part.p_offset;
                }
            }
        }
    }
    if (names == 0 || size == 0 || !inside(names, size) || bytes[names + size - 1] != 0) {
        return false;
    }
    static const std::string OWN_FOLDER = "$ORIGIN";
    bool looks_there = false;
    for (const ElfW(Dyn) &entry : entries) {
        if (entry.d_tag == DT_NULL) {
            break;
        }
        if ((entry.d_tag != DT_NEEDED && entry.d_tag != DT_RPATH && entry.d_tag != DT_RUNPATH) || entry.d_un.d_val >= size) {
            continue;
        }
        size_t at = names + entry.d_un.d_val;
        std::string text = bytes.c_str() + at;
        if (entry.d_tag == DT_NEEDED) {
            // Every Linux with a desktop has the last two of these. Mojo's are like them.
            bool of_linux = false;
            for (const char *name : { "libc.so.", "libm.so.", "libdl.so.", "libpthread.so.", "librt.so.", "ld-linux", "libstdc++.so.", "libgcc_s.so." }) {
                of_linux = of_linux || text.rfind(name, 0) == 0;
            }
            if (!of_linux) {
                needs.push_back(text);
            }
        } else if (text.size() >= OWN_FOLDER.size()) {  // it can become shorter, not longer
            bytes.replace(at, text.size(), OWN_FOLDER + std::string(text.size() - OWN_FOLDER.size(), '\0'));
            looks_there = true;
        }
    }
    if (!needs.empty() && !looks_there) {
        error = file + " can't be made to look for libraries in its own folder";
        return false;
    }
    std::ofstream out(file, std::ios::binary | std::ios::trunc);
    out << bytes;
    out.close();
    error = out ? "" : "can't write " + file;
    return bool(out);
}

struct Search {
    uintptr_t address;
    const ElfW(Dyn) *dynamic = nullptr;
    uintptr_t base = 0, start = 0, end = 0;
};

// The library that an address belongs to.
static bool find_library(const void *inside, Search &search) {
    search.address = uintptr_t(inside);
    return dl_iterate_phdr([](dl_phdr_info *info, size_t, void *data) {
        Search &search = *static_cast<Search *>(data);
        const ElfW(Phdr) *code = nullptr, *dynamic = nullptr;
        for (int i = 0; i < info->dlpi_phnum; i++) {
            const ElfW(Phdr) &part = info->dlpi_phdr[i];
            uintptr_t start = info->dlpi_addr + part.p_vaddr;
            if (part.p_type == PT_LOAD && (part.p_flags & PF_X) && search.address >= start && search.address < start + part.p_memsz) {
                code = &part;
            } else if (part.p_type == PT_DYNAMIC) {
                dynamic = &part;
            }
        }
        if (!code || !dynamic) {
            return 0;
        }
        search.base = info->dlpi_addr;
        search.start = search.base + code->p_vaddr;
        search.end = search.start + code->p_memsz;
        search.dynamic = reinterpret_cast<const ElfW(Dyn) *>(search.base + dynamic->p_vaddr);
        return 1;
    }, &search) == 1;
}

bool find_code(const void *inside, uintptr_t &start, uintptr_t &end) {
    Search found;
    if (!find_library(inside, found)) {
        return false;
    }
    start = found.start;
    end = found.end;
    return true;
}

void replace_call(const void *inside, const char *name, void *with) {
    Search found;
    if (!find_library(inside, found)) {
        return;
    }
    const ElfW(Sym) *symbols = nullptr;
    const char *names = nullptr;
    struct { uintptr_t at = 0; size_t size = 0; } tables[2];  // for functions called directly, and through a pointer
    for (const ElfW(Dyn) *entry = found.dynamic; entry->d_tag != DT_NULL; entry++) {
        switch (entry->d_tag) {  // glibc has already made these addresses whole
            case DT_SYMTAB: symbols = reinterpret_cast<const ElfW(Sym) *>(entry->d_un.d_ptr); break;
            case DT_STRTAB: names = reinterpret_cast<const char *>(entry->d_un.d_ptr); break;
            case DT_JMPREL: tables[0].at = entry->d_un.d_ptr; break;
            case DT_PLTRELSZ: tables[0].size = entry->d_un.d_val; break;
            case DT_RELA: tables[1].at = entry->d_un.d_ptr; break;
            case DT_RELASZ: tables[1].size = entry->d_un.d_val; break;
        }
    }
    if (!symbols || !names) {
        return;
    }
#ifdef __x86_64__
    const uint32_t direct = R_X86_64_JUMP_SLOT, pointer = R_X86_64_GLOB_DAT;
#else
    const uint32_t direct = R_AARCH64_JUMP_SLOT, pointer = R_AARCH64_GLOB_DAT;
#endif
    for (auto &table : tables) {
        auto *entries = reinterpret_cast<const ElfW(Rela) *>(table.at);
        for (size_t i = 0; i < table.size / sizeof(ElfW(Rela)); i++) {
            uint32_t type = ELF64_R_TYPE(entries[i].r_info);
            if ((type != direct && type != pointer) || strcmp(names + symbols[ELF64_R_SYM(entries[i].r_info)].st_name, name) != 0) {
                continue;
            }
            void **slot = reinterpret_cast<void **>(found.base + entries[i].r_offset);
            uintptr_t page = size_t(sysconf(_SC_PAGESIZE));
            // It may be read-only by now. It stays writable: others on the page may need that.
            if (mprotect(reinterpret_cast<void *>(uintptr_t(slot) & ~(page - 1)), page, PROT_READ | PROT_WRITE) == 0) {
                *slot = with;
            }
        }
    }
}

uintptr_t main_stack_start() {
    pthread_attr_t attributes;
    void *start = nullptr;
    size_t size = 0;
    if (pthread_getattr_np(pthread_self(), &attributes) == 0) {
        pthread_attr_getstack(&attributes, &start, &size);
        pthread_attr_destroy(&attributes);
    }
    return uintptr_t(start);
}

uintptr_t interrupted_at(const void *context) {
    auto &state = static_cast<const ucontext_t *>(context)->uc_mcontext;
#ifdef __x86_64__
    return uintptr_t(state.gregs[REG_RIP]);
#else
    return uintptr_t(state.pc);
#endif
}

void go_on_at(void *context, void (*function)(), uintptr_t stack) {
    auto &state = static_cast<ucontext_t *>(context)->uc_mcontext;
#ifdef __x86_64__
    // Functions expect the stack as a call leaves it, and the one that stopped may use 128 bytes past its end.
    uintptr_t now = stack ? stack : uintptr_t(state.gregs[REG_RSP]) - 128;
    state.gregs[REG_RSP] = greg_t((now & ~uintptr_t(15)) - 8);
    state.gregs[REG_RIP] = greg_t(uintptr_t(function));
#else
    if (stack) {
        state.sp = stack & ~uintptr_t(15);
    }
    state.pc = uintptr_t(function);
#endif
}
#endif
