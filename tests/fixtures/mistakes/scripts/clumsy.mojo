from godot import *
from std.os import abort


struct Clumsy(Script):
    var node: Node2D
    var items: List[Int]
    var count: Int
    var speed: Float64
    var poked: Signal[Int]

    def __init__(out self):
        self.node = Node2D()
        self.items = [1, 2, 3]
        self.count = 0
        self.speed = 1.0
        self.poked = Signal[Int]()

    def read(mut self, at: Int) -> Int:
        self.count += 1
        return self.items[at]  # READ

    def no_value(mut self):
        var nothing = Optional[Int]()
        self.count = nothing.value()  # VALUE

    def give_up(self):
        abort("enough")  # ABORT

    def deeper(mut self, n: Int) -> Int:
        self.count += 1
        return self.deeper(n + 1) * 2 + self.count

    def poke(mut self):
        self.poked.emit(99)
        self.count = 50

    def on_poked(mut self, at: Int):
        self.count = self.items[at]  # POKED
