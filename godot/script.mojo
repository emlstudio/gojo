trait Script(Defaultable, Deinitable, Movable):
    """A script attached to a node. It needs a `node` field, whose type says which
    nodes it can be attached to."""

    def ready(mut self):
        """Called once, when the node has entered the scene."""
        pass

    def process(mut self, delta: Float64):
        """Called every frame, with the seconds since the last one."""
        pass
