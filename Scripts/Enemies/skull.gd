extends CharacterBody2D
## Floating Skull Shooter AI: keeps optimal mid-range distance with smooth bobbing and aimed shots.

@export var pathfinding_component: PathfindingComponent

@export var maxSpeed: float = 92.0
var runIntoDamage: float = 2.0
var isDead: bool = false

var _hover_t: float = 0.0
var _state_machine: AnimationNodeStateMachinePlayback
var _last_anim: String = ""
var _los_reposition_timer: float = 0.0
var _stun_timer: float = 0.0
var _was_stunned: bool = false
var _base_modulate: Color = Color.WHITE


func _ready() -> void:
	maxSpeed *= Randomizer.get_enemy_speed_mult()
	if has_node("Sprite2D"):
		_base_modulate = $Sprite2D.modulate
	# Drive AnimationPlayer directly so the skull's built-in purple flame frames always animate smoothly
	if has_node("AnimationTree"):
		$AnimationTree.active = false
	if has_node("AnimationPlayer"):
		$AnimationPlayer.play("idle")
	$AnimatedSprite2D.visible = false
	_hover_t = randf() * TAU
	if has_node("enemyWeapon") and $enemyWeapon.has_signal("line_of_sight_blocked"):
		$enemyWeapon.line_of_sight_blocked.connect(_on_los_blocked)


func _on_los_blocked() -> void:
	_los_reposition_timer = 0.65


func _physics_process(delta: float) -> void:
	$enemyWeapon.position = global_position
	if isDead:
		velocity = Vector2.ZERO
		$HitboxComponent.monitorable = false
		$HitboxComponent.monitoring = false
		return

	if _stun_timer > 0.0:
		_stun_timer = maxf(0.0, _stun_timer - delta)
		_was_stunned = true
		velocity = velocity.move_toward(Vector2.ZERO, 360.0 * delta)
		if has_node("Sprite2D"):
			$Sprite2D.modulate = Color(1.4, 1.35, 0.85) if int(_stun_timer * 14.0) % 2 == 0 else _base_modulate
		move_and_slide()
		return
	elif _was_stunned:
		_was_stunned = false
		if has_node("Sprite2D"):
			$Sprite2D.modulate = _base_modulate

	_hover_t += delta * 2.2
	var player := pathfinding_component.get_player() if pathfinding_component else null
	var aggro := pathfinding_component != null and pathfinding_component.isInVision()

	if aggro and player:
		var to_player := player.global_position - global_position
		var dist := to_player.length()
		var dir := to_player.normalized() if dist > 1.0 else Vector2.ZERO
		# Strafe / maintain ~85px shooting range
		var speed_mult := 1.0 if dist > 95.0 else (-0.45 if dist < 60.0 else 0.15)
		var desired := dir * (maxSpeed * speed_mult) + Vector2(0.0, sin(_hover_t) * 16.0)
		if _los_reposition_timer > 0.0:
			_los_reposition_timer -= delta
			desired.y = signf(to_player.y) * maxSpeed * 1.15 if absf(to_player.y) > 8.0 else -maxSpeed * 0.9
		desired = _steer_around_walls(desired, player.global_position)
		velocity = velocity.lerp(desired, 4.5 * delta)
		$Sprite2D.flip_h = to_player.x < 0.0
	else:
		var idle_vel := Vector2(cos(_hover_t * 0.7) * 18.0, sin(_hover_t * 1.4) * 12.0)
		velocity = velocity.lerp(idle_vel, 3.5 * delta)

	move_and_slide()
	if has_node("AnimationPlayer") and not $AnimationPlayer.is_playing():
		$AnimationPlayer.play("idle")


func _steer_around_walls(desired: Vector2, target_pos: Vector2) -> Vector2:
	if desired.length_squared() < 1.0:
		return desired
	var space := get_world_2d().direct_space_state
	if not space:
		return desired
	var q := PhysicsRayQueryParameters2D.create(global_position, global_position + desired.normalized() * 26.0, 4)
	q.collide_with_areas = false
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return desired
	var n: Vector2 = hit["normal"]
	var tangent := Vector2(-n.y, n.x)
	if tangent.dot(target_pos - global_position) < 0.0:
		tangent = -tangent
	return (tangent + n * 0.35).normalized() * maxSpeed


func _on_enemy_weapon_weapon_shot() -> void:
	if isDead:
		return
	AudioManager.play_sfx("skull_attack")
	if has_node("AnimationPlayer"):
		$AnimationPlayer.play("attack")
		$AnimationPlayer.queue("idle")
	if has_node("Sprite2D"):
		Juice.pop($Sprite2D, 1.28, 0.14)
		Juice.flash($Sprite2D, Color(0.75, 0.38, 1.0, 1.0), 0.14)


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
	var away := (global_position - from_pos).normalized()
	if away == Vector2.ZERO:
		away = Vector2.UP
	velocity = away * 210.0


func _on_health_component_die_animation() -> void:
	isDead = true
	Juice.play_enemy_death(self)
