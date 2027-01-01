from std.ffi import external_call

from .host import BOX, GodotValue, Handle, Text, packed, ptr, unboxed
from .values import Color, Vector2, Vector3, Vector4


struct Variant(Defaultable, GodotValue, ImplicitlyCopyable, Movable):
    """Any of Godot's values. Numbers, text, objects, lists and the rest turn into one by
    themselves; `get` turns it back."""

    var _box: UInt64  # a Variant that the plugin made and this owns; 0 is null

    def __init__(out self):
        """Null."""
        self._box = 0

    def __init__(out self, *, box: UInt64):
        self._box = box

    @implicit
    def __init__[T: GodotValue](out self, value: T):
        var stored = value._store()
        self._box = external_call["gojo_host_box", UInt64](ptr(stored))
        _ = Pointer(to=value)  # keeps the value alive until here

    @implicit
    def __init__(out self, value: IntLiteral):
        self = Self(Int(value))

    @implicit
    def __init__(out self, value: FloatLiteral):
        self = Self(Float64(value))

    @implicit
    def __init__(out self, value: StringLiteral):
        self = Self(String(value))

    def __init__(out self, var *values: Variant, __list_literal__: NoneType):
        """From a list such as [1, "a"]."""
        var list = List[Variant](capacity=len(values))
        for i in range(len(values)):
            list.append(values[i])
        self = Self(list)

    def __init__(out self, *, copy: Self):
        self._box = external_call["gojo_host_box_copy", UInt64](copy._box) if copy._box != 0 else 0

    def __deinit__(deinit self):
        if self._box != 0:
            external_call["gojo_host_box_free", NoneType](self._box)

    def get[T: GodotValue](self) -> Optional[T]:
        """The value as a T, or None if it is null or doesn't convert. Whole numbers and Float64 do."""
        return unboxed[T](self._box)

    def type_name(self) -> String:
        """The name Godot has for its type, such as "int" or "Dictionary"."""
        var out = Text()
        external_call["gojo_host_box_type", NoneType](self._box, ptr(out))
        return out.take()

    def is_null(self) -> Bool:
        return self._box == 0

    @staticmethod
    def _godot_type() -> Int32:
        return BOX

    @staticmethod
    def _type_name() -> String:
        return "Variant"

    @staticmethod
    def _item_size() -> Int:
        return 0

    def _store(self) -> Text:
        var out = Text()
        out.type = BOX
        out.bits = external_call["gojo_host_box_copy", UInt64](self._box) if self._box != 0 else 0
        return out

    def _json(self) -> String:
        return "null"

    @staticmethod
    def _load(value: Text) -> Self:
        return Self(box=value.bits)


struct Dictionary(Defaultable, GodotValue, ImplicitlyCopyable, Movable, Sized):
    """One of Godot's dictionaries. Copies share its contents, as in GDScript."""

    var _it: Variant

    def __init__(out self):
        self._it = Variant(box=external_call["gojo_host_dictionary_new", UInt64]())

    def __init__(out self, *, box: UInt64):
        """0 is an empty one that can't be changed: the only kind that can be made at compile time."""
        self._it = Variant(box=box)

    def __getitem__(self, key: Variant) -> Variant:
        """The value for a key, or null if there is none."""
        return Variant(box=external_call["gojo_host_dictionary_get", UInt64](self._it._box, key._box))

    def __setitem__(self, key: Variant, value: Variant):
        external_call["gojo_host_dictionary_set", NoneType](self._it._box, key._box, value._box)

    def __contains__(self, key: Variant) -> Bool:
        return external_call["gojo_host_dictionary_has", UInt8](self._it._box, key._box) != 0

    def __len__(self) -> Int:
        return Int(external_call["gojo_host_list_size", Int64](self._it._box))

    def get[T: GodotValue](self, key: Variant) -> Optional[T]:
        """The value for a key as a T, or None if it is missing or isn't one."""
        return self[key].get[T]()

    def keys(self) -> List[Variant]:
        var all = Text()
        all.type = BOX
        all.bits = external_call["gojo_host_dictionary_keys", UInt64](self._it._box)
        return List[Variant]._load(all)

    def erase(self, key: Variant):
        external_call["gojo_host_dictionary_erase", NoneType](self._it._box, key._box)

    @staticmethod
    def _godot_type() -> Int32:
        return 27

    @staticmethod
    def _type_name() -> String:
        return "Dictionary"

    @staticmethod
    def _item_size() -> Int:
        return 0

    def _store(self) -> Text:
        if self._it.is_null():
            return Self()._it._store()
        return self._it._store()

    def _json(self) -> String:
        return "null"

    @staticmethod
    def _load(value: Text) -> Self:
        return Self(box=value.bits) if value.bits != 0 else Self()  # 0 after a call that failed


struct Callable(Defaultable, GodotValue, ImplicitlyCopyable, Movable):
    """A method by its name, for Godot to call later."""

    var _it: Variant

    def __init__(out self):
        self._it = Variant()

    def __init__(out self, method: String):
        """A method of the script that is running."""
        self = Self(0, method)

    def __init__[T: Handle](out self, object: T, method: String):
        self = Self(object.instance_id(), method)

    def __init__(out self, object_id: UInt64, method: String):
        var name = Text(method)
        self._it = Variant(box=external_call["gojo_host_callable", UInt64](object_id, ptr(name)))
        _ = method.byte_length()  # keeps the name alive until here

    @staticmethod
    def _godot_type() -> Int32:
        return 25

    @staticmethod
    def _type_name() -> String:
        return "Callable"

    @staticmethod
    def _item_size() -> Int:
        return 0

    def _store(self) -> Text:
        return self._it._store()

    def _json(self) -> String:
        return "null"

    @staticmethod
    def _load(value: Text) -> Self:
        var out = Self()
        out._it = Variant(box=value.bits)
        return out


# GDScript's packed arrays, for where Godot wants one inside a Variant, such as in the arrays of a mesh.
def PackedByteArray(values: List[UInt8]) -> Variant:
    return Variant(box=packed(values, 29).bits)


def PackedInt32Array(values: List[Int]) -> Variant:
    return Variant(box=packed(values, 30).bits)


def PackedInt32Array[size: DType](values: List[Scalar[size]]) -> Variant:
    """From a list of Int32, or of another size."""
    return Variant(box=packed(values, 30).bits)


def PackedInt64Array(values: List[Int]) -> Variant:
    return Variant(box=packed(values, 31).bits)


def PackedFloat32Array(values: List[Float64]) -> Variant:
    return Variant(box=packed(values, 32).bits)


def PackedFloat32Array[size: DType](values: List[Scalar[size]]) -> Variant:
    """From a list of Float32, or of another size."""
    return Variant(box=packed(values, 32).bits)


def PackedFloat64Array(values: List[Float64]) -> Variant:
    return Variant(box=packed(values, 33).bits)


def PackedStringArray(values: List[String]) -> Variant:
    return Variant(box=packed(values, 34).bits)


def PackedVector2Array(values: List[Vector2]) -> Variant:
    return Variant(box=packed(values, 35).bits)


def PackedVector3Array(values: List[Vector3]) -> Variant:
    return Variant(box=packed(values, 36).bits)


def PackedColorArray(values: List[Color]) -> Variant:
    return Variant(box=packed(values, 37).bits)


def PackedVector4Array(values: List[Vector4]) -> Variant:
    return Variant(box=packed(values, 38).bits)
