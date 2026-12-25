extends Node

var completedLevels: Array[int] = []
var last_biome: String = ""
var last_archetype: String = ""
var rooms_cleared: int = 0
var last_room_had_chest: bool = false
var last_boss_idx: int = -1
var last_boss_arena: String = ""
var last_treasure_layout: String = ""
var is_boss_room: bool = false
var is_treasure_room: bool = false
var is_hot_spring_room: bool = false
var pending_drop_in: bool = false
var _loop_idx: int = 0
var _room_in_loop_idx: int = 0
var _loop_plan: Array[String] = []
var _loop_hot_spring_slot: int = -1
var last_extracted_gold: int = 0


func _ready() -> void:
	randomize()
	reset_run()


func get_loop() -> int:
	return _loop_idx


func get_loop_length() -> int:
	return maxi(1, _loop_plan.size())


func get_room_in_loop() -> int:
	return _room_in_loop_idx + 1


func get_room_type_at(idx: int) -> String:
	if idx >= 0 and idx < _loop_plan.size():
		return _loop_plan[idx]
	return "combat"


func get_hot_spring_slot() -> int:
	return _loop_hot_spring_slot


func _build_loop_plan(loop_num: int) -> void:
	var length := randi_range(8, 11)
	_loop_plan.clear()
	for _i in range(length):
		_loop_plan.append("combat")
	_loop_plan[length - 1] = "boss"
	_loop_hot_spring_slot = -1

	# Roll 1-2 Treasure Vault rooms at randomized non-adjacent slots (never room 1 or boss)
	var vault_count := 2 if (length >= 9 or randf() < 0.65) else 1
	var mid_split := length / 2
	var early_candidates: Array[int] = []
	for idx in range(1, maxi(2, mid_split)):
		early_candidates.append(idx)
	var late_candidates: Array[int] = []
	for idx in range(maxi(2, mid_split), length - 1):
		late_candidates.append(idx)

	var placed_vaults: Array[int] = []
	if vault_count == 1:
		var all_slots: Array[int] = []
		for idx in range(2, length - 1):
			all_slots.append(idx)
		var slot: int = all_slots.pick_random()
		_loop_plan[slot] = "treasure"
		placed_vaults.append(slot)
	else:
		var s1: int = early_candidates.pick_random()
		_loop_plan[s1] = "treasure"
		placed_vaults.append(s1)
		var valid_late: Array[int] = []
		for idx in late_candidates:
			if abs(idx - s1) >= 2:
				valid_late.append(idx)
		if valid_late.is_empty():
			valid_late = late_candidates
		var s2: int = valid_late.pick_random()
		_loop_plan[s2] = "treasure"
		placed_vaults.append(s2)

	# Roll optional Hot Spring in a randomized non-vault mid/late slot
	var want_spring := true if loop_num <= 0 else (randf() < (0.65 if loop_num == 1 else 0.50))
	if want_spring:
		var spring_slots: Array[int] = []
		var min_sp := maxi(2, length / 2 - 1)
		for idx in range(min_sp, length - 1):
			if _loop_plan[idx] == "combat":
				spring_slots.append(idx)
		if spring_slots.is_empty():
			for idx in range(1, length - 1):
				if _loop_plan[idx] == "combat":
					spring_slots.append(idx)
		if not spring_slots.is_empty():
			_loop_hot_spring_slot = int(spring_slots.pick_random())
			_loop_plan[_loop_hot_spring_slot] = "hot_spring"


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
	last_treasure_layout = ""
	rooms_cleared = 0
	_loop_idx = 0
	_room_in_loop_idx = 0
	last_room_had_chest = false
	last_boss_arena = ""
	is_boss_room = false
	is_treasure_room = false
	is_hot_spring_room = false
	_build_loop_plan(0)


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
	pending_drop_in = false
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

	_room_in_loop_idx += 1
	if _room_in_loop_idx >= _loop_plan.size():
		_loop_idx += 1
		_room_in_loop_idx = 0
		_build_loop_plan(_loop_idx)

	var next_type := get_room_type_at(_room_in_loop_idx)
	is_treasure_room = next_type == "treasure"
	is_hot_spring_room = next_type == "hot_spring"
	is_boss_room = next_type == "boss"

	if is_boss_room:
		AudioManager.play_boss_music()
	else:
		AudioManager.play_main_music()
	return get_tree().change_scene_to_file("res://Scenes/ProceduralLevel.tscn")
