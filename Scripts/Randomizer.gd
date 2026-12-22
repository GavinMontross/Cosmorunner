extends Node

const ALL_COMBAT_LEVELS: Array[int] = [1, 2, 3, 5, 6, 7, 9, 11, 12, 13, 14]

var levellist: Array[int] = []
var completedLevels: Array[int] = []
var staticLevels: Array[int] = [4, 8, 10]
var nextLevel: int = 1
var last_biome: String = ""
var last_archetype: String = ""
var rooms_cleared: int = 0
var last_room_had_chest: bool = false
var last_boss_idx: int = -1
var last_boss_arena: String = ""
var is_boss_room: bool = false
var last_extracted_gold: int = 0


func _ready() -> void:
	randomize()
	reset_run()


func get_loop() -> int:
	return rooms_cleared / 10


func get_loop_gold_mult() -> float:
	return 1.0 + 0.50 * float(get_loop())


func get_enemy_hp_scale() -> float:
	return 1.0 + 0.12 * float(rooms_cleared) + 0.45 * float(get_loop())


func get_enemy_dmg_bonus() -> float:
	return float(get_loop())


func reset_run() -> void:
	randomize()
	levellist = ALL_COMBAT_LEVELS.duplicate()
	levellist.shuffle()
	completedLevels.clear()
	nextLevel = 1
	last_biome = ""
	last_archetype = ""
	rooms_cleared = 0
	last_room_had_chest = false
	last_boss_arena = ""
	is_boss_room = false


func start_run() -> Error:
	last_extracted_gold = 0
	GlobalScript.reset_stats()
	reset_run()
	GlobalScript.apply_starting_run_bonuses()
	AudioManager.play_main_music()
	return get_tree().change_scene_to_file("res://Scenes/ProceduralLevel.tscn")


func extract_to_hub() -> Error:
	last_extracted_gold = GlobalScript.bank_run_gold()
	GlobalScript.reset_stats()
	reset_run()
	AudioManager.play_main_music()
	return get_tree().change_scene_to_file("res://Scenes/Hub.tscn")


func generate():
	rooms_cleared += 1
	completedLevels.append(rooms_cleared)
	GlobalScript.add_pilot_xp(25)
	GlobalScript.report_bounty_progress("clear_rooms", 1)

	var mod_pos := rooms_cleared % 10
	if mod_pos == 3:
		is_boss_room = false
		AudioManager.play_main_music()
		return get_tree().change_scene_to_file("res://Scenes/Level 4.tscn")
	elif mod_pos == 7:
		is_boss_room = false
		AudioManager.play_main_music()
		return get_tree().change_scene_to_file("res://Scenes/Level 8.tscn")
	elif (rooms_cleared + 1) % 10 == 0:
		is_boss_room = true
		AudioManager.play_boss_music()
		return get_tree().change_scene_to_file("res://Scenes/ProceduralLevel.tscn")
	else:
		is_boss_room = false
		AudioManager.play_main_music()
		return get_tree().change_scene_to_file("res://Scenes/ProceduralLevel.tscn")
