from godot import *


struct Grid(ToolScript):
    var node: Node2D
    var size: Int
    var friend: Node2D
    var _frames: Int

    def __init__(out self):
        self.node = Node2D()
        self.size = 3
        self.friend = Node2D()
        self._frames = 0

    def enter_tree(mut self):
        self.node.set_meta("entered", String(self.node.get_meta("entered", "").get[String]().or_else(""), "enter " if not self.node.has_meta("readied") else "late "))

    def ready(mut self):
        self.node.set_meta("readied", self.node.get_meta("readied", 0).get[Int]().or_else(0) + 1)
        self.node.set_meta("in_editor", Engine.is_editor_hint())

    def process(mut self, delta: Float64):
        self._frames += 1
        self.node.set_meta("frames", self._frames)
        self.node.set_meta("version", 1)

    def draw(mut self):
        self.node.set_meta("drawn", self.size)
