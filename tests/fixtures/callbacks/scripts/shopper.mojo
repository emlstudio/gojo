from godot import *
from game.nodes import KeeperNode


struct Shopper(Script):
    var node: Node2D
    var left: Int

    def ready(mut self):
        self.left = self.node.get_node("/root/Keeper").cast[KeeperNode]().value().spend()
