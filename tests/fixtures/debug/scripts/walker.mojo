from godot import *


def doubled(n: Int) -> Int:
    return n * 2


comptime MOST = doubled(50)  # which runs in the compiler


struct Pace:
    var length: Float64

    def __init__(out self, length: Float64):
        self.length = length

    def twice(self) -> Float64:
        return self.length * 2.0  # IN PACE


struct Walker(Script):
    var node: Node2D
    var steps: Int
    var title: String
    var _pace: Pace

    def __init__(out self):
        self.node = Node2D()
        self.steps = 0
        self.title = "none"
        self._pace = Pace(1.5)

    def walk(mut self, count: Int):
        """Goes on
        for a while."""
        self.title = "walking"  # FIRST
        for i in range(count):
            self.steps += 1  # LOOP
        if self.steps > MOST:
            self.steps = 0
        elif (self.steps >
                2):
            self.move(self._pace.twice())  # CALL
        self.title = "done"  # AFTER

    def move(mut self, distance: Float64):
        self.node.set_position(Vector2(distance, 0.0))  # MOVE

    def risky(mut self):
        try:
            self.fail()
        except e:
            self.title = "failed"  # CAUGHT

    def fail(mut self) raises:
        raise "no"
