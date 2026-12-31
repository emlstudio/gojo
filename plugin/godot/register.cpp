#include "builder.h"
#include "editor_plugin.h"
#include "highlighter.h"
#include "host.h"
#include "language.h"
#include "resource_format.h"
#include "script.h"

#include <godot_cpp/classes/editor_plugin_registration.hpp>
#include <godot_cpp/classes/engine.hpp>
#include <godot_cpp/classes/resource_loader.hpp>
#include <godot_cpp/classes/resource_saver.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/godot.hpp>

using namespace godot;
using namespace gojo;

static GojoLanguage *language = nullptr;
static Ref<GojoLoader> loader;
static Ref<GojoSaver> saver;

static void initialize(ModuleInitializationLevel level) {
    if (level == MODULE_INITIALIZATION_LEVEL_EDITOR) {
        GDREGISTER_CLASS(GojoHighlighter);
        GDREGISTER_INTERNAL_CLASS(GojoExportPlugin);
        GDREGISTER_CLASS(GojoEditorPlugin);
        EditorPlugins::add_by_type<GojoEditorPlugin>();
    }
    if (level != MODULE_INITIALIZATION_LEVEL_SCENE) {
        return;
    }
    GDREGISTER_CLASS(GojoBuilder);
    GDREGISTER_CLASS(GojoLanguage);
    GDREGISTER_CLASS(GojoScript);
    GDREGISTER_CLASS(GojoLoader);
    GDREGISTER_CLASS(GojoSaver);
    ScriptHost::create();
    language = memnew(GojoLanguage);
    Engine::get_singleton()->register_script_language(language);
    loader.instantiate();
    ResourceLoader::get_singleton()->add_resource_format_loader(loader);
    saver.instantiate();
    ResourceSaver::get_singleton()->add_resource_format_saver(saver);
}

static void terminate(ModuleInitializationLevel level) {
    if (level != MODULE_INITIALIZATION_LEVEL_SCENE) {
        return;
    }
    ResourceSaver::get_singleton()->remove_resource_format_saver(saver);
    saver.unref();
    ResourceLoader::get_singleton()->remove_resource_format_loader(loader);
    loader.unref();
    Engine::get_singleton()->unregister_script_language(language);
    memdelete(language);
    language = nullptr;
    ScriptHost::destroy();
}

extern "C" GDExtensionBool GDE_EXPORT gojo_plugin_init(GDExtensionInterfaceGetProcAddress get_proc_address, GDExtensionClassLibraryPtr library, GDExtensionInitialization *initialization) {
    GDExtensionBinding::InitObject init(get_proc_address, library, initialization);
    init.register_initializer(initialize);
    init.register_terminator(terminate);
    init.set_minimum_library_initialization_level(MODULE_INITIALIZATION_LEVEL_SCENE);
    return init.init();
}
