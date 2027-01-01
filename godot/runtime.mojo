# What a script library's entry file calls. Everything unsafe on the Mojo side is
# here: instances cross the C interface as addresses.
from std.memory import Layout, Pointer, alloc, dealloc
from std.reflection import reflect

from .generated.api_hash import API_HASH
from .convert import *
from .host import Address, Handle, Text, quoted
from .script import Script
from .signal import attach


def create[T: Script](owner_id: UInt64) -> Address:
    var instance = alloc(Layout[T].single()).unsafe_leak()
    instance.unsafe_write(T())
    comptime index = reflect[T].field_index["node"]()
    ref node = reflect[T].field_ref[index](instance[])
    comptime Node = reflect[T].field_types()[index]
    comptime if conforms_to(Node, Handle):
        node = rebind_var[type_of(node)](Node._unowned(owner_id))
    comptime for i in range(reflect[T].field_count()):
        attach(reflect[T].field_ref[i](instance[]), owner_id, reflect[T].field_names()[i])
    return instance.unsafe_bitcast[NoneType]().unsafe_origin_cast[MutAnyOrigin]()


def destroy[T: Script](instance: Address):
    var typed = at[T](instance)
    typed.unsafe_deinit_pointee()
    typed.unsafe_free()


# A script's fields, and in them those of the project's own structs. A field's number is its place in the
# script, and in a struct that of the struct's field and (its own place + 1) * 1024, or * 1024 * 1024 one
# struct further in. Its name is like a path: stats/health.
def is_own[F: AnyType]() -> Bool:
    """Whether the project has declared the type."""
    return String(reflect[F].name()).startswith("game.")


def number(i: Int, inside: Int, depth: Int) -> Int:
    return i if depth == 0 else inside + (i + 1) * 1024**depth


def get_in[T: AnyType, inside: Int, depth: Int](value: T, field: Int, out_value: Address) -> Bool:
    comptime for i in range(reflect[T].field_count()):
        comptime F = reflect[T].field_types()[i]
        comptime here = number(i, inside, depth)
        comptime if depth == 0 and reflect[T].field_names()[i] == "node":
            pass
        elif field_type[F]() != 0:
            if field == here:
                at[Text](out_value)[] = store_field(reflect[T].field_ref[i](value))
                return True
        elif depth < 2 and is_own[F]():
            if get_in[F, here, depth + 1](reflect[T].field_ref[i](value), field, out_value):
                return True
    return False


def set_in[T: AnyType, inside: Int, depth: Int](mut value: T, field: Int, new: Text) -> Bool:
    comptime for i in range(reflect[T].field_count()):
        comptime F = reflect[T].field_types()[i]
        comptime here = number(i, inside, depth)
        comptime if depth == 0 and reflect[T].field_names()[i] == "node":
            pass
        elif field_type[F]() != 0:
            if field == here:
                if new.type != field_type[F]():
                    return False
                load_field(reflect[T].field_ref[i](value), new)
                return True
        elif depth < 2 and is_own[F]():
            if set_in[F, here, depth + 1](reflect[T].field_ref[i](value), field, new):
                return True
    return False


def describe_in[T: AnyType, inside: Int, depth: Int](value: T, path: String, hidden: Bool, mut fields: String):
    comptime for i in range(reflect[T].field_count()):
        comptime F = reflect[T].field_types()[i]
        comptime here = number(i, inside, depth)
        comptime field_name = reflect[T].field_names()[i]
        var hides = hidden or String(field_name).startswith("_")
        comptime if depth == 0 and field_name == "node":
            pass
        elif field_type[F]() != 0:
            if fields.byte_length() > 0:
                fields += ", "
            fields += String('{"index": ', here, ', "name": "', path, field_name, '", "type": "', field_type_name[F](), '"')
            fields += String(', "default": ', field_json(reflect[T].field_ref[i](value)), ', "hidden": ', "true" if hides else "false", "}")
        elif depth < 2 and is_own[F]():
            describe_in[F, here, depth + 1](reflect[T].field_ref[i](value), String(path, field_name, "/"), hides, fields)


def get[T: Script](instance: Address, field: Int32, out_value: Address) -> UInt8:
    return 1 if get_in[T, 0, 0](at[T](instance)[], Int(field), out_value) else 0


def set[T: Script](instance: Address, field: Int32, in_value: Address) -> UInt8:
    return 1 if set_in[T, 0, 0](at[T](instance)[], Int(field), at[Text](in_value)[]) else 0


def describe[T: Script](path: String, calls: String) -> String:
    """One script's entry in the description JSON. The build wrote `calls`, its methods and signals, which reflection can't see."""
    print("gojo: starting", path, flush=True)  # so that the build can say which script crashed
    var script = T()
    comptime node_index = reflect[T].field_index["node"]()
    comptime name = reflect[T].base_name()
    comptime base = reflect[reflect[T].field_types()[node_index]].base_name()
    var fields = String()
    describe_in[T, 0, 0](script, "", False, fields)
    var out = String('{"path": ', quoted(path), ', "name": "', name, '", "base": "', base)
    return out + '", "fields": [' + fields + "], " + calls + "}"


def write_description(scripts: List[String], out_text: Address, capacity: Int64) -> Int64:
    var text = String('{"api": "', API_HASH, '", "scripts": [')
    for i in range(len(scripts)):
        if i > 0:
            text += ", "
        text += scripts[i]
    text += "]}"
    var length = text.byte_length()
    if out_text:
        var out = at[UInt8](out_text)
        var bytes = text.as_bytes()
        for i in range(min(length, Int(capacity))):
            out.unsafe_offset(i)[] = bytes[i]
    return Int64(length)
