#include "resource_format.h"

#include "script.h"

#include <godot_cpp/classes/file_access.hpp>

using namespace godot;

namespace gojo {

static PackedStringArray mojo_extension() {
    PackedStringArray list;
    list.push_back("mojo");
    return list;
}

PackedStringArray GojoLoader::_get_recognized_extensions() const { return mojo_extension(); }
bool GojoLoader::_handles_type(const StringName &type) const { return type == StringName("Script") || type == StringName("GojoScript"); }
String GojoLoader::_get_resource_type(const String &path) const { return path.get_extension() == "mojo" ? "GojoScript" : ""; }

Variant GojoLoader::_load(const String &path, const String &original_path, bool, int32_t) const {
    if (!FileAccess::file_exists(path)) {
        return ERR_FILE_NOT_FOUND;
    }
    Ref<GojoScript> script;
    script.instantiate();
    script->loaded_from = original_path.trim_prefix("res://");
    script->_set_source_code(FileAccess::get_file_as_string(path));
    return script;
}

Error GojoSaver::_save(const Ref<Resource> &resource, const String &path, uint32_t) {
    Ref<GojoScript> script = resource;
    Ref<FileAccess> file = FileAccess::open(path, FileAccess::WRITE);
    if (script.is_null() || file.is_null()) {
        return ERR_CANT_CREATE;
    }
    file->store_string(script->_get_source_code());
    script->loaded_from = path.trim_prefix("res://");
    return OK;
}

bool GojoSaver::_recognize(const Ref<Resource> &resource) const { return Object::cast_to<GojoScript>(resource.ptr()) != nullptr; }

PackedStringArray GojoSaver::_get_recognized_extensions(const Ref<Resource> &resource) const {
    return _recognize(resource) ? mojo_extension() : PackedStringArray();
}

}  // namespace gojo
