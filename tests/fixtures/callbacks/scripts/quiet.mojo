from godot import *


struct Quiet(Script):
    var node: Node2D
    var beats: Int
    var draws: Int

    def ready(mut self):
        pass
