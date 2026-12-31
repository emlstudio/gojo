from godot import *


struct Painter(ToolScript):
    var node: Node2D
    var size: Int

    def ready(mut self):
        self.node.set_meta("size", self.size)
