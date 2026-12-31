from .generated.classes import InputEvent


trait Script(Defaultable, Deinitable, Movable):
    """A script attached to a node. It needs a `node` field, whose type says which
    nodes it can be attached to. Godot calls the methods below, in scripts that have them."""

    def ready(mut self):
        """Called once, when the node has entered the scene."""
        pass

    def process(mut self, delta: Float64):
        """Called every frame, with the seconds since the last one."""
        pass

    def physics_process(mut self, delta: Float64):
        """Called at a steady rate, normally 60 times a second. For moving things that collide."""
        pass

    def unhandled_input(mut self, event: InputEvent):
        """Called for each key, click and so on that the user interface didn't use."""
        pass

    def draw(mut self):
        """Called when the node has to be drawn, once unless `queue_redraw` asks for more."""
        pass
