from std.ffi import external_call

from .convert import stored
from .host import Text, ptr


trait AnySignal:
    def _attach(mut self, owner: UInt64, name: String):
        ...


struct Signal[*Ts: Copyable](AnySignal, Defaultable, ImplicitlyCopyable, Movable):
    """A signal of a script's own, with the types it sends: `var scored: Signal[Int]`."""

    var _owner: UInt64
    var _name: String

    def __init__(out self):
        self._owner = 0
        self._name = ""

    def _attach(mut self, owner: UInt64, name: String):
        self._owner = owner
        self._name = name

    def emit(self, *args: *Self.Ts):
        """Calls everything that is connected to the signal."""
        var values = Array[Text, args.__len__() + 1](fill=Text())  # an array can't be empty
        comptime for i in range(args.__len__()):
            values[i] = stored(args[i])
        var name = Text(self._name)
        external_call["gojo_host_emit", NoneType](self._owner, ptr(name), ptr(values), Int32(args.__len__()))
        # Keeps the arguments alive until here.
        comptime for i in range(args.__len__()):
            _ = Pointer(to=args[i])


def attach[T: AnyType](mut field: T, owner: UInt64, name: String):
    comptime if conforms_to(T, AnySignal):
        field._attach(owner, name)
