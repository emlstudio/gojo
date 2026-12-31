# What a script library's entry file calls. Everything unsafe on the Mojo side is
# here: instances cross the C interface as addresses.
from std.math import isfinite, isnan
from std.memory import Layout, Pointer, alloc, dealloc
from std.reflection import reflect

from .generated.api_hash import API_HASH
from .convert import *
from .host import Address, Text
from .script import Script
from .signal import attach
from .values import Vector2

def create[T: Script](owner_id: UInt64) -> Address:
    var instance = alloc(Layout[T].single()).unsafe_leak()
    instance.unsafe_write(T())
    comptime index = reflect[T].field_index["node"]()
    ref node = reflect[T].field_ref[index](instance[])
    # A node handle is only an ID.
    field_at[F=UInt64](node)[] = owner_id
    comptime for i in range(reflect[T].field_count()):
        attach(reflect[T].field_ref[i](instance[]), owner_id, reflect[T].field_names()[i])
    return instance.unsafe_bitcast[NoneType]().unsafe_origin_cast[MutAnyOrigin]()


def destroy[T: Script](instance: Address):
    var typed = at[T](instance)
    typed.unsafe_deinit_pointee()
    typed.unsafe_free()


def get[T: Script](instance: Address, field: Int32, out_value: Address) -> UInt8:
    ref script = at[T](instance)[]
    ref out = at[Text](out_value)[]
    comptime for i in range(reflect[T].field_count()):
        comptime type = value_type[reflect[T].field_types()[i]]()
        comptime if type != 0 and i != reflect[T].field_index["node"]():
            if Int(field) == i:
                ref f = reflect[T].field_ref[i](script)
                out.type = type
                out.length = 0
                out.bits = 0
                comptime if type == TYPE_BOOL:
                    out.bits = UInt64(1) if field_at[F=Bool](f)[] else UInt64(0)
                elif type == TYPE_STRING:
                    ref text = field_at[F=String](f)[]
                    out.length = Int32(text.byte_length())
                    out.bits = UInt64(Int(text.unsafe_ptr()))
                elif type == TYPE_OBJECT:
                    out = stored(f)
                else:  # Int, Float64 and Vector2 are 8 plain bytes
                    out.bits = field_at[F=UInt64](f)[]
                return 1
    return 0


def set[T: Script](instance: Address, field: Int32, in_value: Address) -> UInt8:
    ref script = at[T](instance)[]
    var value = at[Text](in_value)[]
    comptime for i in range(reflect[T].field_count()):
        comptime type = value_type[reflect[T].field_types()[i]]()
        comptime if type != 0 and i != reflect[T].field_index["node"]():
            if Int(field) == i:
                if value.type != type:
                    return 0
                ref f = reflect[T].field_ref[i](script)
                comptime if type == TYPE_BOOL:
                    field_at[F=Bool](f)[] = value.bits != 0
                elif type == TYPE_STRING:
                    field_at[F=String](f)[] = value.copied()
                elif type == TYPE_OBJECT:
                    set_handle(f, value.bits)
                else:
                    field_at[F=UInt64](f)[] = value.bits
                return 1
    return 0


def quoted(text: String) -> String:
    """The text as a JSON string."""
    var out = String('"')
    for c in text.codepoint_slices():
        if c == '"':
            out += '\\"'
        elif c == "\\":
            out += "\\\\"
        elif c == "\n":
            out += "\\n"
        elif c == "\r":
            out += "\\r"
        elif c == "\t":
            out += "\\t"
        elif c.as_bytes()[0] < 32:
            var digits = "0123456789abcdef"
            var code = Int(c.as_bytes()[0])
            out += "\\u00" + ("1" if code >= 16 else "0") + String(digits[byte=code % 16])
        else:
            out += String(c)
    return out + '"'


def number(value: Float64) -> String:
    """The number for JSON, which has no infinity: those go as text, and the plugin converts them back."""
    if isfinite(value):
        return String(value)
    return '"nan"' if isnan(value) else '"inf"' if value > 0 else '"-inf"'


def describe[T: Script](path: String, calls: String) -> String:
    """One script's entry in the description JSON. The build wrote `calls`, its methods and signals, which reflection can't see."""
    var script = T()
    comptime node_index = reflect[T].field_index["node"]()
    comptime name = reflect[T].base_name()
    comptime base = reflect[reflect[T].field_types()[node_index]].base_name()
    var fields = String()
    comptime for i in range(reflect[T].field_count()):
        comptime type = value_type[reflect[T].field_types()[i]]()
        comptime if type != 0 and i != reflect[T].field_index["node"]():
            comptime field_name = reflect[T].field_names()[i]
            ref f = reflect[T].field_ref[i](script)
            var default: String
            comptime if type == TYPE_BOOL:
                default = "true" if field_at[F=Bool](f)[] else "false"
            elif type == TYPE_INT:
                default = String(field_at[F=Int](f)[])
            elif type == TYPE_FLOAT:
                default = number(field_at[F=Float64](f)[])
            elif type == TYPE_STRING:
                default = quoted(field_at[F=String](f)[])
            elif type == TYPE_OBJECT:
                default = "null"
            else:
                var v = field_at[F=Vector2](f)[]
                default = String("[", number(Float64(v.x)), ", ", number(Float64(v.y)), "]")
            var hidden = "true" if String(field_name).startswith("_") else "false"
            if fields.byte_length() > 0:
                fields += ", "
            fields += String('{"index": ', i, ', "name": "', field_name, '", "type": ', type)
            fields += String(', "default": ', default, ', "hidden": ', hidden)
            comptime if type == TYPE_OBJECT:
                fields += String(', "class": "', handle_class[reflect[T].field_types()[i]](), '"')
            fields += "}"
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
