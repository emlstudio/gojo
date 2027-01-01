from godot import *
from game.nodes import StatsNode


struct Stats(Script):
    var node: Resource
    var health: Int
    var title: String
    var next: StatsNode
    var bag: List[StatsNode]
    var hurt: Signal[Int]

    def __init__(out self):
        self.node = Resource()
        self.health = 10
        self.title = "none"
        self.next = StatsNode()
        self.bag = []
        self.hurt = Signal[Int]()

    def damage(mut self, by: Int) -> Int:
        self.hurt.emit(by)
        self.health -= by
        self.node.emit_changed()
        return self.health

    def me(self) -> Resource:
        return self.node
