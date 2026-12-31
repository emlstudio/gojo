from godot import *


struct Waiter(Script):
    var node: Node2D
    var done: Int

    def start(mut self):
        Godot.after(0.2, self.node, "finish")

    def finish(mut self):
        self.done += 1

    def wrong(self):
        Godot.after(0.1, self.node, "fnish")

    def more(self):
        Godot.after(0.1, self.node, "takes")

    def takes(self, n: Int):
        pass
