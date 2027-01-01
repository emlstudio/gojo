from game.nodes import ValuesNode
from std.time import perf_counter_ns

from godot import *


def through[T: GodotValue](value: Variant) -> Variant:
    """The value after being a T, or null if it isn't one."""
    var typed = value.get[T]()
    if typed:
        return Variant(typed.value())
    return Variant()


struct Values(Script):
    var node: Node2D
    var log: String
    var sent: Signal[Variant, List[String], Dictionary, Color]

    def echo(self, value: Variant) -> Variant:
        return value

    def typed(self, value: Variant) -> Variant:
        var name = value.type_name()
        if name == "bool":
            return through[Bool](value)
        if name == "int":
            return through[Int](value)
        if name == "float":
            return through[Float64](value)
        if name == "String":
            return through[String](value)
        if name == "Vector2":
            return through[Vector2](value)
        if name == "Vector2i":
            return through[Vector2i](value)
        if name == "Rect2":
            return through[Rect2](value)
        if name == "Rect2i":
            return through[Rect2i](value)
        if name == "Vector3":
            return through[Vector3](value)
        if name == "Vector3i":
            return through[Vector3i](value)
        if name == "Transform2D":
            return through[Transform2D](value)
        if name == "Vector4":
            return through[Vector4](value)
        if name == "Vector4i":
            return through[Vector4i](value)
        if name == "Plane":
            return through[Plane](value)
        if name == "Quaternion":
            return through[Quaternion](value)
        if name == "AABB":
            return through[AABB](value)
        if name == "Basis":
            return through[Basis](value)
        if name == "Transform3D":
            return through[Transform3D](value)
        if name == "Projection":
            return through[Projection](value)
        if name == "Color":
            return through[Color](value)
        if name == "RID":
            return through[RID](value)
        if name == "Dictionary":
            return through[Dictionary](value)
        if name == "Callable":
            return through[Callable](value)
        return Variant("no such type")

    def node_in(self, value: Variant) -> Variant:
        return through[Node2D](value)

    def texts_in(self, value: Variant) -> Variant:
        return through[List[String]](value)

    def text_in(self, value: Variant) -> Variant:
        return through[String](value)

    def whole(self, value: Variant) -> Int:
        return value.get[Int]().or_else(-1)

    def is_nothing(self, value: Variant) -> Bool:
        return value.is_null()

    def change(self, shared: Dictionary, own: List[Int]):
        var mine = own.copy()
        mine.append(9)
        shared["mojo"] = len(mine)

    def look(self, d: Dictionary) -> String:
        var out = String(len(d), " ", "a" in d, " ", "z" in d, " ", d.get[Int]("a").or_else(0), " ", d.get[Int]("z").or_else(7), " ", d.get[Int]("text").or_else(8))
        d.erase("a")
        return String(out, " ", len(d), " ", d.keys()[0].get[String]().value(), " ", d["text"].type_name())

    def make(self) -> Dictionary:
        var d = Dictionary()
        d["list"] = [1, "a", [2.5]]
        d["nothing"] = Variant()
        d[3] = Vector2(1, 2)
        d["me"] = self.node
        var words: List[String] = ["x", "é"]
        d["words"] = words
        var inner = Dictionary()
        inner["deep"] = True
        d["inner"] = inner
        return d

    def big(self, places: List[Vector2]) -> List[Vector2]:
        return places.copy()

    def carry(self, count: Int) -> List[Float64]:
        """How many milliseconds points take to Godot and back, and whether they arrived."""
        var points = List[Vector3](capacity=count)
        for i in range(count):
            points.append(Vector3(i, -i, 0.5))
        var mesh = NavigationMesh.new()
        var start = perf_counter_ns()
        mesh.set_vertices(points)
        var there = perf_counter_ns()
        var back = mesh.get_vertices()
        var end = perf_counter_ns()
        return [Float64(there - start) / 1e6, Float64(end - there) / 1e6, 1.0 if len(back) == count and back[count - 1] == points[count - 1] else 0.0]

    def packed(self) -> List[Variant]:
        var whole: List[Int32] = [1, -2]
        var half: List[Float32] = [0.5, -1.5]
        return [
            PackedByteArray([1, 255]),
            PackedInt32Array([1, -2]),
            PackedInt32Array(whole),
            PackedInt64Array([1, -2]),
            PackedFloat32Array([0.5, -1.5]),
            PackedFloat32Array(half),
            PackedFloat64Array([0.5, -1.5]),
            PackedStringArray(["a", "é"]),
            PackedVector2Array([Vector2(1, 2)]),
            PackedVector3Array([Vector3(1, 2, 3)]),
            PackedVector4Array([Vector4(1, 2, 3, 4)]),
            PackedColorArray([Color(1, 0, 0, 1)]),
            PackedVector3Array(List[Vector3]()),
        ]

    def sums(self, all: List[Variant]) -> List[Float64]:
        """Of each list of numbers, as every kind that fits."""
        var out = List[Float64]()
        for list in all:
            if list.type_name() == "PackedFloat32Array" or list.type_name() == "PackedFloat64Array":
                var a: Float64 = 0
                for x in list.get[List[Float64]]().value():
                    a += x
                for x in list.get[List[Float32]]().value():
                    a += Float64(x)
                out.append(a)
            else:
                var a = 0
                for x in list.get[List[Int]]().value():
                    a += x
                for x in list.get[List[Int32]]().value():
                    a += Int(x)
                out.append(Float64(a))
        return out^

    def surface(self) -> ArrayMesh:
        var arrays = List[Variant](length=13, fill=Variant())
        arrays[0] = PackedVector3Array([Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(0, 1, 0)])
        arrays[3] = PackedColorArray([Color(1, 0, 0, 1), Color(0, 1, 0, 1), Color(0, 0, 1, 1)])
        arrays[12] = PackedInt32Array([0, 1, 2])
        var mesh = ArrayMesh.new()
        mesh.add_surface_from_arrays(3, arrays)
        return mesh

    def fade(self) -> Gradient:
        var gradient = Gradient.new()
        gradient.set_offsets([0, 0.25, 1])
        gradient.set_colors([Color(1, 0, 0, 1), Color(0, 1, 0, 1), Color(0, 0, 1, 1)])
        return gradient

    def bytes(self, data: List[UInt8]) -> List[UInt8]:
        return data.copy()

    def nodes(self, all: List[Node]) -> List[Node]:
        return all.copy()

    def churn(self, shared: Dictionary, skin: Texture2D):
        for i in range(10000):
            var d = Dictionary()
            d["skin"] = skin
            var copy = d
            copy["n"] = i
            var v: Variant = d
            var w = v
            var list: List[Variant] = [v, w, skin]
            shared["last"] = list^

    def hold(self, skin: Texture2D) -> Dictionary:
        var d = Dictionary()
        d["skin"] = skin
        return d

    def give_back(self, skins: List[Texture2D]) -> Dictionary:
        return Dictionary()

    def lost(self, skin: Texture2D) -> Int:
        """Nobody gets what is passed here."""
        var skins: List[Texture2D] = [skin]
        var loose = Signal[List[Texture2D]]()
        loose.emit(skins)
        var given = ValuesNode().give_back(skins)
        given["works"] = 1
        return len(given)

    def listen(self, source: Node2D):
        self.on_path("")
        source.connect("went", "on_path")

    def on_path(self, path: String):
        if path != "":
            self.node.set_name(path.replace("/", "_"))

    def later(self) -> Callable:
        return Callable("on_done")

    def on_done(mut self, a: Int):
        self.log += String("done ", a, " ")

    def send(self):
        var d = Dictionary()
        d["k"] = 1
        var words: List[String] = ["a", "b"]
        self.sent.emit(Variant("x"), words, d, Color(1, 0, 0, 1))
