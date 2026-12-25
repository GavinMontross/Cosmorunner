extends CharacterBody2D
## Mecha-Stone Colossus Boss:
## Hovering rune-stone mech with homing rocket-arm barrages, fortified Aegis shield phase
## (65% damage mitigation + radial burst), and a telegraphed sweeping cyan laser beam.

const SCN_BULLET := preload("res://Scenes/Enemies/enemyBullet.tscn")
const TEX_SHEET := preload("res://Assets/Expansion/Bosses/MechaGolem/Character_sheet.png")
const TEX_LASER := preload("res://Assets/Expansion/Bosses/MechaGolem/Laser_sheet.png")
const TEX_ARM := preload("res://Assets/Expansion/Bosses/MechaGolem/arm_projectile_glowing.png")

# Verified row layout in Character_sheet.png (10x10 of 100x100)
const ROW_IDLE := 0       # 4f
const ROW_CHARGE := 1     # 8f
const ROW_ROCKET := 2     # 9f
const ROW_SHIELD := 3     # 8f
const ROW_SLAM := 4       # 7f
const ROW_LASER := 5      # 7f
const ROW_HOVER := 6      # 10f
const ROW_DEATH := 7      # 14f across rows 7 & 8 (frames 70..83)

const LASER_ORIGIN_LOCAL := Vector2(0.0, -23.0)
const LASER_LENGTH := 355.0
const LASER_HALF_WIDTH := 16.0

@export var health_component: HealthComponent

var isDying: bool = false
var isDead: bool = false

var _arena_bounds: Rect2 = Rect2(64.0, 64.0, 544.0, 224.0)
var _player: Node2D = null
var _state: String = "hover" # hover, rocket, shield, laser_charge, laser_fire, dead
var _state_t: float = 0.0
var _state_dur: float = 1.0
var _atk_cd: float = 1.15
var _speed_scale: float = 1.0
var _cd_scale: float = 1.0
var _anim_t: float = 0.0
var _move_t: float = 0.0
var _facing: float = -1.0
var _action_fired: bool = false
var _combo_idx: int = 0
var _shield_active: bool = false
var _laser_angle: float = PI
var _laser_hit_cd: float = 0.0
var _stun_timer: float = 0.0
var _base_modulate: Color = Color.WHITE
var _active_rockets: Array[Node2D] = []

@onready var _spr: Sprite2D = $Sprite
@onready var _laser_spr: Sprite2D = $LaserSprite
@onready var _warn_line: Line2D = $LaserWarnLine


func _ready() -> void:
	_speed_scale = Randomizer.get_enemy_speed_mult()
	_cd_scale = Randomizer.get_enemy_cooldown_mult()
	_atk_cd *= _cd_scale
	if not is_in_group("Enemies"):
		add_to_group("Enemies")
	if not is_in_group("boss"):
		add_to_group("boss")

	_compute_arena_bounds()

	if _spr:
		_base_modulate = _spr.modulate
		_spr.texture = TEX_SHEET
		_spr.hframes = 10
		_spr.vframes = 10
		_spr.frame = 0
	if _laser_spr:
		_laser_spr.texture = TEX_LASER
		_laser_spr.vframes = 15
		_laser_spr.centered = false
		_laser_spr.offset = Vector2(-52.0, -33.0)
		_laser_spr.visible = false
	if _warn_line:
		_warn_line.visible = false
		_warn_line.width = 2.0
		_warn_line.default_color = Color(0.42, 0.96, 1.0, 0.65)

	if health_component:
		health_component.MAX_HEALTH = 240.0 * Randomizer.get_enemy_hp_scale()
		health_component.health = health_component.MAX_HEALTH
		GlobalScript.set_boss_health(health_component.health, health_component.MAX_HEALTH, "MECHA-STONE COLOSSUS")
		health_component.takeDamage.connect(func():
			if is_instance_valid(health_component):
				GlobalScript.set_boss_health(health_component.health, health_component.MAX_HEALTH)
		)
		health_component.bossDie.connect(_on_boss_die)

	_player = get_tree().get_first_node_in_group("player") as Node2D


func _compute_arena_bounds() -> void:
	var parent := get_parent()
	if not parent:
		return
	var tm := parent.get_node_or_null("TileMap") as TileMap
	if not tm:
		return
	var used := tm.get_used_rect()
	if used.size.x > 6 and used.size.y > 6:
		var x0 := float(used.position.x + 3) * 16.0
		var y0 := float(used.position.y + 3) * 16.0
		var x1 := float(used.end.x - 3) * 16.0
		var y1 := float(used.end.y - 4) * 16.0
		_arena_bounds = Rect2(x0, y0, maxf(120.0, x1 - x0), maxf(100.0, y1 - y0))


func filter_incoming_attack(attack: Attack) -> Attack:
	if _shield_active and attack != null:
		var mitigated := Attack.new()
		mitigated.attack_damage = maxf(1.0, attack.attack_damage * 0.35)
		mitigated.attack_position = attack.attack_position
		mitigated.is_crit = attack.is_crit
		mitigated.is_aoe = attack.is_aoe
		AudioManager.play_sfx("shield_deflect", 0.08)
		if _spr:
			Juice.flash(_spr, Color(0.5, 1.4, 1.8, 1.0), 0.1, Color(0.75, 1.15, 1.35))
		return mitigated
	return attack


func _physics_process(delta: float) -> void:
	_update_rockets(delta)

	if isDead or isDying:
		velocity = Vector2.ZERO
		_hide_laser()
		if _spr:
			_anim_t += delta * 9.5
			_spr.frame = mini(83, ROW_DEATH * 10 + int(_anim_t))
		return

	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D

	var enraged := health_component != null and health_component.health <= health_component.MAX_HEALTH * 0.5
	var spd_mult := (1.22 if enraged else 1.0) * _speed_scale

	if _stun_timer > 0.0:
		_stun_timer = maxf(0.0, _stun_timer - delta)
		_hide_laser()
		velocity = velocity.move_toward(Vector2.ZERO, 420.0 * delta)
		move_and_slide()
		return

	_anim_t += delta
	_move_t += delta * spd_mult
	_state_t -= delta
	if _laser_hit_cd > 0.0:
		_laser_hit_cd -= delta

	match _state:
		"hover":
			_atk_cd -= delta
			_shield_active = false
			_hide_laser()
			var cx := _arena_bounds.position.x + _arena_bounds.size.x * 0.5
			var target_x := cx + sin(_move_t * 0.72) * (_arena_bounds.size.x * 0.30)
			var target_y := _arena_bounds.position.y + _arena_bounds.size.y * 0.42 + cos(_move_t * 1.15) * 28.0
			var desired := (Vector2(target_x, target_y) - global_position).limit_length(115.0 * spd_mult)
			velocity = velocity.lerp(desired, 4.0 * delta)
			if _player and absf(_player.global_position.x - global_position.x) > 12.0:
				_facing = signf(_player.global_position.x - global_position.x)
			if _spr:
				var f := int(_anim_t * 10.0) % 10
				_spr.frame = ROW_HOVER * 10 + f
				_spr.modulate = _base_modulate
			if _atk_cd <= 0.0 and _player:
				_choose_next_attack(enraged)

		"rocket":
			velocity = velocity.lerp(Vector2.ZERO, 6.0 * delta)
			if _spr:
				var r_k := clampf(1.0 - _state_t / maxf(0.01, _state_dur), 0.0, 1.0)
				_spr.frame = ROW_ROCKET * 10 + mini(8, int(r_k * 8.99))
			if not _action_fired and _state_t <= 0.48:
				_action_fired = true
				_fire_rocket_barrage(3 if enraged else 2)
			if _state_t <= 0.0:
				_end_attack(enraged)

		"shield":
			velocity = velocity.lerp(Vector2.ZERO, 6.0 * delta)
			_shield_active = true
			if _spr:
				_spr.frame = ROW_SHIELD * 10 + (int(_anim_t * 10.0) % 8)
				_spr.modulate = Color(0.75, 1.18, 1.42)
			if not _action_fired and _state_t <= 0.16:
				_action_fired = true
				_shield_active = false
				AudioManager.play_sfx("explosion")
				Juice.ring(get_tree().current_scene, global_position, Color(0.38, 0.96, 1.0, 0.92), 46.0, 0.36, 2.5)
				var cnt := 10 if enraged else 8
				for i in cnt:
					var ang := float(i) * (TAU / float(cnt))
					_spawn_orb(ang, 170.0, Color(0.42, 0.96, 1.0))
			if _state_t <= 0.0:
				_shield_active = false
				if _spr:
					_spr.modulate = _base_modulate
				_end_attack(enraged)

		"laser_charge":
			velocity = velocity.lerp(Vector2.ZERO, 8.0 * delta)
			var charge_k := clampf(1.0 - _state_t / maxf(0.01, _state_dur), 0.0, 1.0)
			if _spr:
				_spr.frame = ROW_LASER * 10 + mini(6, int(charge_k * 6.99))
			# Track slightly during early charge, lock cleanly for final 0.32s so player can dodge!
			if _player and _state_t > 0.32:
				_laser_angle = (global_position + LASER_ORIGIN_LOCAL).angle_to_point(_player.global_position)
				_facing = 1.0 if cos(_laser_angle) >= 0.0 else -1.0
			var frame_idx := 1 + mini(7, int(charge_k * 7.99))
			if _laser_spr:
				_laser_spr.visible = true
				_laser_spr.position = LASER_ORIGIN_LOCAL
				_laser_spr.rotation = _laser_angle
				_laser_spr.frame = frame_idx
			if _warn_line:
				_warn_line.visible = true
				var p0 := LASER_ORIGIN_LOCAL
				var p1 := p0 + Vector2.RIGHT.rotated(_laser_angle) * LASER_LENGTH
				_warn_line.points = PackedVector2Array([p0, p1])
				_warn_line.default_color = Color(0.45, 0.96, 1.0, 0.35 + 0.55 * sin(charge_k * 24.0))
			if _state_t <= 0.0:
				_state = "laser_fire"
				_state_t = 0.60
				_state_dur = _state_t
				_laser_hit_cd = 0.0
				if _warn_line:
					_warn_line.visible = false
				AudioManager.play_sfx("explosion")
				Juice.shake(0.26)

		"laser_fire":
			velocity = velocity.lerp(Vector2.ZERO, 8.0 * delta)
			if _spr:
				_spr.frame = ROW_LASER * 10 + 6
			var fire_k := clampf(1.0 - _state_t / maxf(0.01, _state_dur), 0.0, 1.0)
			if _laser_spr:
				_laser_spr.visible = true
				_laser_spr.position = LASER_ORIGIN_LOCAL
				_laser_spr.rotation = _laser_angle
				_laser_spr.frame = 9 + mini(5, int(fire_k * 5.99))
			_check_laser_hit()
			if _state_t <= 0.0:
				_hide_laser()
				_end_attack(enraged)

	if _spr:
		_spr.flip_h = _facing < 0.0
	move_and_slide()
	global_position.x = clampf(global_position.x, _arena_bounds.position.x, _arena_bounds.end.x)
	global_position.y = clampf(global_position.y, _arena_bounds.position.y, _arena_bounds.end.y)


func _choose_next_attack(enraged: bool) -> void:
	_action_fired = false
	_combo_idx = (_combo_idx + 1) % 3
	if _combo_idx == 0:
		_state = "rocket"
		_state_t = 0.95
		_state_dur = _state_t
		AudioManager.play_sfx("skull_attack")
	elif _combo_idx == 1:
		_state = "shield"
		_state_t = 1.60
		_state_dur = _state_t
		AudioManager.play_sfx("shield_deflect")
		Juice.ring(get_tree().current_scene, global_position, Color(0.42, 0.96, 1.0, 0.85), 34.0, 0.30, 2.0)
	else:
		_state = "laser_charge"
		_state_t = 0.75 if not enraged else 0.64
		_state_dur = _state_t
		if _player:
			_laser_angle = (global_position + LASER_ORIGIN_LOCAL).angle_to_point(_player.global_position)
			_facing = 1.0 if cos(_laser_angle) >= 0.0 else -1.0
		AudioManager.play_sfx("lightning")


func _end_attack(enraged: bool) -> void:
	_state = "hover"
	_atk_cd = randf_range(0.95, 1.38) * (0.76 if enraged else 1.0) * _cd_scale


func _fire_rocket_barrage(count: int) -> void:
	if not _player or not get_parent():
		return
	var base_ang := global_position.angle_to_point(_player.global_position)
	for i in count:
		var spread := (float(i) - float(count - 1) * 0.5) * 0.34
		var b := SCN_BULLET.instantiate() as Node2D
		b.global_position = global_position + Vector2(_facing * 26.0, -10.0)
		b.rotation = base_ang + spread
		b.set("speed", 165.0 * Randomizer.get_enemy_projectile_speed_mult())
		b.set("attackDamage", 2)
		b.set("max_lifetime", 3.6)
		b.set_meta("homing_life", 1.8)
		get_parent().add_child(b)
		var orig := b.get_node_or_null("AnimatedSprite2D") as CanvasItem
		if orig:
			orig.visible = false
		var arm := Sprite2D.new()
		arm.name = "RocketArmSpr"
		arm.texture = TEX_ARM
		arm.hframes = 3
		arm.vframes = 3
		arm.frame = 0
		arm.offset = Vector2.ZERO
		arm.flip_h = false
		arm.scale = Vector2(0.95, 0.95)
		b.add_child(arm)
		_active_rockets.append(b)
	AudioManager.play_sfx("golem_attack")


func _update_rockets(delta: float) -> void:
	for i in range(_active_rockets.size() - 1, -1, -1):
		var r := _active_rockets[i]
		if not is_instance_valid(r) or not r.is_in_group("EnemyBullets"):
			_active_rockets.remove_at(i)
			continue
		var arm := r.get_node_or_null("RocketArmSpr") as Sprite2D
		if arm:
			arm.frame = int(_anim_t * 14.0) % 6
		var life := float(r.get_meta("homing_life", 0.0))
		if life > 0.0 and is_instance_valid(_player):
			r.set_meta("homing_life", life - delta)
			var target_ang := r.global_position.angle_to_point(_player.global_position)
			var diff := wrapf(target_ang - r.rotation, -PI, PI)
			r.rotation += clampf(diff, -1.65 * delta, 1.65 * delta)


func _spawn_orb(angle: float, spd: float, tint: Color) -> void:
	var b := SCN_BULLET.instantiate()
	b.global_position = global_position
	b.rotation = angle
	b.speed = spd * Randomizer.get_enemy_projectile_speed_mult()
	b.attackDamage = 2
	b.modulate = tint
	if get_parent():
		get_parent().add_child(b)


func _check_laser_hit() -> void:
	if _laser_hit_cd > 0.0 or not is_instance_valid(_player):
		return
	var p0 := global_position + LASER_ORIGIN_LOCAL
	var dir := Vector2.RIGHT.rotated(_laser_angle)
	var p1 := p0 + dir * LASER_LENGTH
	var closest := Geometry2D.get_closest_point_to_segment(_player.global_position, p0, p1)
	if _player.global_position.distance_to(closest) <= LASER_HALF_WIDTH:
		var hb := _player.get_node_or_null("PlayerHitboxComponent") as HitboxComponent
		if hb:
			_laser_hit_cd = 0.42
			var atk := Attack.new()
			atk.attack_damage = 3.0
			atk.attack_position = p0
			hb.damage(atk)


func _hide_laser() -> void:
	if _laser_spr:
		_laser_spr.visible = false
	if _warn_line:
		_warn_line.visible = false


func _on_hitbox_component_area_entered(area: Area2D) -> void:
	if isDying or isDead:
		return
	if area is HitboxComponent and area.name == "PlayerHitboxComponent":
		var atk := Attack.new()
		atk.attack_damage = 2.5
		atk.attack_position = global_position
		(area as HitboxComponent).damage(atk)


func apply_parry_stun(from_pos: Vector2, duration: float = 0.35) -> void:
	if _shield_active:
		return
	_stun_timer = maxf(_stun_timer, minf(duration, 0.35))
	_state = "hover"
	_atk_cd = maxf(_atk_cd, 0.72)
	_hide_laser()
	var away := (global_position - from_pos).normalized()
	velocity = away * 120.0 if away != Vector2.ZERO else Vector2.UP * 80.0
	if _spr:
		Juice.flash(_spr, Color(1.6, 1.45, 0.85, 1.0), 0.16, _base_modulate)


func _on_boss_die() -> void:
	isDying = true
	isDead = true
	_shield_active = false
	_hide_laser()
	remove_from_group("Enemies")
	collision_layer = 0
	if has_node("HitboxComponent"):
		$HitboxComponent.set_deferred("monitorable", false)
		$HitboxComponent.set_deferred("monitoring", false)
	AudioManager.play_sfx("explosion")
	_anim_t = 0.0
