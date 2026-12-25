extends Node2D
class_name HealthComponent

@onready var deathscreen := "res://Scenes/Death.tscn"
@export var MAX_HEALTH: float = 10.0
var playerhitflash: Node = null
var health: float
var _is_dead: bool = false

signal takeDamage
signal dieAnimation
signal bossDie


func _ready():
	if get_parent().is_in_group("player"):
		playerhitflash = get_tree().get_first_node_in_group("HitFlash")
		var global_script = get_node("/root/GlobalScript")
		health = global_script.get_player_health()
	elif get_parent().is_in_group("breakable"):
		health = MAX_HEALTH
	else:
		MAX_HEALTH = MAX_HEALTH * Randomizer.get_enemy_hp_scale()
		health = MAX_HEALTH


func damage(attack: Attack):
	if _is_dead:
		return
	var parent_node := get_parent() as Node2D
	if parent_node and parent_node.is_in_group("player") and SceneTransition.is_transitioning:
		return
	if parent_node and parent_node.has_method("filter_incoming_attack"):
		attack = parent_node.filter_incoming_attack(attack)
	if attack == null or attack.attack_damage <= 0.0:
		return
	var eff_dmg := attack.attack_damage
	if parent_node and parent_node.is_in_group("player"):
		eff_dmg += Randomizer.get_enemy_dmg_bonus()
		GlobalScript.drop_combo_on_hit()
		if health - eff_dmg <= 0.0 and GlobalScript.second_wind_ready and parent_node.has_method("trigger_second_wind_revive"):
			health = maxf(2.0, float(GlobalScript.get_max_health()) * 0.5)
			parent_node.trigger_second_wind_revive(health)
			return
	health -= eff_dmg
	emit_signal("takeDamage")

	if parent_node.is_in_group("player"):
		AudioManager.play_sfx("hurt")
		if playerhitflash and is_instance_valid(playerhitflash):
			playerhitflash.play("hitflash")
	elif parent_node.is_in_group("breakable"):
		var spr := parent_node.get_node_or_null("Sprite2D") as CanvasItem
		if spr and spr.visible:
			Juice.pop(spr, 1.18, 0.1)
		elif "_custom_root" in parent_node and is_instance_valid(parent_node._custom_root):
			Juice.pop(parent_node._custom_root, 1.18, 0.1)
	else:
		# Enemy hit splash, flash, pop, hitstop, and floating damage number
		AtmosphereManager.wake_enemy(parent_node)
		var vc := parent_node.get_node_or_null("VisionComponent") as VisionComponent
		if vc:
			vc.force_aggro(5.0)
		var spr := parent_node.get_node_or_null("Sprite") as CanvasItem
		if spr == null:
			spr = parent_node.get_node_or_null("Sprite2D") as CanvasItem
		var rest_col = parent_node.get("_base_modulate") if "_base_modulate" in parent_node else null
		if spr:
			Juice.flash(spr, Color(2.5, 2.5, 2.5, 1.0), 0.08, rest_col)
			Juice.pop(spr, 1.12, 0.10)
		if attack.is_crit:
			if spr:
				Juice.flash(spr, Color(3.0, 2.3, 0.65, 1.0), 0.09, rest_col)
			Juice.ring(get_tree().current_scene, parent_node.global_position, Color(1.0, 0.88, 0.22, 0.85), 11.0, 0.16, 1.4)
			AudioManager.play_sfx("crit_hit", 0.05)
			Juice.hitstop(0.022)
		else:
			if parent_node.has_method("filter_incoming_attack") and attack.attack_damage >= float(GlobalScript.attack_damage) * 0.8:
				AudioManager.play_sfx("crit_hit", 0.05)
			else:
				AudioManager.play_sfx("enemy_hit", 0.07)
		GlobalScript.notify_enemy_hit()
		Juice.shake(0.05)
		var pn := parent_node.name.to_lower()
		var mob_t := str(parent_node.get("mob_type")).to_lower() if "mob_type" in parent_node else ""
		var splash_col := Color(0.46, 0.46, 0.52)
		if "bat" in pn or parent_node.is_in_group("boss") or mob_t in ["boar", "rat", "dusk_bat", "demon_imp", "blood_fiend"]:
			splash_col = Color(0.68, 0.04, 0.08)
		elif mob_t == "bee":
			splash_col = Color(0.92, 0.72, 0.16)
		elif mob_t == "snail":
			splash_col = Color(0.24, 0.72, 0.34)
		elif mob_t == "crab":
			splash_col = Color(0.86, 0.36, 0.24)
		elif mob_t == "pebble":
			splash_col = Color(0.56, 0.54, 0.52)
		elif mob_t == "spiked_slime":
			splash_col = Color(0.24, 0.76, 0.38)
		elif "slime" in pn or "leaper" in pn:
			splash_col = Color(0.16, 0.48, 0.88)
		elif "skull" in pn or mob_t == "bone_skull":
			splash_col = Color(0.86, 0.82, 0.72)
		Juice.blood_burst(get_tree().current_scene, parent_node.global_position, splash_col, Vector2.UP, 4, false)

	if health <= 0:
		die()


func die():
	if _is_dead:
		return
	_is_dead = true
	emit_signal("dieAnimation")
	if get_parent().is_in_group("player"):
		AudioManager.duck_music(-4.0, 0.6)
		if get_parent().has_method("trigger_ragdoll_death"):
			get_parent().trigger_ragdoll_death()
			return
		await get_tree().create_timer(0.5).timeout
		if not is_inside_tree():
			return
		SceneTransition.switch()
		AudioManager.stop_all_music()
		GlobalScript.reset_stats()
		Randomizer.reset_run()
		get_tree().change_scene_to_file(deathscreen)
		SceneTransition.end()
	elif get_parent().is_in_group("boss"):
		emit_signal("bossDie")
		var bworld := get_tree().current_scene
		for m in get_tree().get_nodes_in_group("Enemies"):
			if is_instance_valid(m) and m != get_parent() and not m.is_in_group("boss"):
				if bworld and m is Node2D:
					Juice.play_fx(bworld, "death_burst", (m as Node2D).global_position, {"scale": 0.45})
				m.queue_free()
		GlobalScript.run_kills += 1
		GlobalScript.add_combo(3)
		GlobalScript.trigger_frenzy()
		GlobalScript.add_pilot_xp(120)
		GlobalScript.report_bounty_progress("kill_enemies", 1)
		GlobalScript.report_bounty_progress("slay_boss", 1)
		GlobalScript.record_planet_boss_defeated(GlobalScript.selected_planet)
		AudioManager.duck_music(-4.0, 0.6)
		_try_lifesteal(true)
		Juice.shake(0.45)
		Juice.zoom_punch(0.045)
		var world := get_tree().current_scene
		var bpos := (get_parent() as Node2D).global_position
		Juice.splatter_burst(world, bpos, Color(0.95, 0.2, 0.45), Vector2.UP, 18)
		Juice.play_fx(world, "fire_sparks", bpos, {"scale": 0.95})
		Juice.play_fx(world, "warped_charged", bpos, {"scale": 0.95, "color": Color(1.0, 0.35, 0.65)})
		Juice.play_fx(world, "death_burst", bpos, {"scale": 0.9})
		_drop_boss_gold(bpos)
		await get_tree().create_timer(1.4).timeout
		if not is_inside_tree():
			return
		AudioManager.play_main_music()
		_spawn_extraction_choices(world)
		if is_instance_valid(get_parent()):
			get_parent().queue_free()
	elif get_parent().is_in_group("breakable"):
		GlobalScript.add_pilot_xp(3)
		GlobalScript.report_bounty_progress("smash_crates", 1)
		if get_parent().has_method("trigger_fall"):
			return
		await get_tree().create_timer(0.35).timeout
		if not is_inside_tree():
			return
		if is_instance_valid(get_parent()):
			get_parent().queue_free()
	else:
		GlobalScript.run_kills += 1
		GlobalScript.add_combo(1)
		GlobalScript.trigger_frenzy()
		var is_elite := bool(get_parent().get_meta("is_elite", false))
		GlobalScript.add_pilot_xp(25 if is_elite else 10)
		GlobalScript.report_bounty_progress("kill_enemies", 1)
		Juice.hitstop(0.038)
		_drop_minerals(get_parent().global_position)
		_try_lifesteal()
		await get_tree().create_timer(0.85).timeout
		if not is_inside_tree():
			return
		if is_instance_valid(get_parent()):
			get_parent().queue_free()


func _drop_minerals(pos: Vector2) -> void:
	var world := get_tree().current_scene
	var scn := load("res://Scenes/Mineral.tscn") as PackedScene
	if not world or not scn:
		return
	var count: int = 1 + (1 if randf() < 0.20 else 0) + (1 if Randomizer.get_loop() >= 1 else 0)
	if get_parent() and bool(get_parent().get_meta("is_elite", false)):
		count += 2
	for i in count:
		var m := scn.instantiate()
		m.global_position = pos
		m.value = 1
		m.pop_velocity = Vector2(randf_range(-55.0, 55.0), randf_range(-130.0, -75.0))
		world.call_deferred("add_child", m)


func _drop_boss_gold(pos: Vector2) -> void:
	var world := get_tree().current_scene
	var scn := load("res://Scenes/Mineral.tscn") as PackedScene
	if not world or not scn:
		return
	for i in range(10):
		var m := scn.instantiate()
		m.global_position = pos + Vector2(randf_range(-16, 16), -8)
		m.value = 3 if i < 5 else 2
		m.pop_velocity = Vector2(randf_range(-125.0, 125.0), randf_range(-185.0, -105.0))
		world.call_deferred("add_child", m)
	var boss_bounty: int = 25 * GlobalScript.get_planet_tier()
	GlobalScript.add_minerals(boss_bounty)
	Juice.damage_number(world, pos + Vector2(0, -24), "+%dG BOSS BOUNTY" % boss_bounty, {"color": Color(1.0, 0.88, 0.28)})


func _spawn_extraction_choices(world: Node) -> void:
	if not world or not is_instance_valid(world):
		return
	var scn := load("res://Scenes/ExtractionPortal.tscn") as PackedScene
	if not scn:
		return
	var left_pos := Vector2(-64, 256)
	var right_pos := Vector2(64, 256)
	if world.has_meta("boss_portal_left") and world.has_meta("boss_portal_right"):
		left_pos = world.get_meta("boss_portal_left")
		right_pos = world.get_meta("boss_portal_right")

	var ext := scn.instantiate() as Area2D
	ext.name = "ExtractionPortal_Safe"
	ext.set("portal_mode", "extract")
	ext.position = left_pos
	world.add_child(ext)

	var cont := scn.instantiate() as Area2D
	cont.name = "ExtractionPortal_Deeper"
	cont.set("portal_mode", "continue")
	cont.position = right_pos
	world.add_child(cont)
	GlobalScript.notify_portal_unlocked()


func _try_lifesteal(force_proc: bool = false) -> void:
	var stacks := GlobalScript.get_relic("lifesteal")
	if stacks <= 0:
		return
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if not player or not is_instance_valid(player):
		return
	if "_is_dead" in player and player._is_dead:
		return
	if not force_proc:
		var kills_needed := maxi(2, 5 - stacks)
		GlobalScript.lifesteal_kill_counter += 1
		if GlobalScript.lifesteal_kill_counter < kills_needed:
			return
		GlobalScript.lifesteal_kill_counter = 0
	var hc: HealthComponent = null
	if "health_component" in player and player.health_component is HealthComponent:
		hc = player.health_component
	else:
		hc = player.find_child("*Health*", true, false) as HealthComponent
	if not hc:
		return
	var max_hp := float(GlobalScript.get_max_health())
	var prev_hp := hc.health
	hc.health = minf(max_hp, hc.health + 1.0)
	var gained := int(round(hc.health - prev_hp))
	GlobalScript.set_player_health(hc.health)
	if gained > 0:
		Juice.damage_number(get_tree().current_scene, player.global_position + Vector2(0, -16), "+%d HP" % gained, {"color": Color(0.45, 1.0, 0.58)})
		Juice.ring(get_tree().current_scene, player.global_position, Color(1.0, 0.35, 0.82, 0.9), 18.0, 0.3, 1.5)
