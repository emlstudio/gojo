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

    def answer(mut self):
        self.ball.serve(3, 4.0)
        self.log = String(self.ball.hits())
