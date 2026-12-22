extends Area2D

var _used: bool = false


func _on_body_entered(body):
	if _used:
		return
	if body.is_in_group("player"):
		_used = true
		GlobalScript.attack_damage += 2
		$AnimatedSprite2D.visible = false
		$Label.visible = true
		Juice.ring(get_tree().current_scene, global_position, Color(1.0, 0.45, 0.25, 0.9), 20.0, 0.3)
		await get_tree().create_timer(1.5).timeout
		if is_instance_valid($Label):
			$Label.visible = false
