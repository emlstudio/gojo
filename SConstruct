#!/usr/bin/env python
import os

core_env = Environment(
    ENV=os.environ,
    CXX="clang++",
    CXXFLAGS=["-std=c++17", "-O1", "-g", "-Wall"],
    CPPPATH=["plugin/abi", "plugin/core", "plugin/generated", "thirdparty"],
)


def objects(env, sources, folder):
    return [env.Object("build/obj/{}/{}".format(folder, os.path.basename(str(f))[:-4]), f) for f in sources]


core = objects(core_env, Glob("plugin/core/*.cpp"), "core")
stubs = core_env.Object("build/obj/describe/host_stubs", "plugin/describe/host_stubs.cpp")
# The tests stop at any wrong use of memory, which in the plugin would crash the editor.
checked_env = core_env.Clone()
checked_env.Append(CXXFLAGS=["-fsanitize=address,undefined", "-fno-sanitize-recover=undefined"], LINKFLAGS=["-fsanitize=address,undefined"])
core_tests = checked_env.Program("build/core_tests", objects(checked_env, Glob("plugin/core/*.cpp"), "checked") +
                                 objects(checked_env, Glob("tests/core/*.cpp") + ["plugin/describe/host_stubs.cpp"], "tests"))
tool = core_env.Program("build/gojo_build", core + [core_env.Object("build/obj/tool/main", "plugin/tool/main.cpp")])
describe = core_env.Program("build/gojo_describe", core + stubs + [core_env.Object("build/obj/describe/main", "plugin/describe/main.cpp")])

ARGUMENTS.setdefault("custom_api_file", File("extension_api.json").abspath)
ARGUMENTS.setdefault("arch", "arm64")
env = SConscript("godot-cpp/SConstruct").Clone()
env.Append(CPPPATH=["plugin/abi", "plugin/core", "plugin/generated", "plugin/godot"], CXXFLAGS=["-fexceptions"])
sources = [env.SharedObject("build/obj/plugin/" + os.path.basename(str(f))[:-4], f) for f in Glob("plugin/core/*.cpp") + Glob("plugin/godot/*.cpp")]
addon = "build/addon"
library = env.SharedLibrary(addon + "/bin/libgojo.dylib", sources)
installed = [
    env.Install(addon, ["plugin/gojo.gdextension", "plugin/mojo.svg"]),
    env.Install(addon + "/bin", describe),
    env.Install(addon + "/mojo", "plugin/std_api.txt"),
    env.Install(addon + "/mojo/godot", Glob("godot/*.mojo")),
    env.Install(addon + "/mojo/godot/generated", Glob("godot/generated/*.mojo")),
]
Default(core_tests, describe, tool, library, installed)
for project in ["example", "pong"]:
    folder = project + "/addons/gojo"
    env.Alias(project, [env.Install(folder, ["plugin/gojo.gdextension", "plugin/mojo.svg"]),
                        env.Install(folder + "/bin", [library, describe]),
                        env.Install(folder + "/mojo", "plugin/std_api.txt"),
                        env.Install(folder + "/mojo/godot", Glob("godot/*.mojo")),
                        env.Install(folder + "/mojo/godot/generated", Glob("godot/generated/*.mojo"))])
