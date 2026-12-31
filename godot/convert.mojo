# Values on their way between scripts and the plugin, as GojoValue in gojo_abi.h.
from std.ffi import external_call
from std.memory import Pointer
from std.reflection import reflect

from .host import Address, Handle, Text, retain
from .values import Vector2

comptime TYPE_BOOL: Int32 = 1
comptime TYPE_INT: Int32 = 2
comptime TYPE_FLOAT: Int32 = 3
comptime TYPE_STRING: Int32 = 4
comptime TYPE_VECTOR2: Int32 = 5
comptime TYPE_OBJECT: Int32 = 24


def value_type[F: AnyType]() -> Int32:
    """The type number of a field's type, or 0 if fields of that type aren't supported."""
    comptime if conforms_to(F, Handle):
        return TYPE_OBJECT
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


# The arguments of a call to a script's method. The entry file knows their types.
def bool_at(args: Address, i: Int) -> Bool:
    return at[Text](args).unsafe_offset(i)[].bits != 0


def int_at(args: Address, i: Int) -> Int:
    return Int(Int64(at[Text](args).unsafe_offset(i)[].bits))


def float_at(args: Address, i: Int) -> Float64:
    var bits = at[Text](args).unsafe_offset(i)[].bits
    return Pointer(to=bits).unsafe_bitcast[Float64]()[]


def text_at(args: Address, i: Int) -> String:
    return at[Text](args).unsafe_offset(i)[].copied()


def vector2_at(args: Address, i: Int) -> Vector2:
    var bits = at[Text](args).unsafe_offset(i)[].bits
    return Pointer(to=bits).unsafe_bitcast[Vector2]()[]


def object_at[T: Handle](args: Address, i: Int) -> T:
    return T.from_id(at[Text](args).unsafe_offset(i)[].bits)


# What a script's method returned. The plugin owns it from here on.
def give_bits(ret: Address, type: Int32, bits: UInt64):
    if ret:
        ref out = at[Text](ret)[]
        out.type = type
        out.length = 0
        out.bits = bits


def give(ret: Address, value: Bool):
    give_bits(ret, TYPE_BOOL, UInt64(1) if value else UInt64(0))


def give(ret: Address, value: Int):
    give_bits(ret, TYPE_INT, UInt64(value))


def give(ret: Address, value: Float64):
    var copy = value
    give_bits(ret, TYPE_FLOAT, Pointer(to=copy).unsafe_bitcast[UInt64]()[])


def give(ret: Address, value: Vector2):
    var copy = value
    give_bits(ret, TYPE_VECTOR2, Pointer(to=copy).unsafe_bitcast[UInt64]()[])


def give(ret: Address, value: String):
    if ret:
        var text = Text(value)
        text.bits = external_call["gojo_host_text_copy", UInt64](text.bits, text.length)
        at[Text](ret)[] = text
        _ = value.byte_length()  # keeps the text alive until here


def give[T: Handle](ret: Address, value: T):
    if ret:
        retain(value.instance_id())
        give_bits(ret, TYPE_OBJECT, value.instance_id())


def stored[T: AnyType](value: T) -> Text:
    """A value to pass to the plugin. Text points into `value`, which has to outlive the call."""
    comptime type = value_type[T]()
    var out = Text()
    out.type = type
    comptime if conforms_to(T, Handle):
        out.type = TYPE_OBJECT
        out.bits = value.instance_id()
    elif type == TYPE_BOOL:
        out.bits = UInt64(1) if Pointer(to=value).unsafe_bitcast[Bool]()[] else UInt64(0)
    elif type == TYPE_STRING:
        out = Text(Pointer(to=value).unsafe_bitcast[String]()[])
    elif type != 0:
        out.bits = Pointer(to=value).unsafe_bitcast[UInt64]()[]
    return out


# Handles whose type is only known to be one here. Other types do nothing.
def assign[H: Handle](mut field: H, id: UInt64):
    field = H.from_id(id)


def set_handle[F: AnyType](mut field: F, id: UInt64):
    comptime if conforms_to(F, Handle):
        assign[F](field, id)


def handle_class[F: AnyType]() -> String:
    comptime if conforms_to(F, Handle):
        return F.class_name()
    return ""
