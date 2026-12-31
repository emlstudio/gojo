from godot import *
from std.ffi import external_call


struct Bad(Script):
    var node: Node2D

    def __init__(out self):
        self.node = Node2D()
        # Dies as a crash does, but without macOS showing a window about it.
        _ = external_call["kill", Int32](external_call["getpid", Int32](), Int32(9))
