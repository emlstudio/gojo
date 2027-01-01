from godot import *


struct Speaker(Script):
    var node: Node2D
    var log: String
    var scored: Signal[Int]
    var said: Signal[Bool, Int, Float64, String, Vector2]
    var gave: Signal[Node2D, GradientTexture2D]
    var over: Signal[]
    var vanish: Bool

    def __init__(out self):
        self.node = Node2D()
        self.log = ""
        self.scored = Signal[Int]()
        self.said = Signal[Bool, Int, Float64, String, Vector2]()
        self.gave = Signal[Node2D, GradientTexture2D]()
        self.over = Signal[]()
        self.vanish = False

    def begin(mut self):
        self.log += "begin "
        self.scored.emit(4)
        self.log += String(self.node.get_child(0).cast[Node2D]().value().get_position().x) + " end "

    def hear(mut self):
        self.node.get_child(0).connect("poked", "on_poked")

    def on_poked(mut self, number: Int):
        self.log += "poked" + String(number) + " "

    def say(self):
        self.said.emit(True, 3, 2.5, "é", Vector2(1, 2))
        self.gave.emit(self.node, GradientTexture2D.new())
        self.over.emit()

    def process(mut self, delta: Float64):
        if self.vanish:
            self.vanish = False
            self.node.get_node("../Bell").cast[Node2D]().value().set_visible(False)

    def rotation(self) -> Int:
        """Also the name of a property of its node."""
        return 7

    def count(self) -> Int:
        self.scored.emit(5)
        return 7
