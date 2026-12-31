from godot import *


struct Fields(Script):
    var node: Node2D
    var numbers: List[Int]
    var words: List[String]
    var places: List[Vector2]
    var tints: List[Color]
    var skins: List[Texture2D]
    var targets: List[Node2D]
    var rows: List[List[Int]]
    var data: List[UInt8]
    var stats: Dictionary
    var tint: Color
    var cell: Vector2i
    var spot: Vector3
    var area: Rect2
    var turn: Transform3D
    var _seen: List[Int]
    var _any: Variant
    var _calls: Callable

    def __init__(out self):
        self.node = Node2D()
        self.numbers = [1, 2]
        self.words = ["a", "\"é\""]
        self.places = [Vector2(1, 0.1)]
        self.tints = List[Color]()
        self.skins = List[Texture2D]()
        self.targets = List[Node2D]()
        self.rows = List[List[Int]]()
        self.rows.append([3])
        self.data = [7, 255]
        self.stats = Dictionary()
        self.tint = Color(0.1, 0.2, 0.3, 1)
        self.cell = Vector2i(3, -4)
        self.spot = Vector3(1, 2, 3)
        self.area = Rect2(Vector2(1, 2), Vector2(3, 4))
        self.turn = Transform3D()
        self._seen = List[Int]()
        self._any = Variant()
        self._calls = Callable()

    def fill(mut self):
        self._seen.append(5)
        self._any = "kept"
        self._calls = Callable("fill")
        self.stats["hp"] = 3

    def seen(self) -> Int:
        return len(self._seen) + len(self.numbers) * 10
