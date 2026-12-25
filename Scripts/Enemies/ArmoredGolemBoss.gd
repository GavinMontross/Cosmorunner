extends CharacterBody2D
## Obsidian Warden (Armored Golem Boss) — 2-Phase Melee/Mortar Titan:
## Phase 1 (>50% HP): Armored form with 25% damage mitigation, slams, and shockwave bursts.
## Phase Transition (<=50% HP): Plays ArmorBreak with hitstop, ring blast, and shake.
## Phase 2 (<=50% HP): Unarmored enraged form, +32% speed, afterimage dashes & rock volleys.

const SCN_BULLET := preload("res://Scenes/Enemies/enemyBullet.tscn")

const TEX_A_IDLE := preload("res://Assets/Expansion/Bosses/ArmoredGolem/Golem_Armor_Idle.png")
const TEX_A_RUN := preload("res://Assets/Expansion/Bosses/ArmoredGolem/Golem_Armor_Run.png")
const TEX_A_ATKA := preload("res://Assets/Expansion/Bosses/ArmoredGolem/Golem_Armor_AttackA.png")
const TEX_A_ATKA_FX := preload("res://Assets/Expansion/Bosses/ArmoredGolem/Golem_Armor_AttackA_FX.png")
const TEX_A_ATKB := preload("res://Assets/Expansion/Bosses/ArmoredGolem/Golem_Armor_AttackB.png")
const TEX_A_ATKB_FX := preload("res://Assets/Expansion/Bosses/ArmoredGolem/Golem_Armor_AttackB_FX.png")
const TEX_A_ATKC := preload("res://Assets/Expansion/Bosses/ArmoredGolem/Golem_Armor_AttackC.png")
const TEX_A_ATKC_FX := preload("res://Assets/Expansion/Bosses/ArmoredGolem/Golem_Armor_AttackC_FX.png")
const TEX_A_ABILITY := preload("res://Assets/Expansion/Bosses/ArmoredGolem/Golem_Armor_Ability.png")
const TEX_A_BREAK := preload("res://Assets/Expansion/Bosses/ArmoredGolem/Golem_Armor_ArmorBreak.png")

const TEX_U_IDLE := preload("res://Assets/Expansion/Bosses/ArmoredGolem/Golem_IdleB.png")
const TEX_U_RUN := preload("res://Assets/Expansion/Bosses/ArmoredGolem/Golem_Run.png")
const TEX_U_ATKA := preload("res://Assets/Expansion/Bosses/ArmoredGolem/Golem_AttackA.png")
const TEX_U_ATKA_FX := preload("res://Assets/Expansion/Bosses/ArmoredGolem/Golem_AttackA_FX.png")
const TEX_U_ATKB := preload("res://Assets/Expansion/Bosses/ArmoredGolem/Golem_AttackB.png")
const TEX_U_ATKB_FX := preload("res://Assets/Expansion/Bosses/ArmoredGolem/Golem_AttackB_FX.png")
const TEX_U_ATKC := preload("res://Assets/Expansion/Bosses/ArmoredGolem/Golem_AttackC.png")
const TEX_U_ATKC_FX := preload("res://Assets/Expansion/Bosses/ArmoredGolem/Golem_AttackC_FX.png")
const TEX_U_DEATH := preload("res://Assets/Expansion/Bosses/ArmoredGolem/Golem_DeathB.png")
const TEX_U_DEATH_FX := preload("res://Assets/Expansion/Bosses/ArmoredGolem/Golem_Death_FX.png")

const SPRITE_OFFSET := Vector2(0.0, -4.2)

@export var health_component: HealthComponent

var isDying: bool = false
var isDead: bool = false

var _player: Node2D = null
var _state: String = "chase" # chase, armor_break, slam, sweep, leap_slam, ability, dead
var _state_t: float = 0.0
var _atk_cd: float = 1.05
var _speed_scale: float = 1.0
var _cd_scale: float = 1.0
var _anim_t: float = 0.0
var _anim_frames: int = 4
var _anim_fps: float = 8.0
var _fx_t: float = 0.0
var _fx_frames: int = 0
var _fx_fps: float = 12.0
var _facing: float = -1.0
var _armored: bool = true
var _phase_broken: bool = false
var _action_fired: bool = false
var _was_in_air: bool = false
var _combo_idx: int = 0
var _dash_img_t: float = 0.0
var _stun_timer: float = 0.0
var _stuck_timer: float = 0.0
var _drop_through_timer: float = 0.0
var _base_modulate: Color = Color.WHITE

@onready var _spr: Sprite2D = $Sprite
@onready var _fx_spr: Sprite2D = $FxSprite


func _ready() -> void:
	_speed_scale = Randomizer.get_enemy_speed_mult()
	_cd_scale = Randomizer.get_enemy_cooldown_mult()
	_atk_cd *= _cd_scale
	if not is_in_group("Enemies"):
		add_to_group("Enemies")
	if not is_in_group("boss"):
		add_to_group("boss")

	if _spr:
		_base_modulate = _spr.modulate
		_spr.offset = SPRITE_OFFSET
		_set_anim(TEX_A_IDLE, 4, 1, 4, 6.0)
	if _fx_spr:
		_fx_spr.offset = SPRITE_OFFSET
		_fx_spr.visible = false

	if health_component:
		health_component.MAX_HEALTH = 265.0 * Randomizer.get_enemy_hp_scale()
		health_component.health = health_component.MAX_HEALTH
		GlobalScript.set_boss_health(health_component.health, health_component.MAX_HEALTH, "OBSIDIAN WARDEN")
		health_component.takeDamage.connect(func():
			if is_instance_valid(health_component):
				GlobalScript.set_boss_health(health_component.health, health_component.MAX_HEALTH)
				if not _phase_broken and health_component.health > 0.0 and health_component.health <= health_component.MAX_HEALTH * 0.5:
					_trigger_armor_break()
		)
		health_component.bossDie.connect(_on_boss_die)

	_player = get_tree().get_first_node_in_group("player") as Node2D


func filter_incoming_attack(attack: Attack) -> Attack:
	if _state == "armor_break":
		return null
	if _armored and attack != null:
		var mitigated := Attack.new()
		mitigated.attack_damage = maxf(1.0, attack.attack_damage * 0.75)
		mitigated.attack_position = attack.attack_position
		mitigated.is_crit = attack.is_crit
		mitigated.is_aoe = attack.is_aoe
		AudioManager.play_sfx("shield_deflect", 0.08)
		return mitigated
	return attack


func _trigger_armor_break() -> void:
	_phase_broken = true
	_armored = false
	_state = "armor_break"
	_state_t = 0.75
	_action_fired = false
	velocity = Vector2.ZERO
	_set_anim(TEX_A_BREAK, 4, 2, 5, 8.0)
	_hide_fx()
	Juice.hitstop(0.06)
	Juice.shake(0.35)
	Juice.ring(get_tree().current_scene, global_position, Color(1.0, 0.72, 0.30, 0.95), 48.0, 0.42, 3.0)
	Juice.play_fx(get_tree().current_scene, "fire_sparks", global_position, {"scale": 1.0})
	AudioManager.play_sfx("explosion")
	_base_modulate = Color(1.16, 0.88, 0.82, 1.0)
	if _spr:
		_spr.modulate = _base_modulate
	if health_component:
		GlobalScript.set_boss_health(health_component.health, health_component.MAX_HEALTH, "OBSIDIAN WARDEN [UNLEASHED]")


func _physics_process(delta: float) -> void:
	if isDead or isDying:
		velocity = Vector2.ZERO
		if _spr and _spr.texture == TEX_U_DEATH:
			_anim_t += delta * 9.0
			_spr.frame = mini(8, int(_anim_t))
		if _fx_spr and _fx_spr.visible:
			_fx_t += delta * 10.0
			if int(_fx_t) >= _fx_frames:
				_fx_spr.visible = false
			else:
				_fx_spr.frame = int(_fx_t)
		return

	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D

	var spd_mult := (1.32 if not _armored else 1.0) * _speed_scale

	if _drop_through_timer > 0.0:
		_drop_through_timer -= delta
		if _drop_through_timer <= 0.0:
			set_collision_mask_value(4, true)

	if not is_on_floor():
		velocity.y += 960.0 * delta

	if _stun_timer > 0.0:
		_stun_timer = maxf(0.0, _stun_timer - delta)
		velocity.x = move_toward(velocity.x, 0.0, 900.0 * delta)
		move_and_slide()
		return

	_anim_t += delta
	_state_t -= delta
	_tick_anim()
	_tick_fx(delta)

	match _state:
		"armor_break":
			velocity.x = move_toward(velocity.x, 0.0, 1400.0 * delta)
			if _state_t <= 0.0:
				_end_attack()

		"chase":
			_atk_cd -= delta
			if _player:
				var dx := _player.global_position.x - global_position.x
				if absf(dx) > 10.0:
					_facing = signf(dx)
				var move_spd := 105.0 * spd_mult
				velocity.x = move_toward(velocity.x, _facing * move_spd, 850.0 * delta)
				if is_on_floor() and is_on_wall():
					velocity.y = -345.0
				if is_on_floor() and absf(dx) > 18.0 and absf(velocity.x) < 12.0:
					_stuck_timer += delta
					if _stuck_timer >= 0.35:
						_stuck_timer = 0.0
						velocity.y = -345.0
				else:
					_stuck_timer = 0.0
				_try_drop_through_platform()
			var moving := absf(velocity.x) > 14.0
			if _armored:
				_set_anim(TEX_A_RUN if moving else TEX_A_IDLE, 4, 1, 4, 7.5 if moving else 5.0)
			else:
				_set_anim(TEX_U_RUN if moving else TEX_U_IDLE, 4, 1, 4, 10.0 if moving else 6.5)

			if _atk_cd <= 0.0 and _player:
				_choose_next_attack()

		"slam":
			velocity.x = move_toward(velocity.x, 0.0, 1200.0 * delta)
			if not _action_fired and _state_t <= 0.38:
				_action_fired = true
				AudioManager.play_sfx("golem_attack")
				Juice.shake(0.24 if _armored else 0.30)
				Juice.ring(get_tree().current_scene, global_position + Vector2(_facing * 18.0, 22.0), Color(1.0, 0.62, 0.25, 0.9), 34.0, 0.28, 2.2)
				_fire_bullet(0.0, 195.0, Color(1.0, 0.68, 0.28))
				_fire_bullet(PI, 195.0, Color(1.0, 0.68, 0.28))
				if not _armored:
					for a_deg in [-135.0, -90.0, -45.0]:
						_fire_bullet(deg_to_rad(a_deg), 175.0, Color(1.0, 0.44, 0.22))
			if _state_t <= 0.0:
				_end_attack()

		"sweep":
			velocity.x = _facing * ((195.0 if _armored else 265.0) * _speed_scale)
			if not _armored:
				_dash_img_t -= delta
				if _dash_img_t <= 0.0:
					_dash_img_t = 0.045
					Juice.afterimage(get_tree().current_scene, _spr, Color(1.0, 0.48, 0.22, 0.42), 0.16)
			if not _action_fired and _state_t <= 0.32:
				_action_fired = true
				AudioManager.play_sfx("golem_attack")
				var ang := 0.0 if _facing >= 0.0 else PI
				_fire_bullet(ang, 220.0, Color(1.0, 0.56, 0.24))
				if not _armored:
					_fire_bullet(ang + 0.22, 200.0, Color(1.0, 0.42, 0.22))
					_fire_bullet(ang - 0.22, 200.0, Color(1.0, 0.42, 0.22))
			if _state_t <= 0.0 or is_on_wall():
				_end_attack()

		"leap_slam":
			if not is_on_floor():
				_was_in_air = true
			elif _was_in_air and not _action_fired:
				_action_fired = true
				_was_in_air = false
				AudioManager.play_sfx("explosion")
				Juice.shake(0.32)
				Juice.ring(get_tree().current_scene, global_position + Vector2(0.0, 22.0), Color(1.0, 0.45, 0.22, 0.95), 42.0, 0.34, 2.6)
				_fire_bullet(0.0, 215.0, Color(1.0, 0.55, 0.24))
				_fire_bullet(PI, 215.0, Color(1.0, 0.55, 0.24))
				# 5-rock upward mortar fan
				for i in 5:
					var ang := lerpf(-2.45, -0.69, float(i) / 4.0)
					_fire_bullet(ang, 185.0, Color(0.95, 0.62, 0.32))
				_end_attack()
			elif _state_t <= 0.0:
				_end_attack()

		"ability":
			velocity.x = move_toward(velocity.x, 0.0, 1200.0 * delta)
			if not _action_fired and _state_t <= 0.35:
				_action_fired = true
				AudioManager.play_sfx("lightning")
				var count := 6 if _armored else 10
				for i in count:
					var ang := float(i) * (TAU / float(count))
					_fire_bullet(ang, 165.0 if _armored else 190.0, Color(0.95, 0.58, 0.28) if _armored else Color(1.0, 0.36, 0.22))
			if _state_t <= 0.0:
				_end_attack()

	_sync_facing()
	move_and_slide()


func _choose_next_attack() -> void:
	if _player:
		_facing = 1.0 if _player.global_position.x >= global_position.x else -1.0
	_combo_idx = (_combo_idx + 1) % (4 if not _armored else 3)
	_action_fired = false
	_hide_fx()

	if _combo_idx == 0:
		_state = "slam"
		_state_t = 0.85 if _armored else 0.72
		if _armored:
			_set_anim(TEX_A_ATKA, 4, 3, 11, 13.0)
			_play_fx(TEX_A_ATKA_FX, 3, 3, 9, 13.0)
		else:
			_set_anim(TEX_U_ATKA, 4, 3, 12, 16.0)
			_play_fx(TEX_U_ATKA_FX, 3, 2, 5, 11.0)
	elif _combo_idx == 1:
		_state = "sweep"
		_state_t = 0.62 if _armored else 0.50
		_dash_img_t = 0.0
		if _armored:
			_set_anim(TEX_A_ATKB, 4, 2, 8, 13.0)
			_play_fx(TEX_A_ATKB_FX, 3, 2, 5, 11.0)
		else:
			_set_anim(TEX_U_ATKB, 4, 2, 7, 15.0)
			_play_fx(TEX_U_ATKB_FX, 3, 2, 6, 12.0)
	elif _combo_idx == 2:
		_state = "ability"
		_state_t = 0.85
		if _armored:
			_set_anim(TEX_A_ABILITY, 4, 3, 11, 13.0)
		else:
			_set_anim(TEX_U_ATKC, 4, 2, 5, 10.0)
			_play_fx(TEX_U_ATKC_FX, 3, 2, 4, 9.0)
	elif is_on_floor():
		_state = "leap_slam"
		_state_t = 1.25
		_was_in_air = false
		velocity.y = -375.0
		velocity.x = _facing * (195.0 * _speed_scale)
		_set_anim(TEX_U_ATKA, 4, 3, 12, 11.0)
		AudioManager.play_sfx("jump")
	else:
		_state = "slam"
		_state_t = 0.72
		_set_anim(TEX_U_ATKA, 4, 3, 12, 16.0)
		_play_fx(TEX_U_ATKA_FX, 3, 2, 5, 11.0)


func _end_attack() -> void:
	_state = "chase"
	_atk_cd = randf_range(0.75, 1.15) * (0.72 if not _armored else 1.0) * _cd_scale


func _set_anim(tex: Texture2D, h: int, v: int, used: int, fps: float) -> void:
	if not _spr:
		return
	if _spr.texture != tex:
		_spr.texture = tex
		_spr.hframes = h
		_spr.vframes = v
		_spr.frame = 0
		_anim_t = 0.0
	_anim_frames = maxi(1, used)
	_anim_fps = fps


func _tick_anim() -> void:
	if not _spr or _anim_frames <= 0:
		return
	var idx := int(_anim_t * _anim_fps)
	if _state in ["armor_break", "slam", "sweep", "ability"]:
		_spr.frame = mini(_anim_frames - 1, idx)
	else:
		_spr.frame = idx % _anim_frames


func _play_fx(tex: Texture2D, h: int, v: int, used: int, fps: float) -> void:
	if not _fx_spr:
		return
	_fx_spr.texture = tex
	_fx_spr.hframes = h
	_fx_spr.vframes = v
	_fx_spr.frame = 0
	_fx_frames = maxi(1, used)
	_fx_fps = fps
	_fx_t = 0.0
	_fx_spr.visible = true


func _hide_fx() -> void:
	if _fx_spr:
		_fx_spr.visible = false


func _tick_fx(delta: float) -> void:
	if not _fx_spr or not _fx_spr.visible:
		return
	_fx_t += delta * _fx_fps
	var idx := int(_fx_t)
	if idx >= _fx_frames:
		_fx_spr.visible = false
	else:
		_fx_spr.frame = idx


func _sync_facing() -> void:
	if _spr:
		_spr.flip_h = _facing < 0.0
	if _fx_spr:
		_fx_spr.flip_h = _facing < 0.0


func _fire_bullet(angle: float, spd: float, tint: Color) -> void:
	var b := SCN_BULLET.instantiate()
	b.global_position = global_position + Vector2(_facing * 12.0, 8.0)
	b.rotation = angle
	b.speed = spd * Randomizer.get_enemy_projectile_speed_mult()
	b.attackDamage = 2
	b.modulate = tint
	if get_parent():
		get_parent().add_child(b)


func _on_hitbox_component_area_entered(area: Area2D) -> void:
	if isDying or isDead:
		return
	if area is HitboxComponent and area.name == "PlayerHitboxComponent":
		var atk := Attack.new()
		atk.attack_damage = 3.0 if not _armored else 2.5
		atk.attack_position = global_position
		(area as HitboxComponent).damage(atk)


func apply_parry_stun(from_pos: Vector2, duration: float = 0.35) -> void:
	if _state == "armor_break":
		return
	_stun_timer = maxf(_stun_timer, minf(duration, 0.35))
	_state = "chase"
	_atk_cd = maxf(_atk_cd, 0.65)
	_hide_fx()
	var away := signf(global_position.x - from_pos.x)
	if away == 0.0:
		away = 1.0
	velocity = Vector2(away * 120.0, -60.0)
	if _spr:
		Juice.flash(_spr, Color(1.6, 1.45, 0.85, 1.0), 0.16, _base_modulate)


func _try_drop_through_platform() -> void:
	if _drop_through_timer > 0.0 or not is_on_floor() or not is_instance_valid(_player):
		return
	if _player.global_position.y - global_position.y <= 32.0:
		return
	var space := get_world_2d().direct_space_state
	if not space:
		return
	var q_solid := PhysicsRayQueryParameters2D.create(global_position, global_position + Vector2(0, 32), 4)
	q_solid.collide_with_areas = false
	if not space.intersect_ray(q_solid).is_empty():
		return
	var q_plat := PhysicsRayQueryParameters2D.create(global_position, global_position + Vector2(0, 32), 8)
	q_plat.collide_with_areas = false
	if not space.intersect_ray(q_plat).is_empty():
		_drop_through_timer = 0.24
		set_collision_mask_value(4, false)
		position.y += 2.0
		velocity.y = maxf(velocity.y, 70.0)


func _on_boss_die() -> void:
	isDying = true
	isDead = true
	remove_from_group("Enemies")
	collision_layer = 0
	if has_node("HitboxComponent"):
		$HitboxComponent.set_deferred("monitorable", false)
		$HitboxComponent.set_deferred("monitoring", false)
	AudioManager.play_sfx("explosion")
	_set_anim(TEX_U_DEATH, 4, 3, 9, 9.0)
	_play_fx(TEX_U_DEATH_FX, 2, 2, 4, 8.0)
