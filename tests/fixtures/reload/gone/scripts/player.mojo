from godot import *


struct Player(Script):
    var node: Sprite2D
    var speed: Float64
    var title: String
    var _time: Float64
    var _readies: Int

    def __init__(out self):
        self.node = Sprite2D()
        self.speed = 5.0
        self.title = "gull"
        self._time = 0.0
        self._readies = 0

    def ready(mut self):
        self._readies += 1

    def process(mut self, delta: Float64):
        self._time += delta
        self.node.set_position(Vector2(4.0, 0.0))
