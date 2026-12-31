from godot import *


struct Plain(Script):
    var node: Node2D
    var speed: Float64
    var friend: Node2D

    def __init__(out self):
        self.node = Node2D()
        self.speed = 5.0
        self.friend = Node2D()

    def ready(mut self):
        self.node.set_meta("readied", 1)

    def process(mut self, delta: Float64):
        self.node.set_meta("speed", self.speed)
