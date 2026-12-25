extends Node

var completedLevels: Array[int] = []
var last_biome: String = ""
var last_archetype: String = ""
var rooms_cleared: int = 0
var last_room_had_chest: bool = false
var last_boss_idx: int = -1
var last_boss_arena: String = ""
var is_boss_room: bool = false
var is_treasure_room: bool = false
var is_hot_spring_room: bool = false
var _loop_hot_spring_slot: int = 5
var last_extracted_gold: int = 0


func _ready() -> void:
	randomize()
	reset_run()


func get_loop() -> int:
	return rooms_cleared / 10


func get_room_in_loop() -> int:
	return (rooms_cleared % 10) + 1


func get_hot_spring_slot() -> int:
	return _loop_hot_spring_slot


func _roll_hot_spring_for_loop(loop_idx: int) -> void:
	if loop_idx <= 0:
		_loop_hot_spring_slot = 5 if randf() < 0.5 else 6
	elif loop_idx == 1:
		_loop_hot_spring_slot = (5 if randf() < 0.5 else 6) if randf() < 0.65 else -1
	else:
		_loop_hot_spring_slot = (5 if randf() < 0.5 else 6) if randf() < 0.50 else -1


func get_loop_gold_mult() -> float:
	return 1.0 + 0.50 * float(get_loop())


func get_enemy_hp_scale() -> float:
	var r := float(rooms_cleared)
	var loop := float(get_loop())
	var room_curve := 1.0 + 0.13 * r + 0.008 * r * r
	return room_curve * pow(1.48, loop) * GlobalScript.get_planet_tier_hp_mult()


func get_enemy_dmg_bonus() -> float:
	return minf(3.0, float(get_loop()))


func get_enemy_speed_mult() -> float:
	return minf(1.50, 1.0 + 0.015 * float(rooms_cleared) + 0.08 * float(get_loop()))


func get_enemy_cooldown_mult() -> float:
	return maxf(0.48, 1.0 / (1.0 + 0.025 * float(rooms_cleared) + 0.18 * float(get_loop())))


func get_enemy_projectile_speed_mult() -> float:
	return minf(1.60, 1.0 + 0.018 * float(rooms_cleared) + 0.12 * float(get_loop()))


func get_target_enemy_count() -> int:
	return clampi(3 + (rooms_cleared + 1) / 2, 3, 12)


func get_elite_chance() -> float:
	if rooms_cleared < 5:
		return 0.0
	return minf(0.45, 0.12 + 0.015 * float(rooms_cleared - 5) + 0.10 * float(get_loop()))


func reset_run() -> void:
	randomize()
	completedLevels.clear()
	last_biome = ""
	last_archetype = ""
	rooms_cleared = 0
	last_room_had_chest = false
	last_boss_arena = ""
	is_boss_room = false
	is_treasure_room = false
	is_hot_spring_room = false
	_roll_hot_spring_for_loop(0)


func start_run() -> Error:
	last_extracted_gold = 0
	is_treasure_room = false
	is_hot_spring_room = false
	GlobalScript.reset_stats()
	reset_run()
	GlobalScript.apply_starting_run_bonuses()
	AudioManager.play_main_music()
	return get_tree().change_scene_to_file("res://Scenes/ProceduralLevel.tscn")


func extract_to_hub() -> Error:
	last_extracted_gold = GlobalScript.bank_run_gold()
	is_treasure_room = false
	is_hot_spring_room = false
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
	if mod_pos == 0:
		_roll_hot_spring_for_loop(get_loop())
	if mod_pos == 3 or mod_pos == 7:
		is_treasure_room = true
		is_hot_spring_room = false
		is_boss_room = false
		AudioManager.play_main_music()
		return get_tree().change_scene_to_file("res://Scenes/ProceduralLevel.tscn")
	elif _loop_hot_spring_slot >= 0 and mod_pos == _loop_hot_spring_slot:
		is_treasure_room = false
		is_hot_spring_room = true
		is_boss_room = false
		AudioManager.play_main_music()
		return get_tree().change_scene_to_file("res://Scenes/ProceduralLevel.tscn")
	elif (rooms_cleared + 1) % 10 == 0:
		is_treasure_room = false
		is_hot_spring_room = false
		is_boss_room = true
		AudioManager.play_boss_music()
		return get_tree().change_scene_to_file("res://Scenes/ProceduralLevel.tscn")
	else:
		is_treasure_room = false
		is_hot_spring_room = false
		is_boss_room = false
		AudioManager.play_main_music()
		return get_tree().change_scene_to_file("res://Scenes/ProceduralLevel.tscn")
