from godot import *


struct Looper(Script):
    """Its own signal sets it off again, without end."""

    var node: Node2D
    var again: Signal[Int]
    var rounds: Int
    var sent: Int

    def ready(mut self):
        self.node.connect("again", "on_again")

    def begin(mut self):
        self.again.emit(1)

    def on_again(mut self, n: Int):
        self.rounds += 1
        self.again.emit(n + 1)

    def on_sent(mut self):
        self.sent += 1

    def many(mut self):
        """A lot of calls, but with an end."""
        for _ in range(150000):
            _ = self.node.call("on_sent")
