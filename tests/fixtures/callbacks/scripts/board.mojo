from godot import *


struct Board(Script):
    var node: Control
    var clicks: Int

    def gui_input(mut self, event: InputEvent):
        if event.cast[InputEventMouseButton]() and event.is_pressed():
            self.clicks += 1
