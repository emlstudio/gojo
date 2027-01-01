from godot import *
from game.nodes import MainNode


struct Ball(Script):
    var node: Area2D
    var main: MainNode
    var side: Int
    var log: String
    var speed: Float64
    var words: List[String]
    var home: Vector2
    var skins: List[Texture2D]
    var id: Int

    def __init__(out self):
        self.node = Area2D()
        self.main = MainNode()
        self.side = 0
        self.log = ""
        self.speed = 1.5
        self.words = ["a"]
        self.home = Vector2()
        self.skins = []
        self.id = 7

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

    def let_change(mut self):
        """The other script changes speed while this one is busy."""
        var before = self.speed
        self.main.faster()
        self.log = String(before, " ", self.speed, " ")
