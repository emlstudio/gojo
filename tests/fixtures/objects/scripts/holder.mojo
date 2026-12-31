from godot import *


struct Holder(Script):
    var node: Node2D
    var label: Label
    var skin: Texture2D
    var made: PackedScene
    var other: Node
    var tween: Tween
    var log: String

    def __init__(out self):
        self.node = Node2D()
        self.label = Label()
        self.skin = Texture2D()
        self.made = PackedScene()
        self.other = Node()
        self.tween = Tween()
        self.log = ""

    def ready(mut self):
        self.look()
        if self.made.is_valid():
            var child = self.made.instantiate()
            self.node.add_child(child)
            self.label.set_text(child.get_name())

    def look(mut self):
        self.log = String(self.label.is_valid(), " ", self.skin.is_valid(), " ", self.made.is_valid(), " ", self.other.is_valid())
