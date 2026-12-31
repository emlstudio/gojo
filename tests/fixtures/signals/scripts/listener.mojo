from godot import *


struct Listener(Script):
    var node: Node2D
    var log: String
    var seen: Int
    var poked: Signal[Int]

    def __init__(out self):
        self.node = Node2D()
        self.log = ""
        self.seen = 0
        self.poked = Signal[Int]()

    def ready(mut self):
        self.node.connect("visibility_changed", "on_seen")

    def listen(mut self, other: Node2D):
        other.connect("scored", "on_scored")
        other.connect("said", "on_said")
        other.connect("gave", "on_gave")
        other.connect("over", "on_over")

    def leave(mut self, other: Node2D):
        other.disconnect("over", "on_over")

    def on_seen(mut self):
        self.seen += 1

    def on_scored(mut self, number: Int):
        self.node.set_position(Vector2(Float32(number), 0))
        for i in range(3):
            self.poked.emit(i)

    def on_said(mut self, a: Bool, b: Int, c: Float64, d: String, e: Vector2):
        self.log += String(a, " ", b, " ", c, " ", d, " ", e.y, " ")

    def on_gave(mut self, who: Node2D, what: GradientTexture2D):
        self.log += String(who.get_name(), " ", what.get_width(), " ")

    def on_over(mut self):
        self.log += "over "

    def takes_text(mut self, text: String):
        pass

    def wrong(mut self, which: Int, other: Node2D):
        if which == 0:
            self.node.connect("visibility_changed", "on_nothing")
        elif which == 1:
            other.connect("scored", "takes_text")
        elif which == 2:
            other.connect("scored", "on_over")
        else:
            other.connect("nothing", "on_over")
