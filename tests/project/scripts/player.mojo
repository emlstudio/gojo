from std.math import sin

from godot import *


struct Player(Script):
    var node: Sprite2D
    var speed: Float64
    var _time: Float64

    def __init__(out self):
        self.node = Sprite2D()
        self.speed = 5.0
        self._time = 0.0

    def process(mut self, delta: Float64):
        self._time += delta
        self.node.set_position(Vector2(sin(self._time) * self.speed, 0))
