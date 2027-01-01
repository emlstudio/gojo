#include "export_plugin.h"

#include "build.h"
#include "host.h"

#include <godot_cpp/classes/dir_access.hpp>
#include <godot_cpp/classes/file_access.hpp>
#include <godot_cpp/classes/os.hpp>
#include <godot_cpp/classes/project_settings.hpp>

using namespace godot;

namespace gojo {

static const char *ADDON = "res://addons/gojo/";

static String global_path(const String &path) { return ProjectSettings::get_singleton()->globalize_path(path); }

// Runs one of Xcode's command line tools. What it printed goes into `output`.
static bool run(const String &tool, const PackedStringArray &arguments, String &output) {
    Array lines;
    bool ok = OS::get_singleton()->execute("/usr/bin/" + tool, arguments, lines, true) == 0;
    output = lines.is_empty() ? String() : String(lines[0]);
    return ok;
}

// The libraries that one names as @rpath/..., and the folders it looks for them in.
static bool read_library(const String &file, PackedStringArray &needs, PackedStringArray &folders, String &output) {
    if (!run("otool", { "-l", file }, output)) {
        return false;
    }
    String command;
    for (const String &raw : output.split("\n")) {
        String line = raw.strip_edges();
        if (line.begins_with("cmd ")) {
            command = line.substr(4);
        } else if (command == "LC_LOAD_DYLIB" && line.begins_with("name @rpath/")) {
            needs.push_back(line.get_slice(" (offset", 0).trim_prefix("name @rpath/"));
        } else if (command == "LC_RPATH" && line.begins_with("path ")) {
            folders.push_back(line.get_slice(" (offset", 0).trim_prefix("path "));
        }
    }
    return true;
}

String GojoExportPlugin::prepare(const String &folder) {
    String library = ScriptHost::current_file();
    String mojo_libraries = String::utf8(GojoBuilder::find_mojo().c_str()).get_base_dir().path_join("../lib");
    if (Ref<DirAccess> old = DirAccess::open(folder); old.is_valid()) {
        for (const String &file : old->get_files()) {
            old->remove(file);
        }
    }
    DirAccess::make_dir_recursive_absolute(folder);
    if (library.is_empty() || DirAccess::copy_absolute(library, folder.path_join("game.dylib")) != OK) {
        return "can't copy the compiled scripts";
    }
    String output;
    PackedStringArray files = { "game.dylib" };
    for (int64_t i = 0; i < files.size(); i++) {  // which grows as libraries name others
        String file = folder.path_join(files[i]);
        PackedStringArray needs, folders;
        if (!read_library(file, needs, folders, output)) {
            return "otool failed: " + output;
        }
        for (const String &needed : needs) {
            if (files.has(needed)) {
                continue;
            }
            if (DirAccess::copy_absolute(mojo_libraries.path_join(needed), folder.path_join(needed)) != OK) {
                return vformat("can't find %s, which the scripts need, in %s", needed, mojo_libraries);
            }
            files.push_back(needed);
        }
        // They all go in one folder, so that is the only place to look: not where Mojo is on this computer.
        PackedStringArray change;
        for (const String &old : folders) {
            if (old != "@loader_path") {
                change.append_array({ "-delete_rpath", old });
            }
        }
        if (!folders.has("@loader_path")) {
            change.append_array({ "-add_rpath", "@loader_path" });
        }
        change.append_array({ "-id", "@rpath/" + files[i], file });
        if (!run("install_name_tool", change, output)) {
            return "install_name_tool failed: " + output;
        }
        if (!run("codesign", { "--force", "--sign", "-", file }, output)) {
            return "codesign failed: " + output;
        }
    }
    return "";
}

// Godot has no way for a plugin to stop an export, but it fails when a file to copy isn't there. For
// macOS that has to be a plugin file: Godot 4.7 forgets about a shared object that it couldn't copy.
void GojoExportPlugin::stop(const String &problem) {
    get_export_platform()->add_message(EditorExportPlatform::EXPORT_MESSAGE_ERROR, "Gojo", problem);
    String missing = "res://.godot/gojo/export/stopped";
    if (get_export_platform()->get_os_name() == "macOS") {
        add_macos_plugin_file(missing);
    } else {
        add_shared_object(missing, {}, "");
    }
}

void GojoExportPlugin::_export_begin(const PackedStringArray &features, bool, const String &, uint32_t) {
    if (list_sources(global_path("res://").utf8().get_data()).empty()) {
        return;
    }
    if (!features.has("macos")) {
        stop("Gojo can only export for macOS on Apple Silicon");
        return;
    }
    if (!features.has("arm64")) {
        stop("Gojo can only export for Apple Silicon: set Architecture to universal");
        return;
    }
    if (!builder->build_to_export()) {
        stop("The scripts don't build, so the game can't be exported");
        return;
    }
    String folder = global_path("res://.godot/gojo/export");
    if (String problem = prepare(folder); !problem.is_empty()) {
        stop("Gojo can't export the scripts: " + problem);
        return;
    }
    for (const String &file : DirAccess::get_files_at(folder)) {
        add_shared_object(folder.path_join(file), {}, "");
    }
    for (const char *file : { "GOJO_LICENSE.txt", "MAX_LICENSE.txt", "Third-Party-Notices.txt" }) {
        add_shared_object(String(ADDON) + "licenses/" + file, {}, "Contents/Resources/licenses");
    }
    add_file("res://.gojo/game.json", FileAccess::get_file_as_bytes(ScriptHost::current_file().get_basename() + ".json"), false);
}

// Scenes refer to the scripts, so those have to be there, but not what is in them.
void GojoExportPlugin::_export_file(const String &path, const String &, const PackedStringArray &) {
    if (path.get_extension() != "mojo" && !(path.begins_with(ADDON) && path.get_extension() != "gdextension")) {
        return;
    }
    skip();
    if (!path.begins_with(ADDON)) {
        add_file(path, PackedByteArray(), false);
    }
}

}  // namespace gojo
