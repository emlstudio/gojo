# What a script library's entry file calls. Everything unsafe on the Mojo side is
# here: instances cross the C interface as addresses.
from std.memory import Layout, Pointer, alloc, dealloc
from std.reflection import reflect

from .generated.api_hash import API_HASH
from .convert import *
from .host import Address, Text, quoted
from .script import Script
from .signal import attach


def create[T: Script](owner_id: UInt64) -> Address:
    var instance = alloc(Layout[T].single()).unsafe_leak()
    instance.unsafe_write(T())
    comptime index = reflect[T].field_index["node"]()
    ref node = reflect[T].field_ref[index](instance[])
    var owner = Text()
    owner.type = TYPE_OBJECT
    owner.bits = owner_id
    load_field(node, owner)
    comptime for i in range(reflect[T].field_count()):
        attach(reflect[T].field_ref[i](instance[]), owner_id, reflect[T].field_names()[i])
    return instance.unsafe_bitcast[NoneType]().unsafe_origin_cast[MutAnyOrigin]()


def destroy[T: Script](instance: Address):
    var typed = at[T](instance)
    typed.unsafe_deinit_pointee()
    typed.unsafe_free()


def get[T: Script](instance: Address, field: Int32, out_value: Address) -> UInt8:
    ref script = at[T](instance)[]
    comptime for i in range(reflect[T].field_count()):
        comptime if field_type[reflect[T].field_types()[i]]() != 0 and i != reflect[T].field_index["node"]():
            if Int(field) == i:
                at[Text](out_value)[] = store_field(reflect[T].field_ref[i](script))
                return 1
    return 0


def set[T: Script](instance: Address, field: Int32, in_value: Address) -> UInt8:
    ref script = at[T](instance)[]
    var value = at[Text](in_value)[]
    comptime for i in range(reflect[T].field_count()):
        comptime type = field_type[reflect[T].field_types()[i]]()
        comptime if type != 0 and i != reflect[T].field_index["node"]():
            if Int(field) == i:
                if value.type != type:
                    return 0
                load_field(reflect[T].field_ref[i](script), value)
                return 1
    return 0


def describe[T: Script](path: String, calls: String) -> String:
    """One script's entry in the description JSON. The build wrote `calls`, its methods and signals, which reflection can't see."""
    print("gojo: starting", path, flush=True)  # so that the build can say which script crashed
    var script = T()
    comptime node_index = reflect[T].field_index["node"]()
    comptime name = reflect[T].base_name()
    comptime base = reflect[reflect[T].field_types()[node_index]].base_name()
    var fields = String()
    comptime for i in range(reflect[T].field_count()):
        comptime F = reflect[T].field_types()[i]
        comptime if field_type[F]() != 0 and i != reflect[T].field_index["node"]():
            comptime field_name = reflect[T].field_names()[i]
            var hidden = "true" if String(field_name).startswith("_") else "false"
            if fields.byte_length() > 0:
                fields += ", "
            fields += String('{"index": ', i, ', "name": "', field_name, '", "type": "', field_type_name[F](), '"')
            fields += String(', "default": ', field_json(reflect[T].field_ref[i](script)), ', "hidden": ', hidden, "}")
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
