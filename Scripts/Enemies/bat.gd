extends CharacterBody2D
## Smooth flying Bat AI: figure-8 hover idle, smooth velocity steering, telegraphed swoop dash.

@export var pathfinding_component: PathfindingComponent
@export var health_component: HealthComponent

@export var maxSpeed: float = 115.0
var dashSpeed: float = 250.0
var dashDuration: float = 0.55
var dashCooldown: float = 1.75
var runIntoDamage: float = 2.0

var isDashing: bool = false
var canDash: bool = true
var isDead: bool = false

var _is_telegraphing: bool = false
var _swoop_seq: int = 0
var _dash_vec: Vector2 = Vector2.RIGHT
var _hover_t: float = 0.0
var _stun_timer: float = 0.0
var _was_stunned: bool = false
var _base_modulate: Color = Color.WHITE
var _dash_timer := Timer.new()
var _cooldown_timer := Timer.new()
var _state_machine: AnimationNodeStateMachinePlayback
var _last_anim: String = ""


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
	$AnimatedSprite2D.visible = false
	if has_node("Sprite"):
		_base_modulate = $Sprite.modulate
	if has_node("AnimationTree"):
		$AnimationTree.active = false
	if has_node("AnimationPlayer"):
		$AnimationPlayer.speed_scale = 1.4
		$AnimationPlayer.play("idle")
	_hover_t = randf() * TAU


func _on_dashTimer_timeout() -> void:
	isDashing = false


func _on_cooldownTimer_timeout() -> void:
	canDash = true


func _physics_process(delta: float) -> void:
	if isDead:
		velocity = Vector2.ZERO
		$HitboxComponent.monitorable = false
		$HitboxComponent.monitoring = false
		return

	if _stun_timer > 0.0:
		_stun_timer = maxf(0.0, _stun_timer - delta)
		_was_stunned = true
		velocity = velocity.move_toward(Vector2.ZERO, 400.0 * delta)
		$Sprite.modulate = Color(1.4, 1.35, 0.85) if int(_stun_timer * 14.0) % 2 == 0 else _base_modulate
		move_and_slide()
		return
	elif _was_stunned:
		_was_stunned = false
		$Sprite.modulate = _base_modulate

	_hover_t += delta * 2.5
	var aggro := pathfinding_component != null and pathfinding_component.isInVision()
	var player := pathfinding_component.get_player() if pathfinding_component else null

	if isDashing:
		velocity = _dash_vec * dashSpeed
	elif _is_telegraphing:
		velocity = velocity.lerp(Vector2.ZERO, 10.0 * delta)
	elif aggro and player:
		var dir := (player.global_position - global_position).normalized()
		var hover := Vector2(0.0, sin(_hover_t) * 14.0)
		var desired := _steer_around_walls(dir * maxSpeed + hover, player.global_position)
		velocity = velocity.lerp(desired, 5.5 * delta)
		_try_swoop(player)
	else:
		# Smooth figure-8 hover while waiting
		var idle_vel := Vector2(cos(_hover_t * 0.6) * 22.0, sin(_hover_t * 1.2) * 14.0)
		velocity = velocity.lerp(idle_vel, 4.0 * delta)

	move_and_slide()
	_update_anim()


func _steer_around_walls(desired: Vector2, target_pos: Vector2) -> Vector2:
	if desired.length_squared() < 1.0:
		return desired
	var space := get_world_2d().direct_space_state
	if not space:
		return desired
	var look_dir := desired.normalized()
	var q := PhysicsRayQueryParameters2D.create(global_position, global_position + look_dir * 26.0, 4)
	q.collide_with_areas = false
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return desired
	var n: Vector2 = hit["normal"]
	var tangent := Vector2(-n.y, n.x)
	if tangent.dot(target_pos - global_position) < 0.0:
		tangent = -tangent
	return (tangent + n * 0.35).normalized() * maxSpeed


func _try_swoop(player: Node2D) -> void:
	if not canDash or isDashing or _is_telegraphing:
		return
	if global_position.distance_to(player.global_position) > 125.0:
		return
	_swoop_seq += 1
	var seq := _swoop_seq
	_is_telegraphing = true
	canDash = false
	_dash_vec = (player.global_position - global_position).normalized()
	Juice.ring(get_tree().current_scene, global_position, Color(1.0, 0.55, 0.25, 0.85), 14.0, 0.24, 1.2)
	await get_tree().create_timer(0.24).timeout
	if not is_inside_tree() or seq != _swoop_seq:
		return
	_is_telegraphing = false
	if isDead or _stun_timer > 0.0:
		if not isDead and not canDash and _cooldown_timer.is_stopped():
			_cooldown_timer.start(dashCooldown)
		return
	AudioManager.play_sfx("bat_attack")
	isDashing = true
	_dash_timer.start(dashDuration)
	_cooldown_timer.start(dashCooldown)


func _update_anim() -> void:
	if absf(velocity.x) > 4.0:
		$Sprite.flip_h = velocity.x < 0.0
	if not has_node("AnimationPlayer"):
		return
	var next_anim := "attack" if isDashing else "idle"
	if next_anim != _last_anim or not $AnimationPlayer.is_playing():
		_last_anim = next_anim
		$AnimationPlayer.speed_scale = 1.4
		$AnimationPlayer.play(next_anim)
		if next_anim == "attack":
			$AnimationPlayer.queue("idle")


func _on_hitbox_component_area_entered(area) -> void:
	if isDead:
		return
	if area is HitboxComponent and area.name == "PlayerHitboxComponent":
		var attack := Attack.new()
		attack.attack_damage = runIntoDamage
		attack.attack_position = global_position
		(area as HitboxComponent).damage(attack)


func apply_parry_stun(from_pos: Vector2, duration: float = 1.1) -> void:
	_stun_timer = maxf(_stun_timer, duration)
	_swoop_seq += 1
	isDashing = false
	_is_telegraphing = false
	_dash_timer.stop()
	if has_node("Sprite"):
		$Sprite.modulate = _base_modulate
	if not canDash and _cooldown_timer.is_stopped():
		_cooldown_timer.start(dashCooldown)
	var away := (global_position - from_pos).normalized()
	if away == Vector2.ZERO:
		away = Vector2.UP
	velocity = away * 240.0


func _on_health_component_die_animation() -> void:
	isDead = true
	Juice.play_enemy_death(self)
