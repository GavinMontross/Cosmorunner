extends CharacterBody2D
## Ground Slime AI: idle patrol, aggro chase, wall-hop, telegraphed dash attack, clean animations.

@export var pathfinding_component: PathfindingComponent

const ACCEL := 900.0
const DECEL := 1400.0

var gravity: float = 980.0
@export var maxSpeed: float = 95.0
var dashSpeed: float = 235.0
var dashDuration: float = 0.45
var dashCooldown: float = 1.65

var isDashing: bool = false
var canDash: bool = true
var isDead: bool = false
var runIntoDamage: float = 2.0

var _is_telegraphing: bool = false
var _telegraph_seq: int = 0
var _patrol_dir: float = 1.0
var _patrol_timer: float = 2.0
var _dash_dir: float = 1.0
var _dash_timer := Timer.new()
var _cooldown_timer := Timer.new()
var _state_machine: AnimationNodeStateMachinePlayback
var _last_anim: String = ""
var _drop_through_timer: float = 0.0
var _stuck_timer: float = 0.0
var _stun_timer: float = 0.0
var _was_stunned: bool = false
var _base_modulate: Color = Color.WHITE


func _ready() -> void:
	var spd_mult := Randomizer.get_enemy_speed_mult()
	maxSpeed *= spd_mult
	dashSpeed *= spd_mult
	dashCooldown *= Randomizer.get_enemy_cooldown_mult()
	_dash_timer.one_shot = true
	_cooldown_timer.one_shot = true
	add_child(_dash_timer)
	add_child(_cooldown_timer)
	_dash_timer.timeout.connect(_on_dashTimer_timeout)
	_cooldown_timer.timeout.connect(_on_cooldownTimer_timeout)

	$AnimationTree.active = true
	_state_machine = $AnimationTree.get("parameters/playback")
	if has_node("Sprite"):
		_base_modulate = $Sprite.modulate
	$AnimatedSprite2D.visible = false
	_patrol_dir = 1.0 if randf() > 0.5 else -1.0


func _on_dashTimer_timeout() -> void:
	isDashing = false
	$Sprite.modulate = _base_modulate


func _on_cooldownTimer_timeout() -> void:
	canDash = true


func _physics_process(delta: float) -> void:
	if isDead:
		velocity = Vector2.ZERO
		$HitboxComponent.monitorable = false
		$HitboxComponent.monitoring = false
		return

	if _drop_through_timer > 0.0:
		_drop_through_timer -= delta
		if _drop_through_timer <= 0.0:
			set_collision_mask_value(4, true)

	if not is_on_floor():
		velocity.y += gravity * delta

	if _stun_timer > 0.0:
		_stun_timer = maxf(0.0, _stun_timer - delta)
		_was_stunned = true
		velocity.x = move_toward(velocity.x, 0.0, DECEL * delta)
		$Sprite.modulate = Color(1.4, 1.35, 0.85) if int(_stun_timer * 14.0) % 2 == 0 else _base_modulate
		move_and_slide()
		return
	elif _was_stunned:
		_was_stunned = false
		$Sprite.modulate = _base_modulate

	var aggro := pathfinding_component != null and pathfinding_component.isInVision()
	var move_dir := 0.0

	if isDashing:
		velocity.x = _dash_dir * dashSpeed
		if is_on_floor() and is_on_wall():
			velocity.y = -320.0
	elif _is_telegraphing:
		velocity.x = move_toward(velocity.x, 0.0, DECEL * delta)
	elif aggro:
		move_dir = float(pathfinding_component.sendMovement(self))
		velocity.x = move_toward(velocity.x, move_dir * maxSpeed, ACCEL * delta)
		if is_on_floor() and is_on_wall():
			velocity.y = -345.0 # Hop over 3-4 tile ledges cleanly
		if is_on_floor() and absf(move_dir) > 0.1 and absf(velocity.x) < 12.0:
			_stuck_timer += delta
			if _stuck_timer >= 0.22:
				_stuck_timer = 0.0
				velocity.y = -345.0
		else:
			_stuck_timer = 0.0
		_try_drop_through_platform()
		_try_telegraph_dash(move_dir)
	else:
		# Gentle idle patrol instead of standing frozen
		_patrol_timer -= delta
		if _patrol_timer <= 0.0 or is_on_wall():
			_patrol_dir = -_patrol_dir
			_patrol_timer = randf_range(1.6, 2.8)
		move_dir = _patrol_dir
		velocity.x = move_toward(velocity.x, move_dir * (maxSpeed * 0.45), ACCEL * delta)

	move_and_slide()
	_update_anim(move_dir)


func _try_telegraph_dash(dir_to_player: float) -> void:
	if not canDash or isDashing or _is_telegraphing or not is_on_floor() or dir_to_player == 0.0:
		return
	var p := pathfinding_component.get_player()
	if not p or global_position.distance_to(p.global_position) > 95.0:
		return
	_telegraph_seq += 1
	var seq := _telegraph_seq
	_is_telegraphing = true
	canDash = false
	_dash_dir = dir_to_player
	Juice.stretch($Sprite, Vector2.ONE, 0.25, 0.2)
	Juice.ring(get_tree().current_scene, global_position, Color(1.0, 0.65, 0.2, 0.8), 14.0, 0.22, 1.2)
	await get_tree().create_timer(0.22).timeout
	if not is_inside_tree() or seq != _telegraph_seq:
		return
	_is_telegraphing = false
	if isDead or _stun_timer > 0.0:
		if not isDead and not canDash and _cooldown_timer.is_stopped():
			_cooldown_timer.start(dashCooldown)
		return
	AudioManager.play_sfx("slime_attack")
	isDashing = true
	_dash_timer.start(dashDuration)
	_cooldown_timer.start(dashCooldown)


func _update_anim(dir: float) -> void:
	if dir > 0.0:
		$Sprite.flip_h = true
	elif dir < 0.0:
		$Sprite.flip_h = false

	var next_anim := "idle"
	if isDashing:
		next_anim = "attack"
	elif absf(velocity.x) > 10.0:
		next_anim = "move"

	if _state_machine and next_anim != _last_anim:
		_last_anim = next_anim
		_state_machine.travel(next_anim)


func _on_hitbox_component_area_entered(area) -> void:
	if isDead:
		return
	if area is HitboxComponent and area.name == "PlayerHitboxComponent":
		var attack := Attack.new()
		attack.attack_damage = runIntoDamage
		attack.attack_position = global_position
		(area as HitboxComponent).damage(attack)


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


func apply_parry_stun(from_pos: Vector2, duration: float = 1.1) -> void:
	_stun_timer = maxf(_stun_timer, duration)
	_telegraph_seq += 1
	_is_telegraphing = false
	isDashing = false
	_dash_timer.stop()
	if has_node("Sprite"):
		$Sprite.modulate = _base_modulate
	if not canDash and _cooldown_timer.is_stopped():
		_cooldown_timer.start(dashCooldown)
	var away := signf(global_position.x - from_pos.x)
	if away == 0.0:
		away = 1.0
	velocity = Vector2(away * 220.0, -140.0)


func _on_health_component_die_animation() -> void:
	isDead = true
	Juice.play_enemy_death(self)
