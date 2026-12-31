# Calls from scripts into Godot. The plugin does the calling: scripts hold only
# instance IDs, and the plugin checks that the object still exists.
from std.ffi import external_call
from std.memory import Pointer

from .values import Vector2

comptime API_HASH: UInt64 = 1  # must equal GOJO_API_HASH in plugin/abi/gojo_abi.h

comptime Address = Optional[Pointer[NoneType, MutAnyOrigin]]  # None is null


def ptr[T: AnyType](mut value: T) -> Address:
    return Pointer(to=value).unsafe_bitcast[NoneType]().unsafe_origin_cast[MutAnyOrigin]()


def host_call(method: Int32, object_id: UInt64, args: Address, ret: Address):
    external_call["gojo_host_call", NoneType](method, object_id, args, ret)


trait Node2DMethods:
    def instance_id(self) -> UInt64:
        """Godot's instance ID; 0 is no node."""
        ...

    def set_position(self, position: Vector2):
        var p = position
        var args: Array[Address, 1] = [ptr(p)]
        host_call(0, self.instance_id(), ptr(args), None)

    def get_position(self) -> Vector2:
        var ret = Vector2()
        host_call(1, self.instance_id(), None, ptr(ret))
        return ret

    def free(self):
        """Frees the node at the end of the frame, like queue_free, because a script
        of its own may still be running."""
        host_call(2, self.instance_id(), None, None)


struct Node2D(Defaultable, ImplicitlyCopyable, Movable, Node2DMethods):
    var id: UInt64

    def __init__(out self):
        self.id = 0

    def instance_id(self) -> UInt64:
        return self.id


struct Sprite2D(Defaultable, ImplicitlyCopyable, Movable, Node2DMethods):
    var id: UInt64

    def __init__(out self):
        self.id = 0

    def instance_id(self) -> UInt64:
        return self.id
