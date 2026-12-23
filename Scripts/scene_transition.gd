extends CanvasLayer

@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var rect: ColorRect = $DissolveRect

var is_transitioning: bool = false


func switch() -> void:
	is_transitioning = true
	Engine.time_scale = 1.0
	Juice.camera_override = false
	Juice.zoom_override = false
	GlobalScript.modal_ui_open = false
	if PauseMenu._is_open:
		PauseMenu.close_pause()
	get_tree().paused = false
	rect.mouse_filter = Control.MOUSE_FILTER_STOP
	animation_player.play("dissolve")


func end() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	animation_player.play_backwards("dissolve")
	await animation_player.animation_finished
	is_transitioning = false
	if is_instance_valid(rect):
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
