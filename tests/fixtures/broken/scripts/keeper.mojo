from godot import *


struct Keeper(Script):
    """The stale project's script with more fields, and with an error."""

    var node: Node2D
    var speed: Float64
    var label: Label
    var labels: List[Label]
    var power: Int
    var words: List[String]
    var lives: Int
    var bonus: Int
    var painter: PainterNode
    var _hidden: Int

    def __init__(out self):
        self.node = Node2D()
        self.speed = 1
        self.label = Label()
        self.labels = []
        self.power = 1
        self.words = []
        self.lives = 3
        self.bonus = 5
        self.painter = PainterNode()
        self._hidden = 0
