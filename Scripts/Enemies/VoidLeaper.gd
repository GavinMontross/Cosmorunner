extends CharacterBody2D
## Void Leaper: agile ambush predator that telegraphs a Line2D aim vector for 0.38s
## then launches a high-speed parabolic pounce across platforms (no projectiles).

@export var pathfinding_component: PathfindingComponent

const ACCEL: float = 950.0
const GRAVITY: float = 980.0
var maxSpeed: float = 128.0
const HOP_VY: float = -345.0
const MAX_POUNCE_AIR_T: float = 1.15

var isDead: bool = false
var runIntoDamage: float = 2.0

var _anim_t: float = 0.0
var _pounce_cd: float = 1.2
var _cd_scale: float = 1.0
var _is_telegraphing: bool = false
var _is_pouncing: bool = false
var _pounce_air_t: float = 0.0
var _pounce_seq: int = 0
var _stuck_timer: float = 0.0
var _patrol_dir: float = 1.0
var _patrol_timer: float = 2.0
var _drop_through_timer: float = 0.0
var _stun_timer: float = 0.0
var _was_stunned: bool = false
var _base_modulate: Color = Color.WHITE
var _telegraph_line: Line2D

@onready var _sprite: Sprite2D = $Sprite2D


func _ready() -> void:
	maxSpeed *= Randomizer.get_enemy_speed_mult()
	_cd_scale = Randomizer.get_enemy_cooldown_mult()
	_pounce_cd *= _cd_scale
	if not is_in_group("Enemies"):
		add_to_group("Enemies")
	if _sprite:
		_base_modulate = _sprite.modulate
	_patrol_dir = 1.0 if randf() > 0.5 else -1.0
	_patrol_timer = randf_range(1.4, 2.6)
	_telegraph_line = Line2D.new()
	_telegraph_line.width = 1.6
	_telegraph_line.default_color = Color(0.88, 0.38, 1.0, 0.85)
	_telegraph_line.visible = false
	_telegraph_line.z_index = 5
	add_child(_telegraph_line)


func _physics_process(delta: float) -> void:
	if isDead:
		velocity = Vector2.ZERO
		$HitboxComponent.monitorable = false
		$HitboxComponent.monitoring = false
		if _telegraph_line:
			_telegraph_line.visible = false
		return

	if _drop_through_timer > 0.0:
		_drop_through_timer -= delta
		if _drop_through_timer <= 0.0:
			set_collision_mask_value(4, true)

	if not is_on_floor():
		velocity.y += GRAVITY * delta
	elif _is_pouncing and velocity.y >= 0.0:
		_is_pouncing = false
		_pounce_air_t = 0.0

	if _stun_timer > 0.0:
		_stun_timer = maxf(0.0, _stun_timer - delta)
		velocity.x = move_toward(velocity.x, 0.0, 900.0 * delta)
		if _sprite:
			_sprite.modulate = _base_modulate if _stun_timer <= 0.0 else (Color(1.4, 1.35, 0.85) if int(_stun_timer * 14.0) % 2 == 0 else _base_modulate)
		move_and_slide()
		_was_stunned = _stun_timer > 0.0
		return
	elif _was_stunned:
		_was_stunned = false
		if _sprite:
			_sprite.modulate = _base_modulate

	_pounce_cd = maxf(0.0, _pounce_cd - delta)
	var aggro := pathfinding_component != null and pathfinding_component.isInVision()
	var player := pathfinding_component.get_player() if pathfinding_component else null

	if _is_telegraphing:
		velocity.x = move_toward(velocity.x, 0.0, 1400.0 * delta)
		if _telegraph_line and player and is_instance_valid(player):
			_telegraph_line.points = PackedVector2Array([Vector2.ZERO, (player.global_position - global_position).limit_length(72.0)])
	elif _is_pouncing:
		_pounce_air_t += delta
		if is_on_wall() or is_on_ceiling() or _pounce_air_t >= MAX_POUNCE_AIR_T:
			_is_pouncing = false
			_pounce_air_t = 0.0
			_pounce_cd = 0.85 * _cd_scale
			if is_on_wall() and player and is_instance_valid(player) and player.global_position.y < global_position.y + 12.0:
				velocity.y = minf(velocity.y, -220.0)
			elif is_on_ceiling():
				velocity.y = maxf(velocity.y, 40.0)
	elif aggro and player and is_instance_valid(player):
		var dir := float(pathfinding_component.sendMovement(self))
		velocity.x = move_toward(velocity.x, dir * maxSpeed, ACCEL * delta)
		if is_on_floor() and is_on_wall():
			velocity.y = HOP_VY
		if is_on_floor() and absf(dir) > 0.1 and absf(velocity.x) < 12.0:
			_stuck_timer += delta
			if _stuck_timer >= 0.22:
				_stuck_timer = 0.0
				velocity.y = HOP_VY
				velocity.x = dir * maxSpeed * 0.8
		else:
			_stuck_timer = 0.0
		if is_on_floor() and player.global_position.y < global_position.y - 44.0 and absf(player.global_position.x - global_position.x) < 72.0 and _pounce_cd > 0.2:
			velocity.y = HOP_VY
		_try_drop_through_platform()
		if _pounce_cd <= 0.0 and is_on_floor() and not is_on_wall() and global_position.distance_to(player.global_position) <= 210.0 and _has_pounce_clearance(player):
			_start_pounce(player)
	else:
		_stuck_timer = 0.0
		_patrol_timer -= delta
		if _patrol_timer <= 0.0 or is_on_wall():
			_patrol_dir = -_patrol_dir
			_patrol_timer = randf_range(1.6, 2.8)
		velocity.x = move_toward(velocity.x, _patrol_dir * (maxSpeed * 0.4), ACCEL * delta)

	move_and_slide()

	if _sprite:
		if absf(velocity.x) > 5.0:
			_sprite.flip_h = velocity.x < 0.0
		var moving := absf(velocity.x) > 8.0 or _is_pouncing
		_anim_t += delta * (10.0 if _is_pouncing else 7.0)
		_sprite.frame = (4 if moving else 0) + (int(_anim_t) % 4)


func _has_pounce_clearance(player: Node2D) -> bool:
	var space := get_world_2d().direct_space_state
	if not space:
		return true
	var pdir := signf(player.global_position.x - global_position.x)
	if pdir == 0.0:
		return true
	var q := PhysicsRayQueryParameters2D.create(global_position, global_position + Vector2(pdir * 20.0, -4.0), 4)
	q.collide_with_areas = false
	return space.intersect_ray(q).is_empty()


func _start_pounce(player: Node2D) -> void:
	_pounce_seq += 1
	var seq := _pounce_seq
	_is_telegraphing = true
	_pounce_cd = 1.55 * _cd_scale
	if _telegraph_line:
		_telegraph_line.visible = true
		_telegraph_line.points = PackedVector2Array([Vector2.ZERO, (player.global_position - global_position).limit_length(72.0)])
	if _sprite:
		Juice.squash(_sprite, Vector2.ONE, 0.20, 0.32)

	await get_tree().create_timer(0.38).timeout
	if not is_inside_tree() or seq != _pounce_seq:
		return
	_is_telegraphing = false
	if is_instance_valid(_telegraph_line):
		_telegraph_line.visible = false
	if isDead or _stun_timer > 0.0:
		return

	var p := pathfinding_component.get_player() if pathfinding_component else null
	if not p or not is_instance_valid(p):
		return
	var dir_x := 1.0 if p.global_position.x >= global_position.x else -1.0
	_is_pouncing = true
	_pounce_air_t = 0.0
	velocity = Vector2(dir_x * 260.0, -290.0)
	AudioManager.play_sfx("bat_attack")


func _try_drop_through_platform() -> void:
	if _drop_through_timer > 0.0 or not is_on_floor():
		return
	var player := pathfinding_component.get_player() if pathfinding_component else null
	if not player or player.global_position.y - global_position.y <= 28.0:
		return
	var space := get_world_2d().direct_space_state
	if not space:
		return
	var q_solid := PhysicsRayQueryParameters2D.create(global_position, global_position + Vector2(0, 22), 4)
	q_solid.collide_with_areas = false
	if not space.intersect_ray(q_solid).is_empty():
		return
	var q_plat := PhysicsRayQueryParameters2D.create(global_position, global_position + Vector2(0, 22), 8)
	q_plat.collide_with_areas = false
	if not space.intersect_ray(q_plat).is_empty():
		_drop_through_timer = 0.22
		set_collision_mask_value(4, false)
		position.y += 2.0
		velocity.y = maxf(velocity.y, 65.0)


func _on_hitbox_component_area_entered(area: Area2D) -> void:
	if isDead:
		return
	if area is HitboxComponent and area.name == "PlayerHitboxComponent":
		var atk := Attack.new()
		atk.attack_damage = runIntoDamage
		atk.attack_position = global_position
		(area as HitboxComponent).damage(atk)


func apply_parry_stun(from_pos: Vector2, duration: float = 1.1) -> void:
	_stun_timer = maxf(_stun_timer, duration)
	_pounce_seq += 1
	_is_telegraphing = false
	_is_pouncing = false
	_pounce_air_t = 0.0
	if _telegraph_line:
		_telegraph_line.visible = false
	var away := signf(global_position.x - from_pos.x)
	if away == 0.0:
		away = 1.0
	velocity = Vector2(away * 220.0, -140.0)


func _on_health_component_die_animation() -> void:
	isDead = true
	Juice.play_enemy_death(self)
