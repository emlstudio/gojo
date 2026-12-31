# Calls from scripts into Godot. The plugin does the calling: scripts hold only
# instance IDs, and the plugin checks that the object still exists.
from std.ffi import external_call
from std.memory import Pointer

comptime Address = Optional[Pointer[NoneType, MutAnyOrigin]]  # None is null


def ptr[T: AnyType](mut value: T) -> Address:
    return Pointer(to=value).unsafe_bitcast[NoneType]().unsafe_origin_cast[MutAnyOrigin]()


struct Text(ImplicitlyCopyable, Movable):
    """A string on its way through the C interface: GojoValue in gojo_abi.h."""

    var type: Int32
    var length: Int32
    var bits: UInt64

    def __init__(out self):
        self.type = 0
        self.length = 0
        self.bits = 0

    def __init__(out self, text: String):
        """Points into `text`, which has to outlive the call."""
        self.type = 4
        self.length = Int32(text.byte_length())
        self.bits = UInt64(Int(text.unsafe_ptr()))

    def copied(self) -> String:
        if self.length <= 0:
            return String()
        var bytes = Pointer[UInt8, MutAnyOrigin](unsafe_from_address=Int(self.bits))
        return String(StringSpan(unsafe_from_utf8=Span(unsafe_ptr=bytes, length=Int(self.length))))

    def take(self) -> String:
        """The text the plugin returned, which it allocated for us."""
        var text = self.copied()
        if self.bits != 0:
            external_call["gojo_host_text_free", NoneType](self.bits)
        return text^


def host_call(method: Int32, object_id: UInt64, args: Address, ret: Address):
    external_call["gojo_host_call", NoneType](method, object_id, args, ret)


def host_new(class_name: String) -> UInt64:
    var name = Text(class_name)
    var id = external_call["gojo_host_new", UInt64](ptr(name))
    _ = class_name.byte_length()  # keeps the name alive until here
    return id


def host_connect(source: UInt64, signal: String, method: String, connect: Bool):
    var signal_name = Text(signal)
    var method_name = Text(method)
    external_call["gojo_host_connect", NoneType](source, ptr(signal_name), ptr(method_name), UInt8(1) if connect else UInt8(0))
    _ = signal.byte_length() + method.byte_length()  # keeps both alive until here


def retain(id: UInt64):
    if id != 0:
        external_call["gojo_host_retain", NoneType](id)


def release(id: UInt64):
    if id != 0:
        external_call["gojo_host_release", NoneType](id)


trait Handle(Defaultable, Deinitable, ImplicitlyCopyable, Movable):
    """A reference to a Godot object. It holds the object's ID, never its address, so
    using one after the object is gone logs an error instead of crashing."""

    def instance_id(self) -> UInt64:
        """Godot's instance ID; 0 is no object."""
        ...

    @staticmethod
    def from_id(id: UInt64) -> Self:
        ...

    @staticmethod
    def class_name() -> String:
        ...

    def is_valid(self) -> Bool:
        """Whether the object still exists."""
        return external_call["gojo_host_is_valid", UInt8](self.instance_id()) != 0

    def free(self):
        """Frees the object. A node goes at the end of the frame, like queue_free,
        because a script of its own may still be running."""
        external_call["gojo_host_free", NoneType](self.instance_id())

    def cast[T: Handle](self) -> Optional[T]:
        """This object as another class, or None if it isn't one."""
        var class_name = T.class_name()
        var name = Text(class_name)
        var fits = external_call["gojo_host_is_class", UInt8](self.instance_id(), ptr(name)) != 0
        _ = class_name.byte_length()
        if fits:
            return T.from_id(self.instance_id())
        return None

    def connect(self, signal: String, method: String):
        """Has a signal of this object call a method of the running script, by its name."""
        host_connect(self.instance_id(), signal, method, True)

    def disconnect(self, signal: String, method: String):
        """Undoes `connect`."""
        host_connect(self.instance_id(), signal, method, False)
