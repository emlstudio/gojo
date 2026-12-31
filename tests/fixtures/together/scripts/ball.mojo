from godot import *
from game.nodes import MainNode


struct Ball(Script):
    var node: Area2D
    var main: MainNode
    var side: Int
    var log: String

    def __init__(out self):
        self.node = Area2D()
        self.main = MainNode()
        self.side = 0
        self.log = ""

    def serve(mut self, side: Int, speed: Float64 = 2.5):
        self.side = side
        self.log += String("serve ", side, " ", speed, " ")

    def hits(self) -> Int:
        return 7

    def title(self) -> String:
        return "ballé"

    def skin(self) -> GradientTexture2D:
        return GradientTexture2D.new()

    def follow(mut self, other: MainNode, at: Vector2):
        self.log += String(other.get_name(), " ", at.x, " ")

    def ask(mut self):
        self.log += "ask "
        self.main.answer()
        self.log += "asked "
