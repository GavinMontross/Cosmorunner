extends Area2D

signal enemies_gone
var _emitted: bool = false


func _process(_delta):
	if not _emitted and get_tree().get_nodes_in_group("Enemies").is_empty():
		_emitted = true
		emit_signal("enemies_gone")
