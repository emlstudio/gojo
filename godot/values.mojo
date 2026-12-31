# Godot's plain values. Each has the same layout in memory as in Godot.


struct Real(ImplicitlyCopyable, Movable):
    """Lets constructors take any mix of whole numbers, Float32 and Float64."""

    var value: Float32

    @implicit
    def __init__(out self, value: Float32):
        self.value = value

    @implicit
    def __init__(out self, value: Float64):
        self.value = Float32(value)

    @implicit
    def __init__(out self, value: Int):
        self.value = Float32(value)

    @implicit
    def __init__(out self, value: IntLiteral):
        self.value = Float32(value)

    @implicit
    def __init__(out self, value: FloatLiteral):
        self.value = Float32(value)


struct Vector2(Defaultable, ImplicitlyCopyable, Movable):
    var x: Float32
    var y: Float32

    def __init__(out self):
        self.x = 0
        self.y = 0

    def __init__(out self, x: Real, y: Real):
        self.x = x.value
        self.y = y.value

    def __add__(self, other: Self) -> Self:
        return Self(self.x + other.x, self.y + other.y)

    def __sub__(self, other: Self) -> Self:
        return Self(self.x - other.x, self.y - other.y)

    def __mul__(self, scale: Real) -> Self:
        return Self(self.x * scale.value, self.y * scale.value)


struct Vector3(Defaultable, ImplicitlyCopyable, Movable):
    var x: Float32
    var y: Float32
    var z: Float32

    def __init__(out self):
        self.x = 0
        self.y = 0
        self.z = 0

    def __init__(out self, x: Real, y: Real, z: Real):
        self.x = x.value
        self.y = y.value
        self.z = z.value

    def __add__(self, other: Self) -> Self:
        return Self(self.x + other.x, self.y + other.y, self.z + other.z)

    def __sub__(self, other: Self) -> Self:
        return Self(self.x - other.x, self.y - other.y, self.z - other.z)

    def __mul__(self, scale: Real) -> Self:
        return Self(self.x * scale.value, self.y * scale.value, self.z * scale.value)


struct Vector2i(Defaultable, ImplicitlyCopyable, Movable):
    var x: Int32
    var y: Int32

    def __init__(out self):
        self.x = 0
        self.y = 0

    def __init__(out self, x: Int, y: Int):
        self.x = Int32(x)
        self.y = Int32(y)


struct Vector3i(Defaultable, ImplicitlyCopyable, Movable):
    var x: Int32
    var y: Int32
    var z: Int32

    def __init__(out self):
        self.x = 0
        self.y = 0
        self.z = 0

    def __init__(out self, x: Int, y: Int, z: Int):
        self.x = Int32(x)
        self.y = Int32(y)
        self.z = Int32(z)


struct Vector4(Defaultable, ImplicitlyCopyable, Movable):
    var x: Float32
    var y: Float32
    var z: Float32
    var w: Float32

    def __init__(out self):
        self.x = 0
        self.y = 0
        self.z = 0
        self.w = 0

    def __init__(out self, x: Real, y: Real, z: Real, w: Real):
        self.x = x.value
        self.y = y.value
        self.z = z.value
        self.w = w.value


struct Vector4i(Defaultable, ImplicitlyCopyable, Movable):
    var x: Int32
    var y: Int32
    var z: Int32
    var w: Int32

    def __init__(out self):
        self.x = 0
        self.y = 0
        self.z = 0
        self.w = 0

    def __init__(out self, x: Int, y: Int, z: Int, w: Int):
        self.x = Int32(x)
        self.y = Int32(y)
        self.z = Int32(z)
        self.w = Int32(w)


struct Color(Defaultable, ImplicitlyCopyable, Movable):
    var r: Float32
    var g: Float32
    var b: Float32
    var a: Float32

    def __init__(out self):
        self.r = 0
        self.g = 0
        self.b = 0
        self.a = 1

    def __init__(out self, r: Real, g: Real, b: Real, a: Real):
        self.r = r.value
        self.g = g.value
        self.b = b.value
        self.a = a.value


struct Quaternion(Defaultable, ImplicitlyCopyable, Movable):
    var x: Float32
    var y: Float32
    var z: Float32
    var w: Float32

    def __init__(out self):
        self.x = 0
        self.y = 0
        self.z = 0
        self.w = 1

    def __init__(out self, x: Real, y: Real, z: Real, w: Real):
        self.x = x.value
        self.y = y.value
        self.z = z.value
        self.w = w.value


struct Rect2(Defaultable, ImplicitlyCopyable, Movable):
    var position: Vector2
    var size: Vector2

    def __init__(out self):
        self.position = Vector2()
        self.size = Vector2()

    def __init__(out self, position: Vector2, size: Vector2):
        self.position = position
        self.size = size


struct Rect2i(Defaultable, ImplicitlyCopyable, Movable):
    var position: Vector2i
    var size: Vector2i

    def __init__(out self):
        self.position = Vector2i()
        self.size = Vector2i()

    def __init__(out self, position: Vector2i, size: Vector2i):
        self.position = position
        self.size = size


struct Transform2D(Defaultable, ImplicitlyCopyable, Movable):
    var x: Vector2
    var y: Vector2
    var origin: Vector2

    def __init__(out self):
        self.x = Vector2(1, 0)
        self.y = Vector2(0, 1)
        self.origin = Vector2()

    def __init__(out self, x: Vector2, y: Vector2, origin: Vector2):
        self.x = x
        self.y = y
        self.origin = origin


struct Plane(Defaultable, ImplicitlyCopyable, Movable):
    var normal: Vector3
    var d: Float32

    def __init__(out self):
        self.normal = Vector3()
        self.d = 0

    def __init__(out self, normal: Vector3, d: Float32):
        self.normal = normal
        self.d = d


struct AABB(Defaultable, ImplicitlyCopyable, Movable):
    var position: Vector3
    var size: Vector3

    def __init__(out self):
        self.position = Vector3()
        self.size = Vector3()

    def __init__(out self, position: Vector3, size: Vector3):
        self.position = position
        self.size = size


struct Basis(Defaultable, ImplicitlyCopyable, Movable):
    """A 3D rotation and scale. Godot keeps it as rows; x(), y() and z() are the axes,
    which are its columns, as in Godot's documentation."""

    var row0: Vector3
    var row1: Vector3
    var row2: Vector3

    def __init__(out self):
        self = Self(Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1))

    def __init__(out self, x: Vector3, y: Vector3, z: Vector3):
        """From its three axes."""
        self.row0 = Vector3(x.x, y.x, z.x)
        self.row1 = Vector3(x.y, y.y, z.y)
        self.row2 = Vector3(x.z, y.z, z.z)

    def x(self) -> Vector3:
        return Vector3(self.row0.x, self.row1.x, self.row2.x)

    def y(self) -> Vector3:
        return Vector3(self.row0.y, self.row1.y, self.row2.y)

    def z(self) -> Vector3:
        return Vector3(self.row0.z, self.row1.z, self.row2.z)


struct Transform3D(Defaultable, ImplicitlyCopyable, Movable):
    var basis: Basis
    var origin: Vector3

    def __init__(out self):
        self.basis = Basis()
        self.origin = Vector3()

    def __init__(out self, basis: Basis, origin: Vector3):
        self.basis = basis
        self.origin = origin


struct Projection(Defaultable, ImplicitlyCopyable, Movable):
    var x: Vector4
    var y: Vector4
    var z: Vector4
    var w: Vector4

    def __init__(out self):
        self.x = Vector4(1, 0, 0, 0)
        self.y = Vector4(0, 1, 0, 0)
        self.z = Vector4(0, 0, 1, 0)
        self.w = Vector4(0, 0, 0, 1)

    def __init__(out self, x: Vector4, y: Vector4, z: Vector4, w: Vector4):
        self.x = x
        self.y = y
        self.z = z
        self.w = w


struct RID(Defaultable, ImplicitlyCopyable, Movable):
    var id: UInt64

    def __init__(out self):
        self.id = 0
