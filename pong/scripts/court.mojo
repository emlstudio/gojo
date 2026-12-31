from godot import *


struct Court(ToolScript):
    """Draws the line down the middle, in the editor too."""

    var node: Node2D
    var dash: Float64
    var gap: Float64

    def __init__(out self):
        self.node = Node2D()
        self.dash = 16
        self.gap = 16

    def draw(mut self):
        var y = 0.0
        while y < 648:
            self.node.draw_line(Vector2(576, y), Vector2(576, min(y + max(self.dash, 1), 648)), Color(1, 1, 1, 0.25), 4)
            y += max(self.dash, 1) + max(self.gap, 0)
