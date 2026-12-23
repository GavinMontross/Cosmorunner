extends CharacterBody2D
## Armored Golem AI: paces when idle, advances steadily when aggroed, clean attack/move states.

@export var pathfinding_component: PathfindingComponent

const ACCEL := 800.0
const DECEL := 1600.0

var gravity: float = 980.0
@export var maxSpeed: float = 78.0
var isAttacking: bool = false
var isDead: bool = false
var runIntoDamage: float = 2.0

var _patrol_dir: float = 1.0
var _patrol_timer: float = 2.4
var _state_machine: AnimationNodeStateMachinePlayback
var _last_anim: String = ""
var _drop_through_timer: float = 0.0
var _stuck_timer: float = 0.0
var _stun_timer: float = 0.0
var _was_stunned: bool = false
var _base_modulate: Color = Color.WHITE
var _atk_seq: int = 0


func _ready() -> void:
	maxSpeed *= Randomizer.get_enemy_speed_mult()
	if has_node("Sprite"):
		_base_modulate = $Sprite.modulate
	$AnimationTree.active = true
	_state_machine = $AnimationTree.get("parameters/playback")
	$AnimatedSprite2D.visible = false


func _physics_process(delta: float) -> void:
	$burstWeapon.position = global_position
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
	var dir := 0.0
	if isAttacking:
		velocity.x = move_toward(velocity.x, 0.0, DECEL * delta)
	elif aggro:
		dir = float(pathfinding_component.sendMovement(self))
		velocity.x = move_toward(velocity.x, dir * maxSpeed, ACCEL * delta)
		if is_on_floor() and is_on_wall():
			velocity.y = -330.0
		if is_on_floor() and absf(dir) > 0.1 and absf(velocity.x) < 12.0:
			_stuck_timer += delta
			if _stuck_timer >= 0.28:
				_stuck_timer = 0.0
				velocity.y = -330.0
		else:
			_stuck_timer = 0.0
		_try_drop_through_platform()
	else:
		_patrol_timer -= delta
		if _patrol_timer <= 0.0 or is_on_wall():
			_patrol_dir = -_patrol_dir
			_patrol_timer = randf_range(2.0, 3.2)
		dir = _patrol_dir
		velocity.x = move_toward(velocity.x, dir * (maxSpeed * 0.5), ACCEL * delta)

	move_and_slide()
	_update_anim(dir)


func _update_anim(dir: float) -> void:
	if dir > 0.0:
		$Sprite.flip_h = false
	elif dir < 0.0:
		$Sprite.flip_h = true

	var next_anim := "idle"
	if isAttacking:
		next_anim = "attack"
	elif absf(velocity.x) > 8.0:
		next_anim = "move"

	if _state_machine and next_anim != _last_anim:
		_last_anim = next_anim
		_state_machine.travel(next_anim)


func _try_drop_through_platform() -> void:
	if _drop_through_timer > 0.0 or not is_on_floor():
		return
	var player := pathfinding_component.get_player() if pathfinding_component else null
	if not player or player.global_position.y - global_position.y <= 28.0:
		return
	var space := get_world_2d().direct_space_state
	if not space:
		return
	var q_solid := PhysicsRayQueryParameters2D.create(global_position, global_position + Vector2(0, 26), 4)
	q_solid.collide_with_areas = false
	if not space.intersect_ray(q_solid).is_empty():
		return
	var q_plat := PhysicsRayQueryParameters2D.create(global_position, global_position + Vector2(0, 26), 8)
	q_plat.collide_with_areas = false
	if not space.intersect_ray(q_plat).is_empty():
		_drop_through_timer = 0.22
		set_collision_mask_value(4, false)
		position.y += 2.0
		velocity.y = maxf(velocity.y, 65.0)


func _on_burst_weapon_weapon_shot() -> void:
	if isDead:
		return
	AudioManager.play_sfx("golem_attack")
	_atk_seq += 1
	var seq := _atk_seq
	isAttacking = true
	await get_tree().create_timer(0.55).timeout
	if not is_inside_tree() or seq != _atk_seq:
		return
	isAttacking = false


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
	_atk_seq += 1
	isAttacking = false
	var away := signf(global_position.x - from_pos.x)
	if away == 0.0:
		away = 1.0
	velocity = Vector2(away * 190.0, -120.0)


func _on_health_component_die_animation() -> void:
	isDead = true
	Juice.play_enemy_death(self)
