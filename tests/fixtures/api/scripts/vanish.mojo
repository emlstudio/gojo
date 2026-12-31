from godot import *


struct Vanish(Script):
    var node: Node2D
    var words: List[String]

    def __init__(out self):
        self.node = Node2D()
        self.words = ["a longer string that needs its own memory"]

    def process(mut self, delta: Float64):
        self.node.set_visible(False)  # the test answers this by removing the script
        # Had the script object been destroyed, its memory would now be reused by these.
        var others = List[List[String]]()
        for i in range(200):
            others.append([String("another string that needs its own memory, number ", i)])
        if self.words[0] == "a longer string that needs its own memory":
            self.words.append(others[0][0])
            self.node.set_position(Vector2(len(self.words), 0))
