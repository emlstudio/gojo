# What a script's arguments, results and fields go through between the script and the plugin.
from std.ffi import external_call
from std.memory import Pointer

from .host import *


def at[T: AnyType](address: Address) -> Pointer[T, MutAnyOrigin]:
    return address.value().unsafe_bitcast[T]()


def arg[T: GodotValue](args: Address, i: Int) -> T:
    """An argument of a call to a script's method. The entry file knows its type."""
    return T._load(at[Text](args).unsafe_offset(i)[])


def give[T: GodotValue](ret: Address, value: T):
    """Passes on what a script's method returned, which the plugin owns from here on."""
    if ret:
        var out = value._store()
        if out.type == TYPE_STRING:
            out.bits = external_call["gojo_host_text_copy", UInt64](out.bits, out.length)
        elif out.type == TYPE_OBJECT:
            retain(out.bits)
        at[Text](ret)[] = out
        _ = Pointer(to=value)  # keeps the value alive until here


# Fields, whose types are only known to be GodotValues here. Others do nothing.
def field_type[F: AnyType]() -> Int32:
    """What a field's type is as a GojoValue, or 0 if fields of that type aren't supported."""
    comptime if conforms_to(F, GodotValue):
        comptime type = F._godot_type()
        return type if type <= TYPE_VECTOR2 or type == TYPE_OBJECT else BOX
    return 0


def field_type_name[F: AnyType]() -> String:
    comptime if conforms_to(F, GodotValue):
        return F._type_name()
    return ""


def store_field[F: AnyType](field: F) -> Text:
    comptime if conforms_to(F, GodotValue):
        return field._store()
    return Text()


def field_json[F: AnyType](field: F) -> String:
    comptime if conforms_to(F, GodotValue):
        return field._json()
    return "null"


def assign[V: GodotValue](mut field: V, value: Text):
    field = V._load(value)


def load_field[F: AnyType](mut field: F, value: Text):
    comptime if conforms_to(F, GodotValue):
        assign[F](field, value)
