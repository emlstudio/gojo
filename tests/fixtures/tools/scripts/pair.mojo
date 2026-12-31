from godot import *
from game.nodes import PairNode


struct Pair(ToolScript):
    """Two of these greet each other as soon as they are ready."""

    var node: Node2D
    var other: PairNode
    var save: Dictionary
    var _secret: Dictionary

    def __init__(out self):
        self.node = Node2D()
        self.other = PairNode()
        self.save = Dictionary()
        self.save["a"] = 1
        self._secret = Dictionary()
        self._secret["b"] = 2

    def ready(mut self):
        var tree = self.node.get_tree()
        tree.set_meta("order", tree.get_meta("order", "").get[String]().or_else("") + self.node.get_name())
        self.node.set_meta("items", len(self.save) + len(self._secret))
        self.other.greet()

    def greet(mut self):
        self.node.set_meta("greeted", self.node.get_meta("greeted", 0).get[Int]().or_else(0) + 1)
