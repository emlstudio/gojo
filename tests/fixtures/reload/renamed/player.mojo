from godot import *


struct Player(Script):
    var node: Sprite2D
    var pace: Float64
    var title: Int
    var _time: Float64
    var _readies: Int

    def __init__(out self):
        self.node = Sprite2D()
        self.pace = 7.0
        self.title = 3
        self._time = 0.0
        self._readies = 0

    def ready(mut self):
        self._readies += 1

    def process(mut self, delta: Float64):
        self._time += delta
        self.node.set_position(Vector2(3.0, 0.0))
