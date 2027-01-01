from godot import *
from game.nodes import StatsNode


struct Hero(Script):
    var node: Node
    var stats: StatsNode
    var any: Resource

    def hit(self) -> Int:
        return self.stats.damage(3)

    def take(mut self, path: String):
        """Only this script has what it loads here."""
        self.stats = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE).cast[StatsNode]().value()

    def keep_self_of(mut self, other: StatsNode):
        self.any = other.me()

    def same(self, other: Resource) -> Bool:
        return self.stats.instance_id() == other.instance_id()

    def drop(mut self):
        self.stats = StatsNode()
        self.any = Resource()
