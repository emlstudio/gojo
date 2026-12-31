from godot import *


struct Quiet(Script):
    var node: Node2D
    var beats: Int
    var draws: Int

    def __init__(out self):
        self.node = Node2D()
        self.beats = 0
        self.draws = 0

    def ready(mut self):
        pass
