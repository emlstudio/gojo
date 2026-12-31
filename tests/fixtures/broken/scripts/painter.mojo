from godot import *


struct Painter(ToolScript):
    var node: Node2D
    var size: Int
    var tint: Color
    var onto: List[Label]
    var width: Int

    def __init__(out self):
        self.node = Node2D()
        self.size = 0
        self.tint = Color()
        self.onto = []
        self.width = 4

    def ready(mut self):
        self.node.set_meta("size", self.size)
