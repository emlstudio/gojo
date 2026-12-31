from std.math import inf

from godot import *


struct Probe(Script):
    var node: Node2D
    var name: String
    var kids: Int
    var kid_is_sprite: Bool
    var kid_is_timer: Bool
    var ticks: Int
    var refs_before: Int
    var refs_after: Int
    var path: String
    var nearest: Float64
    var bounds: Vector2
    var odd: String
    var _kid: Node2D
    var _frames: Int

    def __init__(out self):
        self.node = Node2D()
        self.name = ""
        self.kids = 0
        self.kid_is_sprite = False
        self.kid_is_timer = True
        self.ticks = 0
        self.refs_before = 0
        self.refs_after = 0
        self.path = ""
        self.nearest = inf[DType.float64]()
        self.bounds = Vector2(-inf[DType.float64](), 1)
        self.odd = "bell \x07 end"
        self._kid = Node2D()
        self._frames = 0

    def ready(mut self):
        self.node.set_position(Vector2(3, 4))
        self.node.set_position(self.node.get_position() * 2)
        var sprite = Sprite2D.new()
        sprite.set_name("Möwe 🌊")
        self.node.add_child(sprite)
        self.name = sprite.get_name()
        self.kids = self.node.get_child_count()
        var kid = self.node.get_child(0)
        self.kid_is_sprite = Bool(kid.cast[Sprite2D]())
        self.kid_is_timer = Bool(kid.cast[Timer]())
        self._kid = kid.cast[Node2D]().value()
        self.ticks = Engine.get_physics_ticks_per_second()
        self.path = String(self.node.get_path())

        var random = RandomNumberGenerator.new()
        self.refs_before = random.get_reference_count()
        var copies = List[RandomNumberGenerator]()
        for _ in range(1000):
            copies.append(random)
        copies.clear()
        self.refs_after = random.get_reference_count()

    def process(mut self, delta: Float64):
        self._frames += 1
        if self._frames == 1:
            self._kid.free()
        elif self._frames == 4:
            if not self._kid.is_valid():
                self.name = self._kid.get_name()
