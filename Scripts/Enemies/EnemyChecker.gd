extends Area2D

signal enemies_gone
var _emitted: bool = false


func _ready() -> void:
	collision_layer = 0
	collision_mask = 0
	monitoring = false
	monitorable = false


func _process(_delta):
	if not _emitted and get_tree().get_nodes_in_group("Enemies").is_empty():
		_emitted = true
		emit_signal("enemies_gone")
