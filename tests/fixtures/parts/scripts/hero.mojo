from godot import *
from .stats import Stats


struct Hero(Script):
    var node: Node2D
    var stats: Stats
    var _own: Stats
    var speed: Float64

    def __init__(out self):
        self.node = Node2D()
        self.stats = Stats(100)
        self._own = Stats(5)
        self.speed = 1.0

    def total(self) -> Float64:
        return Float64(self.stats.health + len(self.stats.spots) + self.stats._seen) + self.stats.armor.weight

    def hit(mut self):
        self.stats.health -= 1
        self.stats._seen += 1
