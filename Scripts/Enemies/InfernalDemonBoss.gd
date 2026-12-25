extends CharacterBody2D
## Infernal Overlord (Demon_A Boss):
## Aggressive crimson duel boss with hellfire dash cleaves, overhead slam waves,
## and Phase 2 Blood Fiend summons (capped at 2 active adds).

const SCN_BULLET := preload("res://Scenes/Enemies/enemyBullet.tscn")
const SCN_EXPANSION_MOB := preload("res://Scenes/Enemies/ExpansionMob.tscn")

const TEX_IDLE := preload("res://Assets/Expansion/Bosses/Demon/Demon_A_Idle.png")
const TEX_WALK := preload("res://Assets/Expansion/Bosses/Demon/Demon_A_Walk.png")
const TEX_ATK1 := preload("res://Assets/Expansion/Bosses/Demon/Demon_A_Attack01.png")
const TEX_ATK2 := preload("res://Assets/Expansion/Bosses/Demon/Demon_A_Attack02.png")
const TEX_DEATH := preload("res://Assets/Expansion/Bosses/Demon/Demon_A_Death.png")

const SPRITE_OFFSET := Vector2(0.0, 1.4)

@export var health_component: HealthComponent

var isDying: bool = false
var isDead: bool = false

var _player: Node2D = null
var _state: String = "chase" # chase, telegraph, dash_cleave, slam_wave, summon, dead
var _state_t: float = 0.0
var _atk_cd: float = 0.95
var _speed_scale: float = 1.0
var _cd_scale: float = 1.0
var _anim_t: float = 0.0
var _anim_frames: int = 6
var _anim_fps: float = 9.0
var _facing: float = -1.0
var _action_fired: bool = false
var _combo_idx: int = 0
var _dash_img_t: float = 0.0
var _summon_cd: float = 7.5
var _stun_timer: float = 0.0
var _stuck_timer: float = 0.0
var _drop_through_timer: float = 0.0
var _base_modulate: Color = Color.WHITE

@onready var _spr: Sprite2D = $Sprite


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
		_set_anim(TEX_IDLE, 6, 8.0)

	var aura := PointLight2D.new()
	aura.color = Color(1.0, 0.30, 0.18)
	aura.energy = 0.65
	aura.texture_scale = 1.25
	aura.blend_mode = Light2D.BLEND_MODE_ADD
	aura.texture = Juice.get_glow_tex()
	add_child(aura)

	if health_component:
		health_component.MAX_HEALTH = 235.0 * Randomizer.get_enemy_hp_scale()
		health_component.health = health_component.MAX_HEALTH
		GlobalScript.set_boss_health(health_component.health, health_component.MAX_HEALTH, "INFERNAL OVERLORD")
		health_component.takeDamage.connect(func():
			if is_instance_valid(health_component):
				GlobalScript.set_boss_health(health_component.health, health_component.MAX_HEALTH)
		)
		health_component.bossDie.connect(_on_boss_die)

	_player = get_tree().get_first_node_in_group("player") as Node2D


func _physics_process(delta: float) -> void:
	if isDead or isDying:
		velocity = Vector2.ZERO
		if _spr and _spr.texture == TEX_DEATH:
			_anim_t += delta * 6.5
			_spr.frame = mini(3, int(_anim_t))
		return

	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D

	var enraged := health_component != null and health_component.health <= health_component.MAX_HEALTH * 0.5
	var spd_mult := (1.28 if enraged else 1.0) * _speed_scale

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
	if enraged:
		_summon_cd -= delta
	if _spr and _anim_frames > 0:
		var f_idx := int(_anim_t * _anim_fps)
		if _state in ["dash_cleave", "slam_wave", "summon"]:
			_spr.frame = mini(_anim_frames - 1, f_idx)
		else:
			_spr.frame = f_idx % _anim_frames

	match _state:
		"chase":
			_atk_cd -= delta
			if _player:
				var dx := _player.global_position.x - global_position.x
				if absf(dx) > 10.0:
					_facing = signf(dx)
				velocity.x = move_toward(velocity.x, _facing * 140.0 * spd_mult, 1100.0 * delta)
				if is_on_floor() and is_on_wall():
					velocity.y = -350.0
				if is_on_floor() and absf(dx) > 16.0 and absf(velocity.x) < 12.0:
					_stuck_timer += delta
					if _stuck_timer >= 0.30:
						_stuck_timer = 0.0
						velocity.y = -350.0
				else:
					_stuck_timer = 0.0
				_try_drop_through_platform()
			var moving := absf(velocity.x) > 16.0
			_set_anim(TEX_WALK if moving else TEX_IDLE, 8 if moving else 6, 11.0 if moving else 8.0)

			if _atk_cd <= 0.0 and _player:
				_choose_next_attack(enraged)

		"telegraph":
			velocity.x = move_toward(velocity.x, 0.0, 1400.0 * delta)
			_set_anim(TEX_ATK1, 7, 5.0)
			if _state_t <= 0.0:
				_state = "dash_cleave"
				_state_t = 0.42
				_action_fired = false
				_dash_img_t = 0.0
				velocity.x = _facing * (330.0 * spd_mult)
				AudioManager.play_sfx("jetpack_dash")
				Juice.ring(get_tree().current_scene, global_position, Color(1.0, 0.32, 0.16, 0.9), 28.0, 0.25, 2.0)

		"dash_cleave":
			velocity.x = _facing * (330.0 * spd_mult)
			_set_anim(TEX_ATK1, 7, 16.0)
			_dash_img_t -= delta
			if _dash_img_t <= 0.0:
				_dash_img_t = 0.04
				Juice.afterimage(get_tree().current_scene, _spr, Color(1.0, 0.28, 0.14, 0.45), 0.16)
			if not _action_fired and _state_t <= 0.22:
				_action_fired = true
				var base_ang := 0.0 if _facing >= 0.0 else PI
				for off in [-0.26, 0.0, 0.26]:
					_fire_bullet(base_ang + off, 215.0, Color(1.0, 0.44, 0.18))
				AudioManager.play_sfx("skull_attack")
			if _state_t <= 0.0 or is_on_wall():
				_end_attack(enraged)

		"slam_wave":
			velocity.x = move_toward(velocity.x, 0.0, 1100.0 * delta)
			_set_anim(TEX_ATK2, 7, 11.0)
			if not _action_fired and _state_t <= 0.28:
				_action_fired = true
				Juice.shake(0.26)
				Juice.ring(get_tree().current_scene, global_position + Vector2(0.0, 16.0), Color(1.0, 0.38, 0.18, 0.92), 36.0, 0.32, 2.4)
				AudioManager.play_sfx("explosion")
				_fire_bullet(0.0, 210.0, Color(1.0, 0.38, 0.16))
				_fire_bullet(PI, 210.0, Color(1.0, 0.38, 0.16))
				for i in 6:
					var ang := lerpf(-2.8, -0.34, float(i) / 5.0)
					_fire_bullet(ang, 175.0, Color(1.0, 0.62, 0.22))
			if _state_t <= 0.0:
				_end_attack(enraged)

		"summon":
			velocity.x = move_toward(velocity.x, 0.0, 1200.0 * delta)
			_set_anim(TEX_ATK2, 7, 9.0)
			if not _action_fired and _state_t <= 0.32:
				_action_fired = true
				_spawn_blood_fiends()
			if _state_t <= 0.0:
				_end_attack(enraged)

	_sync_facing()
	move_and_slide()


func _choose_next_attack(enraged: bool) -> void:
	if _player:
		_facing = 1.0 if _player.global_position.x >= global_position.x else -1.0
	_action_fired = false
	if enraged and _summon_cd <= 0.0 and _count_active_adds() < 2:
		_summon_cd = 10.0
		_state = "summon"
		_state_t = 0.72
		Juice.flash(_spr, Color(1.6, 0.4, 0.4, 1.0), 0.24, _base_modulate)
		return
	_combo_idx = (_combo_idx + 1) % 3
	if _combo_idx == 1:
		_state = "slam_wave"
		_state_t = 0.65
		Juice.flash(_spr, Color(1.8, 0.75, 0.3, 1.0), 0.2, _base_modulate)
	else:
		_state = "telegraph"
		_state_t = 0.26 if enraged else 0.32
		Juice.flash(_spr, Color(1.8, 0.5, 0.3, 1.0), 0.22, _base_modulate)


func _end_attack(enraged: bool) -> void:
	_state = "chase"
	_atk_cd = randf_range(0.68, 1.08) * (0.72 if enraged else 1.0) * _cd_scale


func _count_active_adds() -> int:
	var n := 0
	for e in get_tree().get_nodes_in_group("Enemies"):
		if is_instance_valid(e) and e != self and not e.is_in_group("boss"):
			n += 1
	return n


func _spawn_blood_fiends() -> void:
	var parent := get_parent()
	if not parent:
		return
	var to_spawn := mini(2 - _count_active_adds(), 2)
	for i in to_spawn:
		var side := -1.0 if i == 0 else 1.0
		var mob := SCN_EXPANSION_MOB.instantiate() as Node2D
		mob.set("mob_type", "blood_fiend")
		mob.position = global_position + Vector2(side * 42.0, -8.0)
		mob.add_to_group("Enemies", true)
		parent.add_child(mob)
		Juice.ring(parent, mob.global_position, Color(1.0, 0.25, 0.35, 0.9), 22.0, 0.3, 1.8)
	AudioManager.play_sfx("portal_unlock")


func _set_anim(tex: Texture2D, frames: int, fps: float) -> void:
	if not _spr:
		return
	if _spr.texture != tex:
		_spr.texture = tex
		_spr.hframes = frames
		_spr.vframes = 1
		_spr.frame = 0
		_anim_t = 0.0
	_anim_frames = maxi(1, frames)
	_anim_fps = fps


func _sync_facing() -> void:
	if _spr:
		_spr.flip_h = _facing < 0.0


func _fire_bullet(angle: float, spd: float, tint: Color) -> void:
	var b := SCN_BULLET.instantiate()
	b.global_position = global_position + Vector2(_facing * 14.0, 4.0)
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
		atk.attack_damage = 3.0
		atk.attack_position = global_position
		(area as HitboxComponent).damage(atk)


func apply_parry_stun(from_pos: Vector2, duration: float = 0.35) -> void:
	_stun_timer = maxf(_stun_timer, minf(duration, 0.35))
	_state = "chase"
	_atk_cd = maxf(_atk_cd, 0.58)
	var away := signf(global_position.x - from_pos.x)
	if away == 0.0:
		away = 1.0
	velocity = Vector2(away * 140.0, -70.0)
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
	var q_solid := PhysicsRayQueryParameters2D.create(global_position, global_position + Vector2(0, 30), 4)
	q_solid.collide_with_areas = false
	if not space.intersect_ray(q_solid).is_empty():
		return
	var q_plat := PhysicsRayQueryParameters2D.create(global_position, global_position + Vector2(0, 30), 8)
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
	_set_anim(TEX_DEATH, 4, 6.5)
