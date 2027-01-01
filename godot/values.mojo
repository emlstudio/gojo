# Godot's plain values. Each has the same layout in memory as in Godot.
from std.ffi import external_call
from std.math import atan2, ceil, cos, floor, isfinite, sin, sqrt
from std.memory import Pointer
from std.reflection import reflect
from std.sys import size_of

from .host import GodotValue, Text, ptr


trait PlainValue(Defaultable, GodotValue):
    @staticmethod
    def _type_name() -> String:
        return String(reflect[Self].base_name())

    @staticmethod
    def _item_size() -> Int:
        return size_of[Self]()

    def _store(self) -> Text:
        var out = Text()
        out.type = -1
        out.bits = external_call["gojo_host_box_plain", UInt64](Self._godot_type(), Pointer(to=self))
        return out

    def _json(self) -> String:
        """Its bytes, as 32-bit numbers: exact, and the same for all these types."""
        var words = Pointer(to=self).unsafe_bitcast[UInt32]()
        var out = String("[")
        for i in range(size_of[Self]() // 4):
            out += ("" if i == 0 else ", ") + String(words.unsafe_offset(i)[])
        return out + "]"

    @staticmethod
    def _load(value: Text) -> Self:
        var out = Self()
        external_call["gojo_host_unbox_plain", NoneType](value.bits, Self._godot_type(), ptr(out))
        external_call["gojo_host_box_free", NoneType](value.bits)
        return out^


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


comptime INFINITY = Float32(FloatLiteral.infinity)
comptime CLOSE = 0.00001  # how near two numbers are for Godot to call them equal


def near(a: Float32, b: Float32) -> Bool:
    return a == b or Float64(abs(a - b)) < max(CLOSE, CLOSE * Float64(abs(a)))


def sign_of(a: Float32) -> Float32:
    return Float32(1) if a > 0 else Float32(-1) if a < 0 else Float32(0)


def rounded(a: Float32) -> Float32:
    """Halves go away from zero, unlike with Mojo's round."""
    var whole = floor(abs(a))
    return sign_of(a) * (whole + 1 if abs(a) - whole >= 0.5 else whole)


def clamped(a: Float32, low: Float32, high: Float32) -> Float32:
    return low if a < low else high if a > high else a


def snapped_to(a: Float32, step: Float32) -> Float32:
    return a if step == 0 else floor(a / step + 0.5) * step


def positive_mod(a: Float32, b: Float32) -> Float32:
    """What is left after dividing, with the sign of `b`."""
    return a - floor(a / b) * b


struct Vector2(Defaultable, ImplicitlyCopyable, Movable, PlainValue):
    comptime ZERO = Self(0, 0)
    comptime ONE = Self(1, 1)
    comptime INF = Self(INFINITY, INFINITY)
    comptime LEFT = Self(-1, 0)
    comptime RIGHT = Self(1, 0)
    comptime UP = Self(0, -1)
    comptime DOWN = Self(0, 1)

    var x: Float32
    var y: Float32

    def __init__(out self):
        self.x = 0
        self.y = 0

    def __init__(out self, x: Real, y: Real):
        self.x = x.value
        self.y = y.value

    def __init__(out self, cell: Vector2i):
        self.x = Float32(cell.x)
        self.y = Float32(cell.y)

    def __add__(self, other: Self) -> Self:
        return Self(self.x + other.x, self.y + other.y)

    def __iadd__(mut self, other: Self):
        self = self + other

    def __sub__(self, other: Self) -> Self:
        return Self(self.x - other.x, self.y - other.y)

    def __isub__(mut self, other: Self):
        self = self - other

    def __mul__(self, other: Self) -> Self:
        return Self(self.x * other.x, self.y * other.y)

    def __mul__(self, scale: Real) -> Self:
        return Self(self.x * scale.value, self.y * scale.value)

    def __imul__(mut self, other: Self):
        self = self * other

    def __imul__(mut self, scale: Real):
        self = self * scale

    def __truediv__(self, other: Self) -> Self:
        return Self(self.x / other.x, self.y / other.y)

    def __truediv__(self, scale: Real) -> Self:
        return Self(self.x / scale.value, self.y / scale.value)

    def __itruediv__(mut self, other: Self):
        self = self / other

    def __itruediv__(mut self, scale: Real):
        self = self / scale

    def __rmul__(self, scale: Real) -> Self:
        return self * scale

    def __neg__(self) -> Self:
        return Self(-self.x, -self.y)

    def __eq__(self, other: Self) -> Bool:
        return self.x == other.x and self.y == other.y

    def __ne__(self, other: Self) -> Bool:
        return not self == other

    def __lt__(self, other: Self) -> Bool:
        """By x, and then by y, as Godot sorts them."""
        return self.y < other.y if self.x == other.x else self.x < other.x

    def __le__(self, other: Self) -> Bool:
        return self < other or self == other

    def __gt__(self, other: Self) -> Bool:
        return other < self

    def __ge__(self, other: Self) -> Bool:
        return other <= self

    def length_squared(self) -> Float64:
        return self.dot(self)

    def length(self) -> Float64:
        return sqrt(self.length_squared())

    def dot(self, with_: Self) -> Float64:
        return Float64(self.x * with_.x + self.y * with_.y)

    def distance_to(self, to: Self) -> Float64:
        return (to - self).length()

    def distance_squared_to(self, to: Self) -> Float64:
        return (to - self).length_squared()

    def direction_to(self, to: Self) -> Self:
        return (to - self).normalized()

    def normalized(self) -> Self:
        """The same direction with length 1, or zero if there is none."""
        var length = self.length()
        return self / length if length > 0 else Self()

    def is_normalized(self) -> Bool:
        return abs(self.length_squared() - 1) < 0.001

    def is_equal_approx(self, to: Self) -> Bool:
        return near(self.x, to.x) and near(self.y, to.y)

    def is_zero_approx(self) -> Bool:
        return abs(self.x) < CLOSE and abs(self.y) < CLOSE

    def is_finite(self) -> Bool:
        return isfinite(self.x) and isfinite(self.y)

    def limit_length(self, length: Real = 1.0) -> Self:
        var now = self.length()
        return self / now * length if now > 0 and Float64(length.value) < now else self

    @staticmethod
    def from_angle(angle: Real) -> Self:
        return Self(cos(angle.value), sin(angle.value))

    def angle(self) -> Float64:
        """In radians; 0 points right, and turning goes clockwise on the screen."""
        return Float64(atan2(self.y, self.x))

    def cross(self, with_: Self) -> Float64:
        return Float64(self.x * with_.y - self.y * with_.x)

    def angle_to(self, to: Self) -> Float64:
        return atan2(self.cross(to), self.dot(to))

    def angle_to_point(self, to: Self) -> Float64:
        return (to - self).angle()

    def rotated(self, angle: Real) -> Self:
        var s = sin(angle.value)
        var c = cos(angle.value)
        return Self(self.x * c - self.y * s, self.x * s + self.y * c)

    def orthogonal(self) -> Self:
        return Self(self.y, -self.x)

    def aspect(self) -> Float64:
        return Float64(self.x / self.y)

    def max_axis_index(self) -> Int:
        return 1 if self.x < self.y else 0

    def min_axis_index(self) -> Int:
        return 0 if self.x < self.y else 1

    def lerp(self, to: Self, weight: Real) -> Self:
        return self + (to - self) * weight

    def slerp(self, to: Self, weight: Real) -> Self:
        """Turns from one direction to the other, where `lerp` goes straight."""
        var start = self.length()
        var end = to.length()
        if start == 0 or end == 0:
            return self.lerp(to, weight)
        return self.rotated(self.angle_to(to) * Float64(weight.value)) * ((start + (end - start) * Float64(weight.value)) / start)

    def cubic_interpolate(self, b: Self, pre_a: Self, post_b: Self, weight: Real) -> Self:
        var t = weight.value
        return (self * 2 + (b - pre_a) * t + (pre_a * 2 - self * 5 + b * 4 - post_b) * (t * t) + (self * 3 - pre_a - b * 3 + post_b) * (t * t * t)) * 0.5

    def cubic_interpolate_in_time(self, b: Self, pre_a: Self, post_b: Self, weight: Real, b_t: Real, pre_a_t: Real, post_b_t: Real) -> Self:
        var end = b_t.value
        var before = pre_a_t.value
        var after = post_b_t.value
        var t = end * weight.value
        var middle = Float32(0.5) if end == 0 else t / end
        var a1 = pre_a.lerp(self, Float32(0) if before == 0 else (t - before) / -before)
        var a2 = self.lerp(b, middle)
        var a3 = b.lerp(post_b, Float32(1) if after == end else (t - end) / (after - end))
        var b1 = a1.lerp(a2, Float32(0) if end == before else (t - before) / (end - before))
        var b2 = a2.lerp(a3, Float32(1) if after == 0 else t / after)
        return b1.lerp(b2, middle)

    def bezier_interpolate(self, control_1: Self, control_2: Self, end: Self, t: Real) -> Self:
        var u = t.value
        var v = 1 - u
        return self * (v * v * v) + control_1 * (v * v * u * 3) + control_2 * (v * u * u * 3) + end * (u * u * u)

    def bezier_derivative(self, control_1: Self, control_2: Self, end: Self, t: Real) -> Self:
        var u = t.value
        var v = 1 - u
        return (control_1 - self) * (3 * v * v) + (control_2 - control_1) * (6 * v * u) + (end - control_2) * (3 * u * u)

    def move_toward(self, to: Self, delta: Real) -> Self:
        var way = to - self
        var length = way.length()
        if length <= Float64(delta.value) or length < CLOSE:
            return to
        return self + way / length * delta

    def project(self, b: Self) -> Self:
        return b * (self.dot(b) / b.length_squared())

    def slide(self, n: Self) -> Self:
        return self - n * self.dot(n)

    def reflect(self, line: Self) -> Self:
        return line * (2 * self.dot(line)) - self

    def bounce(self, n: Self) -> Self:
        return -self.reflect(n)

    def abs(self) -> Self:
        return Self(abs(self.x), abs(self.y))

    def floor(self) -> Self:
        return Self(floor(self.x), floor(self.y))

    def ceil(self) -> Self:
        return Self(ceil(self.x), ceil(self.y))

    def round(self) -> Self:
        return Self(rounded(self.x), rounded(self.y))

    def sign(self) -> Self:
        return Self(sign_of(self.x), sign_of(self.y))

    def min(self, with_: Self) -> Self:
        return Self(min(self.x, with_.x), min(self.y, with_.y))

    def minf(self, with_: Real) -> Self:
        return Self(min(self.x, with_.value), min(self.y, with_.value))

    def max(self, with_: Self) -> Self:
        return Self(max(self.x, with_.x), max(self.y, with_.y))

    def maxf(self, with_: Real) -> Self:
        return Self(max(self.x, with_.value), max(self.y, with_.value))

    def clamp(self, min_: Self, max_: Self) -> Self:
        return Self(clamped(self.x, min_.x, max_.x), clamped(self.y, min_.y, max_.y))

    def clampf(self, min_: Real, max_: Real) -> Self:
        return Self(clamped(self.x, min_.value, max_.value), clamped(self.y, min_.value, max_.value))

    def snapped(self, step: Self) -> Self:
        return Self(snapped_to(self.x, step.x), snapped_to(self.y, step.y))

    def snappedf(self, step: Real) -> Self:
        return Self(snapped_to(self.x, step.value), snapped_to(self.y, step.value))

    def posmod(self, mod: Real) -> Self:
        return Self(positive_mod(self.x, mod.value), positive_mod(self.y, mod.value))

    def posmodv(self, modv: Self) -> Self:
        return Self(positive_mod(self.x, modv.x), positive_mod(self.y, modv.y))

    @staticmethod
    def _godot_type() -> Int32:
        return 5

    def _store(self) -> Text:  # small enough to go without a box
        var out = Text()
        out.type = 5
        out.bits = Pointer(to=self).unsafe_bitcast[UInt64]()[]
        return out

    @staticmethod
    def _load(value: Text) -> Self:
        var bits = value.bits
        return Pointer(to=bits).unsafe_bitcast[Self]()[]


struct Vector3(Defaultable, ImplicitlyCopyable, Movable, PlainValue):
    comptime ZERO = Self(0, 0, 0)
    comptime ONE = Self(1, 1, 1)
    comptime INF = Self(INFINITY, INFINITY, INFINITY)
    comptime LEFT = Self(-1, 0, 0)
    comptime RIGHT = Self(1, 0, 0)
    comptime UP = Self(0, 1, 0)
    comptime DOWN = Self(0, -1, 0)
    comptime FORWARD = Self(0, 0, -1)
    comptime BACK = Self(0, 0, 1)
    comptime MODEL_LEFT = Self(1, 0, 0)
    comptime MODEL_RIGHT = Self(-1, 0, 0)
    comptime MODEL_TOP = Self(0, 1, 0)
    comptime MODEL_BOTTOM = Self(0, -1, 0)
    comptime MODEL_FRONT = Self(0, 0, 1)
    comptime MODEL_REAR = Self(0, 0, -1)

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

    def __iadd__(mut self, other: Self):
        self = self + other

    def __sub__(self, other: Self) -> Self:
        return Self(self.x - other.x, self.y - other.y, self.z - other.z)

    def __isub__(mut self, other: Self):
        self = self - other

    def __mul__(self, other: Self) -> Self:
        return Self(self.x * other.x, self.y * other.y, self.z * other.z)

    def __mul__(self, scale: Real) -> Self:
        return Self(self.x * scale.value, self.y * scale.value, self.z * scale.value)

    def __imul__(mut self, other: Self):
        self = self * other

    def __imul__(mut self, scale: Real):
        self = self * scale

    def __truediv__(self, other: Self) -> Self:
        return Self(self.x / other.x, self.y / other.y, self.z / other.z)

    def __truediv__(self, scale: Real) -> Self:
        return Self(self.x / scale.value, self.y / scale.value, self.z / scale.value)

    def __itruediv__(mut self, other: Self):
        self = self / other

    def __itruediv__(mut self, scale: Real):
        self = self / scale

    def __rmul__(self, scale: Real) -> Self:
        return self * scale

    def __neg__(self) -> Self:
        return Self(-self.x, -self.y, -self.z)

    def __eq__(self, other: Self) -> Bool:
        return self.x == other.x and self.y == other.y and self.z == other.z

    def __ne__(self, other: Self) -> Bool:
        return not self == other

    def __lt__(self, other: Self) -> Bool:
        """By x, and then by y and z, as Godot sorts them."""
        if self.x != other.x:
            return self.x < other.x
        return self.z < other.z if self.y == other.y else self.y < other.y

    def __le__(self, other: Self) -> Bool:
        return self < other or self == other

    def __gt__(self, other: Self) -> Bool:
        return other < self

    def __ge__(self, other: Self) -> Bool:
        return other <= self

    def length_squared(self) -> Float64:
        return self.dot(self)

    def length(self) -> Float64:
        return sqrt(self.length_squared())

    def dot(self, with_: Self) -> Float64:
        return Float64(self.x * with_.x + self.y * with_.y + self.z * with_.z)

    def distance_to(self, to: Self) -> Float64:
        return (to - self).length()

    def distance_squared_to(self, to: Self) -> Float64:
        return (to - self).length_squared()

    def direction_to(self, to: Self) -> Self:
        return (to - self).normalized()

    def normalized(self) -> Self:
        """The same direction with length 1, or zero if there is none."""
        var length = self.length()
        return self / length if length > 0 else Self()

    def is_normalized(self) -> Bool:
        return abs(self.length_squared() - 1) < 0.001

    def is_equal_approx(self, to: Self) -> Bool:
        return near(self.x, to.x) and near(self.y, to.y) and near(self.z, to.z)

    def is_zero_approx(self) -> Bool:
        return abs(self.x) < CLOSE and abs(self.y) < CLOSE and abs(self.z) < CLOSE

    def is_finite(self) -> Bool:
        return isfinite(self.x) and isfinite(self.y) and isfinite(self.z)

    def limit_length(self, length: Real = 1.0) -> Self:
        var now = self.length()
        return self / now * length if now > 0 and Float64(length.value) < now else self

    def cross(self, with_: Self) -> Self:
        return Self(self.y * with_.z - self.z * with_.y, self.z * with_.x - self.x * with_.z, self.x * with_.y - self.y * with_.x)

    def angle_to(self, to: Self) -> Float64:
        return atan2(self.cross(to).length(), self.dot(to))

    def signed_angle_to(self, to: Self, axis: Self) -> Float64:
        var angle = self.angle_to(to)
        return -angle if self.cross(to).dot(axis) < 0 else angle

    def rotated(self, axis: Self, angle: Real) -> Self:
        """Around an axis, which has to have length 1."""
        var c = Float64(cos(angle.value))
        return self * c + axis.cross(self) * sin(angle.value) + axis * (axis.dot(self) * (1 - c))

    def inverse(self) -> Self:
        return Self(1 / self.x, 1 / self.y, 1 / self.z)

    def outer(self, with_: Self) -> Basis:
        return Basis(self * with_.x, self * with_.y, self * with_.z)

    def octahedron_encode(self) -> Vector2:
        var n = self / (abs(self.x) + abs(self.y) + abs(self.z))
        var x = n.x
        var y = n.y
        if n.z < 0:
            x = (1 - abs(n.y)) * (Float32(1) if n.x >= 0 else Float32(-1))
            y = (1 - abs(n.x)) * (Float32(1) if n.y >= 0 else Float32(-1))
        return Vector2(x * 0.5 + 0.5, y * 0.5 + 0.5)

    @staticmethod
    def octahedron_decode(uv: Vector2) -> Self:
        var x = uv.x * 2 - 1
        var y = uv.y * 2 - 1
        var z = 1 - abs(x) - abs(y)
        var t = max(min(-z, Float32(1)), Float32(0))
        return Self(x + (-t if x >= 0 else t), y + (-t if y >= 0 else t), z).normalized()

    def max_axis_index(self) -> Int:
        if self.x < self.y:
            return 2 if self.y < self.z else 1
        return 2 if self.x < self.z else 0

    def min_axis_index(self) -> Int:
        if self.x < self.y:
            return 0 if self.x < self.z else 2
        return 1 if self.y < self.z else 2

    def lerp(self, to: Self, weight: Real) -> Self:
        return self + (to - self) * weight

    def slerp(self, to: Self, weight: Real) -> Self:
        """Turns from one direction to the other, where `lerp` goes straight."""
        var start = self.length()
        var end = to.length()
        if start == 0 or end == 0:
            return self.lerp(to, weight)
        var axis = self.cross(to)
        if axis.length_squared() == 0:
            return self.lerp(to, weight)
        return self.rotated(axis.normalized(), self.angle_to(to) * Float64(weight.value)) * ((start + (end - start) * Float64(weight.value)) / start)

    def cubic_interpolate(self, b: Self, pre_a: Self, post_b: Self, weight: Real) -> Self:
        var t = weight.value
        return (self * 2 + (b - pre_a) * t + (pre_a * 2 - self * 5 + b * 4 - post_b) * (t * t) + (self * 3 - pre_a - b * 3 + post_b) * (t * t * t)) * 0.5

    def cubic_interpolate_in_time(self, b: Self, pre_a: Self, post_b: Self, weight: Real, b_t: Real, pre_a_t: Real, post_b_t: Real) -> Self:
        var end = b_t.value
        var before = pre_a_t.value
        var after = post_b_t.value
        var t = end * weight.value
        var middle = Float32(0.5) if end == 0 else t / end
        var a1 = pre_a.lerp(self, Float32(0) if before == 0 else (t - before) / -before)
        var a2 = self.lerp(b, middle)
        var a3 = b.lerp(post_b, Float32(1) if after == end else (t - end) / (after - end))
        var b1 = a1.lerp(a2, Float32(0) if end == before else (t - before) / (end - before))
        var b2 = a2.lerp(a3, Float32(1) if after == 0 else t / after)
        return b1.lerp(b2, middle)

    def bezier_interpolate(self, control_1: Self, control_2: Self, end: Self, t: Real) -> Self:
        var u = t.value
        var v = 1 - u
        return self * (v * v * v) + control_1 * (v * v * u * 3) + control_2 * (v * u * u * 3) + end * (u * u * u)

    def bezier_derivative(self, control_1: Self, control_2: Self, end: Self, t: Real) -> Self:
        var u = t.value
        var v = 1 - u
        return (control_1 - self) * (3 * v * v) + (control_2 - control_1) * (6 * v * u) + (end - control_2) * (3 * u * u)

    def move_toward(self, to: Self, delta: Real) -> Self:
        var way = to - self
        var length = way.length()
        if length <= Float64(delta.value) or length < CLOSE:
            return to
        return self + way / length * delta

    def project(self, b: Self) -> Self:
        return b * (self.dot(b) / b.length_squared())

    def slide(self, n: Self) -> Self:
        return self - n * self.dot(n)

    def reflect(self, n: Self) -> Self:
        return n * (2 * self.dot(n)) - self

    def bounce(self, n: Self) -> Self:
        return -self.reflect(n)

    def abs(self) -> Self:
        return Self(abs(self.x), abs(self.y), abs(self.z))

    def floor(self) -> Self:
        return Self(floor(self.x), floor(self.y), floor(self.z))

    def ceil(self) -> Self:
        return Self(ceil(self.x), ceil(self.y), ceil(self.z))

    def round(self) -> Self:
        return Self(rounded(self.x), rounded(self.y), rounded(self.z))

    def sign(self) -> Self:
        return Self(sign_of(self.x), sign_of(self.y), sign_of(self.z))

    def min(self, with_: Self) -> Self:
        return Self(min(self.x, with_.x), min(self.y, with_.y), min(self.z, with_.z))

    def minf(self, with_: Real) -> Self:
        return Self(min(self.x, with_.value), min(self.y, with_.value), min(self.z, with_.value))

    def max(self, with_: Self) -> Self:
        return Self(max(self.x, with_.x), max(self.y, with_.y), max(self.z, with_.z))

    def maxf(self, with_: Real) -> Self:
        return Self(max(self.x, with_.value), max(self.y, with_.value), max(self.z, with_.value))

    def clamp(self, min_: Self, max_: Self) -> Self:
        return Self(clamped(self.x, min_.x, max_.x), clamped(self.y, min_.y, max_.y), clamped(self.z, min_.z, max_.z))

    def clampf(self, min_: Real, max_: Real) -> Self:
        return Self(clamped(self.x, min_.value, max_.value), clamped(self.y, min_.value, max_.value), clamped(self.z, min_.value, max_.value))

    def snapped(self, step: Self) -> Self:
        return Self(snapped_to(self.x, step.x), snapped_to(self.y, step.y), snapped_to(self.z, step.z))

    def snappedf(self, step: Real) -> Self:
        return Self(snapped_to(self.x, step.value), snapped_to(self.y, step.value), snapped_to(self.z, step.value))

    def posmod(self, mod: Real) -> Self:
        return Self(positive_mod(self.x, mod.value), positive_mod(self.y, mod.value), positive_mod(self.z, mod.value))

    def posmodv(self, modv: Self) -> Self:
        return Self(positive_mod(self.x, modv.x), positive_mod(self.y, modv.y), positive_mod(self.z, modv.z))

    @staticmethod
    def _godot_type() -> Int32:
        return 9


def divided(a: Int, b: Int) -> Int:
    """Without what is after the point."""
    var whole = abs(a) // abs(b)
    return whole if (a < 0) == (b < 0) else -whole


def snapped_int(a: Int, step: Int) -> Int:
    return a if step == 0 else Int(floor(Float64(a) / Float64(step) + 0.5)) * step


struct Vector2i(Defaultable, ImplicitlyCopyable, Movable, PlainValue):
    comptime ZERO = Self(0, 0)
    comptime ONE = Self(1, 1)
    comptime MIN = Self(-2147483648, -2147483648)
    comptime MAX = Self(2147483647, 2147483647)
    comptime LEFT = Self(-1, 0)
    comptime RIGHT = Self(1, 0)
    comptime UP = Self(0, -1)
    comptime DOWN = Self(0, 1)

    var x: Int32
    var y: Int32

    def __init__(out self):
        self.x = 0
        self.y = 0

    def __init__(out self, x: Int, y: Int):
        self.x = Int32(x)
        self.y = Int32(y)

    def __init__(out self, point: Vector2):
        """Cuts off what is after the point, as Godot does."""
        self.x = Int32(point.x)
        self.y = Int32(point.y)

    def __add__(self, other: Self) -> Self:
        return Self(Int(self.x) + Int(other.x), Int(self.y) + Int(other.y))

    def __iadd__(mut self, other: Self):
        self = self + other

    def __sub__(self, other: Self) -> Self:
        return Self(Int(self.x) - Int(other.x), Int(self.y) - Int(other.y))

    def __isub__(mut self, other: Self):
        self = self - other

    def __mul__(self, other: Self) -> Self:
        return Self(Int(self.x) * Int(other.x), Int(self.y) * Int(other.y))

    def __imul__(mut self, other: Self):
        self = self * other

    def __mul__(self, scale: Int) -> Self:
        return Self(Int(self.x) * scale, Int(self.y) * scale)

    def __rmul__(self, scale: Int) -> Self:
        return self * scale

    def __imul__(mut self, scale: Int):
        self = self * scale

    def __mul__(self, scale: Float64) -> Vector2:
        return Vector2(self) * scale

    def __truediv__(self, other: Self) -> Self:
        """Towards zero, unlike Mojo's `//`."""
        return Self(divided(Int(self.x), Int(other.x)), divided(Int(self.y), Int(other.y)))

    def __truediv__(self, by: Int) -> Self:
        return self / Self(by, by)

    def __truediv__(self, by: Float64) -> Vector2:
        return Vector2(self) / by

    def __itruediv__(mut self, other: Self):
        self = self / other

    def __itruediv__(mut self, by: Int):
        self = self / by

    def __mod__(self, other: Self) -> Self:
        """With the sign of this vector, unlike Mojo's `%` for numbers."""
        return self - self / other * other

    def __mod__(self, by: Int) -> Self:
        return self % Self(by, by)

    def __neg__(self) -> Self:
        return Self(-Int(self.x), -Int(self.y))

    def __eq__(self, other: Self) -> Bool:
        return self.x == other.x and self.y == other.y

    def __ne__(self, other: Self) -> Bool:
        return not self == other

    def __lt__(self, other: Self) -> Bool:
        """By x, and then by y, as Godot sorts them."""
        return self.y < other.y if self.x == other.x else self.x < other.x

    def __le__(self, other: Self) -> Bool:
        return self < other or self == other

    def __gt__(self, other: Self) -> Bool:
        return other < self

    def __ge__(self, other: Self) -> Bool:
        return other <= self

    def length_squared(self) -> Int:
        return Int(self.x) * Int(self.x) + Int(self.y) * Int(self.y)

    def length(self) -> Float64:
        return sqrt(Float64(self.length_squared()))

    def distance_squared_to(self, to: Self) -> Int:
        return (to - self).length_squared()

    def distance_to(self, to: Self) -> Float64:
        return (to - self).length()

    def aspect(self) -> Float64:
        return Float64(self.x) / Float64(self.y)

    def max_axis_index(self) -> Int:
        return 1 if self.x < self.y else 0

    def min_axis_index(self) -> Int:
        return 0 if self.x < self.y else 1

    def abs(self) -> Self:
        return Self(abs(Int(self.x)), abs(Int(self.y)))

    def sign(self) -> Self:
        return Self((1 if self.x > 0 else -1 if self.x < 0 else 0), (1 if self.y > 0 else -1 if self.y < 0 else 0))

    def min(self, with_: Self) -> Self:
        return Self(min(Int(self.x), Int(with_.x)), min(Int(self.y), Int(with_.y)))

    def mini(self, with_: Int) -> Self:
        return Self(min(Int(self.x), with_), min(Int(self.y), with_))

    def max(self, with_: Self) -> Self:
        return Self(max(Int(self.x), Int(with_.x)), max(Int(self.y), Int(with_.y)))

    def maxi(self, with_: Int) -> Self:
        return Self(max(Int(self.x), with_), max(Int(self.y), with_))

    def clamp(self, min_: Self, max_: Self) -> Self:
        return self.max(min_).min(max_)

    def clampi(self, min_: Int, max_: Int) -> Self:
        return self.maxi(min_).mini(max_)

    def snapped(self, step: Self) -> Self:
        return Self(snapped_int(Int(self.x), Int(step.x)), snapped_int(Int(self.y), Int(step.y)))

    def snappedi(self, step: Int) -> Self:
        return Self(snapped_int(Int(self.x), step), snapped_int(Int(self.y), step))

    @staticmethod
    def _godot_type() -> Int32:
        return 6


struct Vector3i(Defaultable, ImplicitlyCopyable, Movable, PlainValue):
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

    @staticmethod
    def _godot_type() -> Int32:
        return 10


struct Vector4(Defaultable, ImplicitlyCopyable, Movable, PlainValue):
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

    @staticmethod
    def _godot_type() -> Int32:
        return 12


struct Vector4i(Defaultable, ImplicitlyCopyable, Movable, PlainValue):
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

    @staticmethod
    def _godot_type() -> Int32:
        return 13


struct Color(Defaultable, ImplicitlyCopyable, Movable, PlainValue):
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

    @staticmethod
    def _godot_type() -> Int32:
        return 20


struct Quaternion(Defaultable, ImplicitlyCopyable, Movable, PlainValue):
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

    @staticmethod
    def _godot_type() -> Int32:
        return 15


struct Rect2(Defaultable, ImplicitlyCopyable, Movable, PlainValue):
    var position: Vector2
    var size: Vector2

    def __init__(out self):
        self.position = Vector2()
        self.size = Vector2()

    def __init__(out self, position: Vector2, size: Vector2):
        self.position = position
        self.size = size

    @staticmethod
    def _godot_type() -> Int32:
        return 7


struct Rect2i(Defaultable, ImplicitlyCopyable, Movable, PlainValue):
    var position: Vector2i
    var size: Vector2i

    def __init__(out self):
        self.position = Vector2i()
        self.size = Vector2i()

    def __init__(out self, position: Vector2i, size: Vector2i):
        self.position = position
        self.size = size

    @staticmethod
    def _godot_type() -> Int32:
        return 8


struct Transform2D(Defaultable, ImplicitlyCopyable, Movable, PlainValue):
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

    @staticmethod
    def _godot_type() -> Int32:
        return 11


struct Plane(Defaultable, ImplicitlyCopyable, Movable, PlainValue):
    var normal: Vector3
    var d: Float32

    def __init__(out self):
        self.normal = Vector3()
        self.d = 0

    def __init__(out self, normal: Vector3, d: Float32):
        self.normal = normal
        self.d = d

    @staticmethod
    def _godot_type() -> Int32:
        return 14


struct AABB(Defaultable, ImplicitlyCopyable, Movable, PlainValue):
    var position: Vector3
    var size: Vector3

    def __init__(out self):
        self.position = Vector3()
        self.size = Vector3()

    def __init__(out self, position: Vector3, size: Vector3):
        self.position = position
        self.size = size

    @staticmethod
    def _godot_type() -> Int32:
        return 16


struct Basis(Defaultable, ImplicitlyCopyable, Movable, PlainValue):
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

    @staticmethod
    def _godot_type() -> Int32:
        return 17


struct Transform3D(Defaultable, ImplicitlyCopyable, Movable, PlainValue):
    var basis: Basis
    var origin: Vector3

    def __init__(out self):
        self.basis = Basis()
        self.origin = Vector3()

    def __init__(out self, basis: Basis, origin: Vector3):
        self.basis = basis
        self.origin = origin

    @staticmethod
    def _godot_type() -> Int32:
        return 18


struct Projection(Defaultable, ImplicitlyCopyable, Movable, PlainValue):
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

    @staticmethod
    def _godot_type() -> Int32:
        return 19


struct RID(Defaultable, ImplicitlyCopyable, Movable, PlainValue):
    var id: UInt64

    def __init__(out self):
        self.id = 0

    @staticmethod
    def _godot_type() -> Int32:
        return 23
