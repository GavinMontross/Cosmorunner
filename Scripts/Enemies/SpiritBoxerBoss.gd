extends CharacterBody2D
## Spirit Boxer Boss: fast, aggressive Hollow-Knight-style duel boss
## with telegraphed dash strikes, spirit flurry combos, and leap slams.

const SCN_BULLET := preload("res://Scenes/Enemies/enemyBullet.tscn")

const TEX_IDLE := preload("res://Assets/enemies/SpiritBoxer/Spirit Boxer/Idle.png")
const TEX_RUN := preload("res://Assets/enemies/SpiritBoxer/Spirit Boxer/Run.png")
const TEX_ATK1 := preload("res://Assets/enemies/SpiritBoxer/Spirit Boxer/attack 1.png")
const TEX_ATK2 := preload("res://Assets/enemies/SpiritBoxer/Spirit Boxer/attack 2.png")
const TEX_ATK3 := preload("res://Assets/enemies/SpiritBoxer/Spirit Boxer/attack 3.png")
const TEX_DEATH := preload("res://Assets/enemies/SpiritBoxer/Spirit Boxer/Damaged & Death.png")

const SPRITE_OFFSET_X := 52.5
const SPRITE_OFFSET_Y := -5.5

@export var health_component: HealthComponent

var isDying: bool = false
var isDead: bool = false

var _player: Node2D
var _state: String = "chase" # chase, telegraph, dash, flurry, leap, dead
var _state_t: float = 0.0
var _atk_cd: float = 0.92
var _speed_scale: float = 1.0
var _cd_scale: float = 1.0
var _anim_t: float = 0.0
var _facing: float = 1.0
var _was_in_air: bool = false
var _slam_fired: bool = false
var _combo_idx: int = 0
var _dash_img_t: float = 0.0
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
		_spr.texture = TEX_IDLE
		_spr.hframes = 1
		_spr.vframes = 4
		_spr.frame = 0
		_sync_sprite_facing()

	if health_component:
		health_component.MAX_HEALTH = 215.0 * Randomizer.get_enemy_hp_scale()
		health_component.health = health_component.MAX_HEALTH
		GlobalScript.set_boss_health(health_component.health, health_component.MAX_HEALTH, "SPIRIT BOXER")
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
			_anim_t += delta * 14.0
			_spr.frame = mini(11, int(_anim_t))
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
		velocity.y += 980.0 * delta

	if _stun_timer > 0.0:
		_stun_timer = maxf(0.0, _stun_timer - delta)
		velocity.x = move_toward(velocity.x, 0.0, 900.0 * delta)
		move_and_slide()
		return

	_anim_t += delta
	_state_t -= delta

	match _state:
		"chase":
			_atk_cd -= delta
			if _player:
				var dx := _player.global_position.x - global_position.x
				if absf(dx) > 10.0:
					_facing = signf(dx)
				var move_spd := 175.0 * spd_mult
				velocity.x = move_toward(velocity.x, _facing * move_spd, 1300.0 * delta)
				if is_on_floor() and is_on_wall():
					velocity.y = -345.0
				if is_on_floor() and absf(dx) > 14.0 and absf(velocity.x) < 12.0:
					_stuck_timer += delta
					if _stuck_timer >= 0.30:
						_stuck_timer = 0.0
						velocity.y = -345.0
				else:
					_stuck_timer = 0.0
				_try_drop_through_platform()
			_set_anim(TEX_RUN if absf(velocity.x) > 18.0 else TEX_IDLE, 6 if absf(velocity.x) > 18.0 else 4, 12.0)

			if _atk_cd <= 0.0 and _player:
				_choose_next_attack(enraged)

		"telegraph":
			velocity.x = move_toward(velocity.x, 0.0, 1800.0 * delta)
			_set_anim(TEX_ATK1, 6, 8.0)
			if _state_t <= 0.0:
				_state = "dash"
				_state_t = 0.28
				_dash_img_t = 0.0
				velocity.x = _facing * (350.0 * spd_mult)
				AudioManager.play_sfx("jetpack_dash")
				Juice.ring(get_tree().current_scene, global_position, Color(0.45, 0.92, 1.0, 0.85), 24.0, 0.22, 1.8)

		"dash":
			velocity.x = _facing * (350.0 * spd_mult)
			_set_anim(TEX_ATK1, 6, 18.0)
			_dash_img_t -= delta
			if _dash_img_t <= 0.0:
				_dash_img_t = 0.035
				Juice.afterimage(get_tree().current_scene, _spr, Color(0.45, 0.92, 1.0, 0.45), 0.16)
			if _state_t <= 0.0 or is_on_wall():
				_end_attack(enraged)

		"flurry":
			velocity.x = _facing * (95.0 * spd_mult)
			_set_anim(TEX_ATK2, 13, 22.0)
			if _state_t <= 0.0:
				_end_attack(enraged)

		"leap":
			_set_anim(TEX_ATK3, 10, 15.0)
			if not is_on_floor():
				_was_in_air = true
			elif _was_in_air and not _slam_fired:
				_slam_fired = true
				_was_in_air = false
				Juice.shake(0.24)
				Juice.ring(get_tree().current_scene, global_position + Vector2(0, 10), Color(0.55, 0.95, 1.0, 0.9), 30.0, 0.28, 2.2)
				_fire_wave(0.0, 195.0)
				_fire_wave(PI, 195.0)
				_end_attack(enraged)
			elif _state_t <= 0.0:
				_end_attack(enraged)

	_sync_sprite_facing()

	move_and_slide()


func _choose_next_attack(enraged: bool) -> void:
	if not _player:
		return
	var dx := _player.global_position.x - global_position.x
	_facing = 1.0 if dx >= 0.0 else -1.0
	var dist := global_position.distance_to(_player.global_position)

	_combo_idx = (_combo_idx + 1) % 3
	if dist < 85.0 and _combo_idx == 1:
		_state = "flurry"
		_state_t = 0.56
		AudioManager.play_sfx("golem_attack")
	elif _combo_idx == 2 and is_on_floor():
		_state = "leap"
		_state_t = 1.15
		_was_in_air = false
		_slam_fired = false
		velocity.y = -345.0
		velocity.x = _facing * (210.0 * (1.2 if enraged else 1.0) * _speed_scale)
		AudioManager.play_sfx("jump")
	else:
		_state = "telegraph"
		_state_t = 0.24
		Juice.flash(_spr, Color(0.55, 0.95, 1.0, 1.0), 0.2)


func _end_attack(enraged: bool) -> void:
	_state = "chase"
	_atk_cd = randf_range(0.65, 1.05) * (0.72 if enraged else 1.0) * _cd_scale


func _set_anim(tex: Texture2D, vframes: int, fps: float) -> void:
	if not _spr:
		return
	if _spr.texture != tex:
		_spr.texture = tex
		_spr.hframes = 1
		_spr.vframes = vframes
		_anim_t = 0.0
	_spr.frame = int(_anim_t * fps) % maxi(1, vframes)


func _fire_wave(angle: float, spd: float) -> void:
	var b := SCN_BULLET.instantiate()
	b.global_position = global_position + Vector2(0, 6)
	b.rotation = angle
	b.speed = spd * Randomizer.get_enemy_projectile_speed_mult()
	b.attackDamage = 2
	b.modulate = Color(0.45, 0.94, 1.0)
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
	_atk_cd = maxf(_atk_cd, 0.55)
	_was_in_air = false
	_slam_fired = false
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
	var q_solid := PhysicsRayQueryParameters2D.create(global_position, global_position + Vector2(0, 28), 4)
	q_solid.collide_with_areas = false
	if not space.intersect_ray(q_solid).is_empty():
		return
	var q_plat := PhysicsRayQueryParameters2D.create(global_position, global_position + Vector2(0, 28), 8)
	q_plat.collide_with_areas = false
	if not space.intersect_ray(q_plat).is_empty():
		_drop_through_timer = 0.24
		set_collision_mask_value(4, false)
		position.y += 2.0
		velocity.y = maxf(velocity.y, 70.0)


func _sync_sprite_facing() -> void:
	if _spr:
		_spr.flip_h = _facing < 0.0
		_spr.offset = Vector2(SPRITE_OFFSET_X if _facing >= 0.0 else -SPRITE_OFFSET_X, SPRITE_OFFSET_Y)


func _on_boss_die() -> void:
	isDying = true
	isDead = true
	remove_from_group("Enemies")
	collision_layer = 0
	if has_node("HitboxComponent"):
		$HitboxComponent.set_deferred("monitorable", false)
		$HitboxComponent.set_deferred("monitoring", false)
	AudioManager.play_sfx("golem_attack")
	if _spr:
		_spr.texture = TEX_DEATH
		_spr.hframes = 1
		_spr.vframes = 12
		_anim_t = 0.0
		_sync_sprite_facing()
