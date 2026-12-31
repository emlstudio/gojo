# Calls from one script to another, for the handles in game/nodes.mojo.
from std.ffi import external_call

from .convert import stored
from .host import Handle, Text, ptr, release


def call_script[*Ts: Copyable](target: UInt64, method: String, *args: *Ts) -> Text:
    """Calls a method of the script on a node. What it returns is ours, and empty if the call failed."""
    var values = Array[Text, args.__len__() + 1](fill=Text())  # an array can't be empty
    comptime for i in range(args.__len__()):
        values[i] = stored(args[i])
    var name = Text(method)
    var ret = Text()
    external_call["gojo_host_call_script", NoneType](target, ptr(name), ptr(values), Int32(args.__len__()), ptr(ret))
    # Keeps these alive until here.
    _ = method.byte_length()
    comptime for i in range(args.__len__()):
        _ = Pointer(to=args[i])
    return ret


def taken_object[T: Handle](returned: Text) -> T:
    """An object that came with a reference, which the handle takes over."""
    var object = T.from_id(returned.bits)
    release(returned.bits)
    return object^
