from godot import *


struct Player(Script):
    var node: Node2D
    var speed: Float64
    var title: String
    var _time: Float64

    def __init__(out self):
        self.node = Node2D()
        self.speed = 5.0
        self.title = "gull"
        self._time = 0.0

    def process(mut self, delta: Float64):
        self._time += delta * self.speed * 100
