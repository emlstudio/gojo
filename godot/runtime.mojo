# What a script library's entry file calls. Everything unsafe on the Mojo side is
# here: instances cross the C interface as addresses.
from std.math import isfinite, isnan
from std.memory import Layout, Pointer, alloc, dealloc
from std.reflection import reflect

from .generated.api_hash import API_HASH
from .host import Address, Text
from .script import Script
from .values import Vector2

comptime TYPE_BOOL: Int32 = 1
comptime TYPE_INT: Int32 = 2
comptime TYPE_FLOAT: Int32 = 3
comptime TYPE_STRING: Int32 = 4
comptime TYPE_VECTOR2: Int32 = 5


def value_type[F: AnyType]() -> Int32:
    """The type number of a field's type, or 0 if fields of that type aren't supported."""
    comptime name = reflect[F].name()
    comptime if name == reflect[Bool].name():
        return TYPE_BOOL
    elif name == reflect[Int].name():
        return TYPE_INT
    elif name == reflect[Float64].name():
        return TYPE_FLOAT
    elif name == reflect[String].name():
        return TYPE_STRING
    elif name == reflect[Vector2].name():
        return TYPE_VECTOR2
    else:
        return 0


def at[T: AnyType](address: Address) -> Pointer[T, MutAnyOrigin]:
    return address.value().unsafe_bitcast[T]()


def field_at[T: AnyType, F: AnyType](mut field: T) -> Pointer[F, MutAnyOrigin]:
    """A field seen as its real type F, which value_type has already checked."""
    return Pointer(to=field).unsafe_bitcast[F]().unsafe_origin_cast[MutAnyOrigin]()


def create[T: Script](owner_id: UInt64) -> Address:
    var instance = alloc(Layout[T].single()).unsafe_leak()
    instance.unsafe_write(T())
    comptime index = reflect[T].field_index["node"]()
    ref node = reflect[T].field_ref[index](instance[])
    # A node handle is only an ID.
    field_at[F=UInt64](node)[] = owner_id
    return instance.unsafe_bitcast[NoneType]().unsafe_origin_cast[MutAnyOrigin]()


def destroy[T: Script](instance: Address):
    var typed = at[T](instance)
    typed.unsafe_deinit_pointee()
    typed.unsafe_free()


def ready[T: Script](instance: Address):
    at[T](instance)[].ready()


def process[T: Script](instance: Address, delta: Float64):
    at[T](instance)[].process(delta)


def get[T: Script](instance: Address, field: Int32, out_value: Address) -> UInt8:
    ref script = at[T](instance)[]
    ref out = at[Text](out_value)[]
    comptime for i in range(reflect[T].field_count()):
        comptime type = value_type[reflect[T].field_types()[i]]()
        comptime if type != 0:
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
                else:  # Int, Float64 and Vector2 are 8 plain bytes
                    out.bits = field_at[F=UInt64](f)[]
                return 1
    return 0


def set[T: Script](instance: Address, field: Int32, in_value: Address) -> UInt8:
    ref script = at[T](instance)[]
    var value = at[Text](in_value)[]
    comptime for i in range(reflect[T].field_count()):
        comptime type = value_type[reflect[T].field_types()[i]]()
        comptime if type != 0:
            if Int(field) == i:
                if value.type != type:
                    return 0
                ref f = reflect[T].field_ref[i](script)
                comptime if type == TYPE_BOOL:
                    field_at[F=Bool](f)[] = value.bits != 0
                elif type == TYPE_STRING:
                    field_at[F=String](f)[] = value.copied()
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


def describe[T: Script](path: String) -> String:
    """One script's entry in the description JSON."""
    var script = T()
    comptime node_index = reflect[T].field_index["node"]()
    comptime name = reflect[T].base_name()
    comptime base = reflect[reflect[T].field_types()[node_index]].base_name()
    var fields = String()
    comptime for i in range(reflect[T].field_count()):
        comptime type = value_type[reflect[T].field_types()[i]]()
        comptime if type != 0:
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
            else:
                var v = field_at[F=Vector2](f)[]
                default = String("[", number(Float64(v.x)), ", ", number(Float64(v.y)), "]")
            var hidden = "true" if String(field_name).startswith("_") else "false"
            if fields.byte_length() > 0:
                fields += ", "
            fields += String('{"index": ', i, ', "name": "', field_name, '", "type": ', type)
            fields += String(', "default": ', default, ', "hidden": ', hidden, "}")
    var out = String('{"path": ', quoted(path), ', "name": "', name, '", "base": "', base)
    return out + '", "fields": [' + fields + "]}"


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
