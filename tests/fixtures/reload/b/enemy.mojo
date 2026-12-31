from godot import *


struct Enemy(Script):
    var node: Node2D

    def __init__(out self):
        self.node = Node2D()

    def process(mut self, delta: Float64):
        var p = self.node.get_position()
        self.node.set_position(Vector2(p.x + 1, p.y))
