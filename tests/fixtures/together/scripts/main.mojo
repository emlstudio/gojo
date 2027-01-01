from std.time import perf_counter_ns

from godot import *
from game.nodes import BallNode, MainNode


struct Main(Script):
    var node: Node2D
    var ball: BallNode
    var log: String

    def __init__(out self):
        self.node = Node2D()
        self.ball = BallNode()
        self.log = ""

    def play(mut self):
        self.ball.serve(1)
        self.ball.set_position(Vector2(3, 4))
        self.log = String(self.ball.hits(), " ", self.ball.title(), " ", self.ball.skin().get_width())
        self.ball.follow(self.node.cast[MainNode]().value(), Vector2(5, 6))

    def serve(mut self):
        self.ball.serve(2)

    def faster(mut self):
        self.ball.speed += 10

    def fields(mut self) -> String:
        self.ball.speed = 4
        self.ball.speed *= 2
        self.ball.words.append("é")
        self.ball.home = Vector2(1, 2)
        var skin = GradientTexture2D.new()
        skin.set_width(9)
        self.ball.skins = [skin.cast[Texture2D]().value()]
        return String(self.ball.speed, " ", len(self.ball.words), self.ball.words[1], " ", self.ball.home.y, " ", self.ball.skins[0].get_width(), " ", self.ball.main.log, " ", self.ball.id)

    def time_fields(self, count: Int) -> Float64:
        """Nanoseconds for reading a field and setting it."""
        var start = perf_counter_ns()
        for i in range(count):
            self.ball.speed = self.ball.speed + 1
        return Float64(perf_counter_ns() - start) / Float64(count)

    def answer(mut self):
        self.ball.serve(3, 4.0)
        self.log = String(self.ball.hits())
