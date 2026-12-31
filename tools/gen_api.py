"""Writes the Godot API for Mojo from extension_api.json:

    godot/generated/classes.mojo    a handle struct and a trait of methods for each class
    godot/generated/api_hash.mojo   identifies the method table, so mismatched halves refuse to load
    plugin/generated/methods.inc    the plugin's method table; Mojo calls methods by row number
    plugin/generated/api_hash.h
"""
import hashlib
import json
import os
import re
from collections import namedtuple

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
Output = namedtuple("Output", "mojo table hash skipped methods")

# Passed as they are; the structs are in godot/values.mojo.
PLAIN = {"Vector2": 2, "Vector2i": 2, "Rect2": 4, "Rect2i": 4, "Vector3": 3, "Vector3i": 3, "Transform2D": 6, "Vector4": 4, "Vector4i": 4,
         "Plane": 4, "Quaternion": 4, "AABB": 6, "Basis": 9, "Transform3D": 12, "Projection": 16, "Color": 4, "RID": 0}
TEXT = {"String": "s", "StringName": "n", "NodePath": "h"}
KEYWORDS = set("""and as assert async await break class comptime continue def deinit del elif else except finally fn for from global if
    import in is lambda match mut not or out pass raise raises read ref return self struct trait try var where while with yield
    enum alias owned borrowed inout False True None Self""".split())
HANDLE_METHODS = {"instance_id", "from_id", "class_name", "is_valid", "free", "cast"}  # in godot/host.mojo
RENAMED = {"Script": "GodotScript"}  # Script is what Gojo's own scripts conform to


def safe_name(name):
    return name + "_" if name in KEYWORDS else name


def method_name(name):
    return name + "_" if name in HANDLE_METHODS else safe_name(name)


def type_name(name):
    return RENAMED.get(name, name)


class Generator:
    def __init__(self, api):
        self.classes = {c["name"]: c for c in api["classes"] if c["api_type"] == "core"}
        self.singletons = {s["name"] for s in api["singletons"]}
        # Classes for replacing a whole server, such as PhysicsServer3DExtension.
        self.classes = {n: c for n, c in self.classes.items() if c.get("inherits") not in self.singletons}
        self.enums = api.get("global_enums", [])
        self.rows = []
        self.skipped = 0
        self.out = []

    def kind(self, type):
        """How the plugin passes a type (see GojoMethod in plugin/godot/calls.cpp), or None if it isn't supported."""
        if type in ("bool", "int", "float") or type in PLAIN or type.startswith(("enum::", "bitfield::")):
            return "p"
        if type in TEXT:
            return TEXT[type]
        if type in self.classes and type not in self.singletons:
            return "r" if self.classes[type]["is_refcounted"] else "o"
        return None

    def default(self, value, type):
        """A default value as Mojo code, or None if the argument has to be given."""
        if value is None:
            return None
        if type == "bool":
            return value.capitalize()
        if type == "int" or type.startswith(("enum::", "bitfield::")):
            return value
        if type == "float":
            return value if re.fullmatch(r"-?[\d.]+(e-?\d+)?", value) and "." in value else value + ".0" if re.fullmatch(r"-?\d+", value) else None
        if type in TEXT:
            m = re.fullmatch(r'(?:&|NodePath\()?("[^"\\]*")\)?', value)
            return m.group(1) if m else None
        if type in ("Vector2", "Vector2i", "Vector3", "Vector3i", "Vector4", "Vector4i", "Color") and re.fullmatch(type + r"\([-\d., ]+\)", value):
            return value
        if type == "RID" and value == "RID()":
            return value
        return None

    def method(self, class_name, m, indent="    "):
        args = m.get("arguments", [])
        ret = m.get("return_value", {}).get("type")
        kinds = [self.kind(a["type"]) for a in args]
        ret_kind = self.kind(ret) if ret else "v"
        if m["is_vararg"] or None in kinds or ret_kind is None:
            self.skipped += 1
            return
        singleton = class_name in self.singletons
        static = singleton or m["is_static"]
        number = len(self.rows)
        flags = "GOJO_SINGLETON" if singleton else "GOJO_STATIC" if m["is_static"] else "0"
        self.rows.append('{{ "{}", "{}", {}, "{}", \'{}\', {} }},'.format(
            class_name, m["name"], m["hash"], "".join(kinds).replace("r", "o"), ret_kind, flags))

        generics, parameters, body, defaults = [], [], [], []
        for a in args:
            defaults.append(self.default(a.get("default_value"), a["type"]))
        for i in range(len(args) - 2, -1, -1):  # defaults only at the end
            if defaults[i + 1] is None:
                defaults[i] = None
        for i, (a, kind) in enumerate(zip(args, kinds)):
            name, type = safe_name(a["name"]), a["type"]
            if kind in "or":
                generics.append("T{}: {}Methods".format(i, type_name(type)))
                mojo_type, value = "T{}".format(i), "{}.instance_id()".format(name)
            elif kind != "p":
                mojo_type, value = "String", "Text({})".format(name)
            elif type == "bool":
                mojo_type, value = "Bool", "UInt8(1) if {} else UInt8(0)".format(name)
            elif type in PLAIN:
                mojo_type, value = type, name
            else:
                mojo_type, value = "Float64" if type == "float" else "Int", name
            default = " = " + defaults[i] if defaults[i] is not None else ""
            parameters.append("{}: {}{}".format(name, mojo_type, default))
            body.append("var _a{} = {}".format(i, value))

        result, finish = "", None
        if ret_kind in ("o", "r"):
            result = type_name(ret)
            body.append("var _ret = UInt64(0)")
            finish = "return {}({}=_ret)".format(result, "taken" if ret_kind == "r" else "borrowed")
        elif ret_kind in TEXT.values():
            result, finish = "String", "return _ret.take()"
            body.append("var _ret = Text()")
        elif ret == "bool":
            result, finish = "Bool", "return _ret != 0"
            body.append("var _ret = UInt8(0)")
        elif ret_kind == "p":
            result = ret if ret in PLAIN else "Float64" if ret == "float" else "Int"
            finish = "return _ret"
            body.append("var _ret = {}()".format(result))
        if args:
            body.append("var _args: Array[Address, {}] = [{}]".format(len(args), ", ".join("_ptr(_a{})".format(i) for i in range(len(args)))))
        body.append("_host_call({}, {}, {}, {})".format(
            number, "0" if static else "self.instance_id()", "_ptr(_args)" if args else "None", "_ptr(_ret)" if finish else "None"))
        if finish:
            body.append(finish)

        self.out.append("")
        if static:
            self.out.append(indent + "@staticmethod")
            head = parameters
        else:
            head = ["self"] + parameters
        self.out.append("{}def {}{}({}){}:".format(
            indent, method_name(m["name"]), "[{}]".format(", ".join(generics)) if generics else "", ", ".join(head), " -> " + result if result else ""))
        self.out += [indent * 2 + line for line in body]

    def constants(self, enums):
        for e in enums:
            for v in e["values"]:
                self.out.append("    comptime {}: Int = {}".format(safe_name(v["name"]), v["value"]))

    def methods(self, name):
        return [m for m in self.classes[name].get("methods", []) if not m["is_virtual"]]

    def singleton(self, name):
        self.out += ["", "", "struct {}:".format(type_name(name))]
        start = len(self.out)
        self.constants(self.classes[name].get("enums", []))
        for m in self.methods(name):
            self.method(name, m)
        if len(self.out) == start:
            self.out.append("    pass")

    def handle(self, name):
        c, mojo = self.classes[name], type_name(name)
        parent = c.get("inherits")
        self.out += ["", "", "trait {}Methods({}):".format(mojo, type_name(parent) + "Methods" if parent else "Handle")]
        start = len(self.out)
        for m in self.methods(name):
            self.method(name, m)
        if len(self.out) == start:
            self.out.append("    pass")

        self.out += ["", "", "struct {0}({0}Methods):".format(mojo), "    var id: UInt64"]
        self.constants(c.get("enums", []))
        self.out += ["", "    def __init__(out self):", "        self.id = 0"]
        self.out += ["", "    def __init__(out self, *, borrowed: UInt64):", "        self.id = borrowed"]
        if c["is_refcounted"]:
            self.out += ["        _retain(self.id)",
                         "", "    def __init__(out self, *, taken: UInt64):", "        self.id = taken",
                         "", "    def __init__(out self, *, copy: Self):", "        self.id = copy.id", "        _retain(self.id)",
                         "", "    def __deinit__(deinit self):", "        _release(self.id)"]
        self.out += ["", "    def instance_id(self) -> UInt64:", "        return self.id"]
        self.out += ["", "    @staticmethod", "    def from_id(id: UInt64) -> Self:", "        return Self(borrowed=id)"]
        self.out += ["", "    @staticmethod", "    def class_name() -> String:", '        return "{}"'.format(name)]
        if c["is_instantiable"]:
            self.out += ["", "    @staticmethod", "    def new() -> Self:",
                         '        return Self({}=_host_new("{}"))'.format("taken" if c["is_refcounted"] else "borrowed", name)]

    def generate(self):
        self.out += ["# Generated by tools/gen_api.py. Don't edit.",
                     "from godot.host import Address, Handle, Text",
                     "from godot.host import host_call as _host_call, host_new as _host_new, ptr as _ptr, release as _release, retain as _retain",
                     "from godot.values import " + ", ".join(sorted(PLAIN))]
        for e in self.enums:
            if "." not in e["name"]:
                self.out += ["", "", "struct {}:".format(e["name"])]
                self.constants([e])
        for name in sorted(self.classes):
            if name in self.singletons:
                self.singleton(name)
            else:
                self.handle(name)
        mojo = "\n".join(self.out) + "\n"
        table = "// Generated by tools/gen_api.py. Don't edit.\n" + "\n".join(self.rows) + "\n"
        number = int(hashlib.sha256(table.encode()).hexdigest()[:15], 16)
        return Output(mojo, table, number, self.skipped, len(self.rows))


def generate(api):
    return Generator(api).generate()


def write(path, text):
    path = os.path.join(ROOT, path)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    if not os.path.exists(path) or open(path).read() != text:
        open(path, "w").write(text)


def main():
    out = generate(json.load(open(os.path.join(ROOT, "extension_api.json"))))
    write("godot/generated/__init__.mojo", "")
    write("godot/generated/classes.mojo", out.mojo)
    write("godot/generated/api_hash.mojo", "# Generated by tools/gen_api.py. Don't edit.\ncomptime API_HASH: UInt64 = {}\n".format(out.hash))
    write("plugin/generated/methods.inc", out.table)
    write("plugin/generated/api_hash.h", "// Generated by tools/gen_api.py. Don't edit.\n#pragma once\n#define GOJO_API_HASH {}ull\n".format(out.hash))
    print("{} methods written, {} skipped (they use types Gojo doesn't support yet)".format(out.methods, out.skipped))


if __name__ == "__main__":
    main()
