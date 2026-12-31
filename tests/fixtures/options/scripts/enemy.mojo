from godot import *
from game.nodes import LootNode


# @global_class
# @icon("res://enemy.svg")
struct Enemy(Script):
    var node: Node2D

    # @export_group("Movement")
    # @export_range(0, 500, 10, "suffix:px/s")
    var speed: Float64
    # @export_subgroup("Kind")
    var kind: Int  # @export_enum("Walker", "Flyer")

    # @export_category("Things")
    var pictures: List[String]  # @export_file("*.png")
    var loot: LootNode
    var all_loot: List[LootNode]
    var _secret: Int
    # @export_storage
    var stored: Int
