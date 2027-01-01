# What one script does with another, for the handles in game/nodes.mojo.
from std.ffi import external_call

from .host import GodotValue, Text, ptr, taken


def call_script[*Ts: GodotValue](target: UInt64, method: String, *args: *Ts) -> Text:
    """Calls a method of the script on a node. What it returns is ours, and empty if the call failed."""
    var values = Array[Text, args.__len__() + 1](fill=Text())  # an array can't be empty
    comptime for i in range(args.__len__()):
        values[i] = args[i]._store()
    var name = Text(method)
    var ret = Text()
    external_call["gojo_host_call_script", NoneType](target, ptr(name), ptr(values), Int32(args.__len__()), ptr(ret))
    # Keeps these alive until here.
    _ = method.byte_length()
    comptime for i in range(args.__len__()):
        _ = Pointer(to=args[i])
    return ret


def get_field[T: GodotValue](target: UInt64, field: String) -> T:
    """A field of the script on a node, or an empty T if there is none."""
    var name = Text(field)
    var wanted = T._type_name()
    var type = Text(wanted)
    var out = Text()
    external_call["gojo_host_get_field", NoneType](target, ptr(name), ptr(type), ptr(out))
    _ = field.byte_length() + wanted.byte_length()  # keeps both alive until here
    return taken[T](out)


def set_field[T: GodotValue](target: UInt64, field: String, value: T):
    """A script that is running a method gets it when the method ends."""
    var name = Text(field)
    var stored = value._store()
    external_call["gojo_host_set_field", NoneType](target, ptr(name), ptr(stored))
    _ = field.byte_length()
    _ = Pointer(to=value)
