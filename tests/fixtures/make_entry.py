"""Writes the entry file for one hand-listed set of scripts:
make_entry.py <output> <path/to/script.mojo>:<Struct> ..."""
import sys

out, scripts = sys.argv[1], [a.split(":") for a in sys.argv[2:]]
lines = ["from godot.runtime import *"]
for i, (path, name) in enumerate(scripts):
    lines.append("from game.{} import {} as Script{}".format(path[:-5].replace("/", "."), name, i))


def function(name, params, result, call, fallback):
    lines.append('\n\n@export("gojo_{0}")\ndef gojo_{0}({1}) abi("C"){2}:'.format(name, params, result))
    for i in range(len(scripts)):
        lines.append("    if script == {}:\n        {}".format(i, call.format("Script{}".format(i))))
    lines.append("    " + fallback)


lines.append('\n\n@export("gojo_api_hash")\ndef gojo_api_hash() abi("C") -> UInt64:\n    return API_HASH')
lines.append('\n\n@export("gojo_describe")\ndef gojo_describe(out_text: Address, capacity: Int64) abi("C") -> Int64:')
lines.append("    var scripts = List[String]()")
for i, (path, name) in enumerate(scripts):
    lines.append('    scripts.append(describe[Script{}]("{}"))'.format(i, path))
lines.append("    return write_description(scripts, out_text, capacity)")
at = "script: Int32, instance: Address"
function("create", "script: Int32, owner_id: UInt64", " -> Address", "return create[{}](owner_id)", "return None")
function("destroy", at, "", "destroy[{}](instance)", "pass")
function("get", at + ", field: Int32, value: Address", " -> UInt8", "return get[{}](instance, field, value)", "return 0")
function("set", at + ", field: Int32, value: Address", " -> UInt8", "return set[{}](instance, field, value)", "return 0")
function("ready", at, "", "ready[{}](instance)", "pass")
function("process", at + ", delta: Float64", "", "process[{}](instance, delta)", "pass")
open(out, "w").write("\n".join(lines) + "\n")
