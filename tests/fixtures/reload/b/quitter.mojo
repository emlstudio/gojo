from godot import *


struct Quitter(Script):
    var node: Node2D

    def __init__(out self):
        self.node = Node2D()

    def process(mut self, delta: Float64):
        self.node.free()
        self.node.set_position(Vector2(9.0, 9.0))
