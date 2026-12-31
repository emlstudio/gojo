from godot import *


struct Misfit(Script):
    """Its own method has the name of one of Godot's, with other arguments."""

    var node: Button
    var got: Int

    def pressed(mut self, times: Int):
        self.got += times
