from godot import *


struct Keeper(Script):
    """An autoload."""

    var node: Node
    var coins: Int

    def ready(mut self):
        self.coins = 3

    def spend(mut self) -> Int:
        self.coins -= 1
        return self.coins
