extends Area2D

var _used: bool = false


func _on_body_entered(body):
	if _used or SceneTransition.is_transitioning:
		return
	if body.is_in_group("player") and not ("_is_dead" in body and body._is_dead):
		_used = true
		set_deferred("monitoring", false)
		AudioManager.play_sfx("relic_claim", 0.04)
		var max_hp := GlobalScript.get_max_health()
		GlobalScript.set_player_health(max_hp)
		if "health_component" in body and body.health_component:
			body.health_component.health = float(max_hp)
		$AnimatedSprite2D.visible = false
		Juice.ring(get_tree().current_scene, global_position, Color(0.35, 1.0, 0.55, 0.9), 20.0, 0.3)
		Juice.damage_number(get_tree().current_scene, global_position + Vector2(0, -10), "FULL HP!", {"color": Color(0.35, 1.0, 0.55)})
