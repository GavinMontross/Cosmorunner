extends Node2D
@onready var deathsound = $AudioStreamPlayer2D

func _ready():
	AudioManager.stop_all_music()
	GlobalScript.reset_stats()
	Randomizer.reset_run()
	deathsound.play()
	await(get_tree().create_timer(6.0).timeout)
	if not is_inside_tree():
		return
	SceneTransition.switch()
	await get_tree().create_timer(0.45).timeout
	if not is_inside_tree():
		return
	get_tree().change_scene_to_file("res://Scenes/Hub.tscn")
	SceneTransition.end()
