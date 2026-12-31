extends Node


func _ready() -> void:
	$Walker.walk(3)
	get_tree().quit()
