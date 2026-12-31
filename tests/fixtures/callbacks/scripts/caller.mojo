from godot import *


struct Caller(Script):
    var node: Node2D
    var readies: Int
    var steps: Int
    var step_time: Float64
    var draws: Int
    var key: Int
    var pressed: Int
    var order: String

    def __init__(out self):
        self.node = Node2D()
        self.readies = 0
        self.steps = 0
        self.step_time = 0.0
        self.draws = 0
        self.key = 0
        self.pressed = 0
        self.order = ""

    def ready(mut self):
        self.readies += 1
        self.order += "ready "
        Godot.print("a", 1, 2.5)
        print("only in the terminal")

    def enter_tree(mut self):
        self.order += "enter "

    def exit_tree(mut self):
        self.order += "exit "
        self.node.set_meta("left", True)

    def input(mut self, event: InputEvent):
        var typed = event.cast[InputEventKey]()
        if typed:
            self.pressed = typed.value().get_keycode()

    def set_while_running(mut self) -> Int:
        """Something else that sets a field while a method runs has to wait."""
        self.key = 1
        self.node.set("key", 2)
        return self.key

    def physics_process(mut self, delta: Float64):
        self.steps += 1
        self.step_time = delta

    def unhandled_input(mut self, event: InputEvent):
        var typed = event.cast[InputEventKey]()
        if typed:
            self.key = typed.value().get_keycode()

    def draw(mut self):
        self.draws += 1

    def add(self, a: Int, b: Float64) -> Float64:
        return Float64(a) + b

    def name_of(self, node: Node2D) -> String:
        return node.get_name() + "é"

    def me(self) -> Node2D:
        return self.node

    def picture(self) -> GradientTexture2D:
        return GradientTexture2D.new()
