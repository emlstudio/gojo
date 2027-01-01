from godot import *


struct Armor:
    var weight: Float64

    def __init__(out self):
        self.weight = 2.5


struct Stats:
    var health: Int
    var title: String
    var spots: List[Int]
    var armor: Armor
    var _seen: Int
    var others: Dict[String, Int]  # which Godot has no type for

    def __init__(out self, health: Int):
        self.health = health
        self.title = "new"
        self.spots = [1]
        self.armor = Armor()
        self._seen = 7
        self.others = {}
