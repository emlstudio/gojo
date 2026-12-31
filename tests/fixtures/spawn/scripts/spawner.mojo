from godot import *


struct Spawner(Script):
    var node: Node2D
    var readies: Int

    def __init__(out self):
        self.node = Node2D()
        self.readies = 0

    def ready(mut self):
        self.readies += 1
        # The test answers this by adding children that have scripts too.
        self.node.set_visible(False)
