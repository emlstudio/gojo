# Calls from scripts into Godot. The plugin does the calling: scripts hold only
# instance IDs, and the plugin checks that the object still exists.
from std.ffi import external_call
from std.math import isfinite, isnan
from std.memory import Pointer
from std.sys import size_of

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


# Godot sets this bit in the instance IDs of reference-counted objects. A handle that holds such an ID
# without it doesn't count: the `node` of a script on a resource, which would otherwise never be freed.
comptime COUNTED = UInt64(1) << 63


def retain(id: UInt64):
    if id & COUNTED != 0:
        external_call["gojo_host_retain", NoneType](id)


def release(id: UInt64):
    if id & COUNTED != 0:
        external_call["gojo_host_release", NoneType](id)


comptime TYPE_BOOL: Int32 = 1
comptime TYPE_INT: Int32 = 2
comptime TYPE_FLOAT: Int32 = 3
comptime TYPE_STRING: Int32 = 4
comptime TYPE_VECTOR2: Int32 = 5
comptime TYPE_OBJECT: Int32 = 24
comptime TYPE_ARRAY: Int32 = 28
comptime BOX: Int32 = -1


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


trait GodotValue(Copyable, Deinitable):
    """Something that can be passed to Godot and back: Bool, Int, Float64, String, Godot's own
    values such as Color, objects, Variant, Dictionary, Callable, and a List of any of these."""

    @staticmethod
    def _godot_type() -> Int32:
        """Its number among Godot's Variant types, -1 for a Variant, or 0 if it can't be passed."""
        ...

    @staticmethod
    def _type_name() -> String:
        """The type as the plugin knows it."""
        ...

    @staticmethod
    def _item_size() -> Int:
        """Its size, if a List of it can be copied in one piece, or 0."""
        ...

    def _store(self) -> Text:
        """This value for the plugin. Text points into self, which has to outlive the call; a box
        now belongs to the plugin."""
        ...

    def _json(self) -> String:
        """This value for the description of a script's fields. The plugin reads it by its type."""
        ...

    @staticmethod
    def _load(value: Text) -> Self:
        """A value from the plugin. Text and objects are copied; a box is used up."""
        ...


def unboxed[T: GodotValue](box: UInt64) -> Optional[T]:
    """What a box holds, if it converts to a T."""
    var name = T._type_name()
    var type = Text(name)
    var out = Text()
    var found = external_call["gojo_host_unbox", UInt8](box, ptr(type), ptr(out)) != 0
    _ = name.byte_length()  # keeps the name alive until here
    if found:
        return taken[T](out)
    return None


def out_of_box[T: Defaultable & GodotValue](box: UInt64) -> T:
    """The result of a call, or an empty T if there is none. The box is used up."""
    var out = unboxed[T](box)
    external_call["gojo_host_box_free", NoneType](box)
    if out:
        return out.take()
    return T()


def call_boxed[T: Defaultable & GodotValue](method: Int32, object_id: UInt64, var args: List[Text]) -> T:
    """Calls a method that takes or gives more than plain values. The boxes in `args` are used up."""
    var box = external_call["gojo_host_call_boxed", UInt64](method, object_id, args.unsafe_ptr(), Int32(len(args)))
    _ = len(args)  # keeps the arguments alive until here
    return out_of_box[T](box)


def call_function[T: Defaultable & GodotValue](function: Int32, var args: List[Text]) -> T:
    var box = external_call["gojo_host_call_function", UInt64](function, args.unsafe_ptr(), Int32(len(args)))
    _ = len(args)
    return out_of_box[T](box)


def taken[T: GodotValue](value: Text) -> T:
    """A value that the plugin made for us, text and references included."""
    var out = T._load(value)
    if value.type == 4:
        external_call["gojo_host_text_free", NoneType](value.bits)
    elif value.type == 24:
        release(value.bits)
    return out^


# Mojo's own types. Extensions only work for others when they are in the same file as the trait.
__extension Bool(GodotValue):
    @staticmethod
    def _godot_type() -> Int32:
        return TYPE_BOOL

    @staticmethod
    def _type_name() -> String:
        return "Bool"

    @staticmethod
    def _item_size() -> Int:
        return 0

    def _store(self) -> Text:
        var out = Text()
        out.type = TYPE_BOOL
        out.bits = UInt64(1) if self else UInt64(0)
        return out

    def _json(self) -> String:
        return "true" if self else "false"

    @staticmethod
    def _load(value: Text) -> Self:
        return value.bits != 0


__extension SIMD(GodotValue):  # Int, Float64 and the other numbers
    @staticmethod
    def _godot_type() -> Int32:
        comptime if Self.length != 1:
            return 0
        elif Self.dtype == DType.bool:
            return TYPE_BOOL
        elif Self.dtype.is_floating_point():
            return TYPE_FLOAT
        return TYPE_INT

    @staticmethod
    def _type_name() -> String:
        comptime if Self.dtype == DType.uint8:
            return "UInt8"
        elif Self.dtype.is_floating_point():
            return "Float64"
        return "Int"

    @staticmethod
    def _item_size() -> Int:
        comptime if Self.dtype == DType.uint8 or Self.dtype == DType.int or Self.dtype == DType.int64 or Self.dtype == DType.int32 or Self.dtype == DType.float32 or Self.dtype == DType.float64:
            return size_of[Self]()
        return 0

    def _store(self) -> Text:
        var out = Text()
        out.type = Self._godot_type()
        comptime if Self.dtype.is_floating_point():
            var wide = Float64(self[0])
            out.bits = Pointer(to=wide).unsafe_bitcast[UInt64]()[]
        else:
            out.bits = UInt64(Int64(self[0]))
        return out

    def _json(self) -> String:
        comptime if Self.dtype.is_floating_point():
            return number(Float64(self[0]))
        return String(self[0])

    @staticmethod
    def _load(value: Text) -> Self:
        comptime if Self.dtype.is_floating_point():
            var bits = value.bits
            return Self(Pointer(to=bits).unsafe_bitcast[Float64]()[].cast[Self.dtype]())
        else:
            return Self(Int64(value.bits).cast[Self.dtype]())


__extension String(GodotValue):
    @staticmethod
    def _godot_type() -> Int32:
        return TYPE_STRING

    @staticmethod
    def _type_name() -> String:
        return "String"

    @staticmethod
    def _item_size() -> Int:
        return 0

    def _store(self) -> Text:
        return Text(self)

    def _json(self) -> String:
        return quoted(self)

    @staticmethod
    def _load(value: Text) -> Self:
        return value.copied()


__extension List(GodotValue):
    @staticmethod
    def _godot_type() -> Int32:
        comptime if conforms_to(Self.T, GodotValue):
            return TYPE_ARRAY if Self.T._godot_type() != 0 else 0
        return 0

    @staticmethod
    def _type_name() -> String:
        comptime if conforms_to(Self.T, GodotValue):
            return "List[" + Self.T._type_name() + "]"
        return ""

    @staticmethod
    def _item_size() -> Int:
        return 0

    def _store(self) -> Text:
        var out = Text()
        out.type = BOX
        comptime if conforms_to(Self.T, GodotValue):
            var name = Self.T._type_name()
            var type = Text(name)
            comptime size = Self.T._item_size()
            comptime if size > 0:
                out.bits = external_call["gojo_host_box_list", UInt64](ptr(type), Int64(size), self.unsafe_ptr(), Int64(len(self)))
            else:
                var items = List[Text](capacity=len(self))
                for i in range(len(self)):
                    items.append(self[i]._store())
                out.bits = external_call["gojo_host_box_list", UInt64](ptr(type), Int64(0), items.unsafe_ptr(), Int64(len(items)))
                _ = len(items)
            _ = name.byte_length()  # keeps the name alive until here
        return out

    def _json(self) -> String:
        var out = String("[")
        comptime if conforms_to(Self.T, GodotValue):
            for i in range(len(self)):
                out += ("" if i == 0 else ", ") + self[i]._json()
        return out + "]"

    @staticmethod
    def _load(value: Text) -> Self:
        comptime if conforms_to(Self.T, GodotValue):
            return listed[Self.T](value.bits)
        else:
            return Self()


def packed[T: GodotValue](values: List[T], type: Int32) -> Text:
    """The list as one of Godot's packed arrays, for which `type` is the number of its Variant type."""
    var out = Text()
    out.type = BOX
    comptime size = T._item_size()
    comptime if size > 0:
        out.bits = external_call["gojo_host_box_packed", UInt64](type, Int64(size), values.unsafe_ptr(), Int64(len(values)))
    else:
        var items = List[Text](capacity=len(values))
        for i in range(len(values)):
            items.append(values[i]._store())
        out.bits = external_call["gojo_host_box_packed", UInt64](type, Int64(0), items.unsafe_ptr(), Int64(len(items)))
        _ = len(items)
    _ = len(values)  # keeps the values alive until here
    return out


def listed[T: GodotValue](box: UInt64) -> List[T]:
    """The List in a box, which is used up."""
    var count = Int(external_call["gojo_host_list_size", Int64](box))
    var name = T._type_name()
    var type = Text(name)
    var out = List[T](capacity=count)
    comptime size = T._item_size()
    comptime if size > 0:
        out.resize(unsafe_uninit_length=count)
        external_call["gojo_host_list_read", NoneType](box, ptr(type), Int64(size), out.unsafe_ptr(), Int64(count))
    else:
        var items = List[Text](length=count, fill=Text())
        external_call["gojo_host_list_read", NoneType](box, ptr(type), Int64(0), items.unsafe_ptr(), Int64(count))
        for i in range(count):
            out.append(taken[T](items[i]))
    _ = name.byte_length()  # keeps the name alive until here
    external_call["gojo_host_box_free", NoneType](box)
    return out^


trait Handle(Defaultable, Deinitable, GodotValue, ImplicitlyCopyable, Movable):
    """A reference to a Godot object. It holds the object's ID, never its address, so
    using one after the object is gone logs an error instead of crashing."""

    def instance_id(self) -> UInt64:
        """Godot's instance ID; 0 is no object."""
        ...

    @staticmethod
    def from_id(id: UInt64) -> Self:
        ...

    @staticmethod
    def _unowned(id: UInt64) -> Self:
        """A handle that doesn't keep the object, for a script's own `node`. Its copies do."""
        return Self.from_id(id)

    @staticmethod
    def class_name() -> String:
        ...

    @staticmethod
    def _godot_type() -> Int32:
        return 24

    @staticmethod
    def _type_name() -> String:
        return Self.class_name()

    @staticmethod
    def _item_size() -> Int:
        return 0

    def _store(self) -> Text:
        var out = Text()
        out.type = 24
        out.bits = self.instance_id()
        return out

    def _json(self) -> String:
        return "null"

    @staticmethod
    def _load(value: Text) -> Self:
        return Self.from_id(value.bits)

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
