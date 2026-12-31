from godot import *


struct Presser(Script):
    var node: Node2D
    var presses: Int

    def __init__(out self):
        self.node = Node2D()
        self.presses = 0

    def _on_button_pressed(mut self):
        self.presses += 1
