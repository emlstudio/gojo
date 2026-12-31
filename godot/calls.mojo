# Calls from one script to another, for the handles in game/nodes.mojo.
from std.ffi import external_call

from .host import GodotValue, Text, ptr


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
