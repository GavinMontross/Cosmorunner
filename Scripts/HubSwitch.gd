extends Area2D

var _triggered: bool = false


func _on_body_entered(body):
	if _triggered or GlobalScript.modal_ui_open or SceneTransition.is_transitioning:
		return
	if body.is_in_group("player") and not ("_is_dead" in body and body._is_dead):
		_triggered = true
		SceneTransition.switch()
		await get_tree().create_timer(1.0).timeout
		if not is_inside_tree():
			return
		Randomizer.start_run()
		AudioManager.play_main_music()
		SceneTransition.end()
