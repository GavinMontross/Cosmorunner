extends CharacterBody2D
## Aegis Guard: armored frontline sentinel with a directional cyan energy shield.
## Front hits deal 75% reduced damage; flank, jump over, or use AoE/ricochet to break through.

@export var pathfinding_component: PathfindingComponent

const ACCEL: float = 700.0
const GRAVITY: float = 980.0
var maxSpeed: float = 86.0

@export var turn_delay: float = 0.45

var isDead: bool = false
var runIntoDamage: float = 3.0
var facing_dir: float = 1.0

var _anim_t: float = 0.0
var _drop_through_timer: float = 0.0
var _stuck_timer: float = 0.0
var _stun_timer: float = 0.0
var _was_stunned: bool = false
var _base_modulate: Color = Color.WHITE
var _turn_timer: float = 0.0
var _pending_dir: float = 0.0
var _shield_root: Node2D

@onready var _sprite: Sprite2D = $Sprite2D


func _ready() -> void:
	maxSpeed *= Randomizer.get_enemy_speed_mult()
	turn_delay = maxf(0.22, turn_delay * Randomizer.get_enemy_cooldown_mult())
	if not is_in_group("Enemies"):
		add_to_group("Enemies")
	if _sprite:
		_base_modulate = _sprite.modulate
	_build_shield_visual()


func _build_shield_visual() -> void:
	_shield_root = Node2D.new()
	_shield_root.name = "AegisShield"
	add_child(_shield_root)

	var poly := Polygon2D.new()
	poly.color = Color(0.25, 0.92, 1.0, 0.38)
	poly.polygon = PackedVector2Array([
		Vector2(10, -14),
		Vector2(16, -8),
		Vector2(17, 0),
		Vector2(16, 8),
		Vector2(10, 14),
		Vector2(12, 0),
	])
	_shield_root.add_child(poly)

	var rim := Line2D.new()
	rim.width = 2.0
	rim.default_color = Color(0.55, 0.98, 1.0, 0.95)
	rim.points = PackedVector2Array([
		Vector2(10, -14),
		Vector2(16, -8),
		Vector2(17, 0),
		Vector2(16, 8),
		Vector2(10, 14),
	])
	_shield_root.add_child(rim)


func _physics_process(delta: float) -> void:
	if isDead:
		velocity = Vector2.ZERO
		$HitboxComponent.monitorable = false
		$HitboxComponent.monitoring = false
		if _shield_root:
			_shield_root.visible = false
		return

	if _drop_through_timer > 0.0:
		_drop_through_timer -= delta
		if _drop_through_timer <= 0.0:
			set_collision_mask_value(4, true)

	if not is_on_floor():
		velocity.y += GRAVITY * delta

	if _stun_timer > 0.0:
		_stun_timer = maxf(0.0, _stun_timer - delta)
		velocity.x = move_toward(velocity.x, 0.0, ACCEL * delta)
		if _sprite:
			_sprite.modulate = _base_modulate if _stun_timer <= 0.0 else (Color(1.4, 1.35, 0.85) if int(_stun_timer * 14.0) % 2 == 0 else _base_modulate)
		move_and_slide()
		_was_stunned = _stun_timer > 0.0
		return
	elif _was_stunned:
		_was_stunned = false
		if _sprite:
			_sprite.modulate = _base_modulate

	var aggro := pathfinding_component != null and pathfinding_component.isInVision()
	if aggro:
		var dir := float(pathfinding_component.sendMovement(self))
		var desired_dir := signf(dir)
		if desired_dir != 0.0 and desired_dir != facing_dir:
			if _turn_timer <= 0.0 or _pending_dir != desired_dir:
				_pending_dir = desired_dir
				_turn_timer = turn_delay
		elif desired_dir == facing_dir:
			_turn_timer = 0.0
			_pending_dir = facing_dir
		if _turn_timer > 0.0:
			_turn_timer -= delta
			velocity.x = move_toward(velocity.x, 0.0, ACCEL * delta)
			if _turn_timer <= 0.0:
				facing_dir = _pending_dir
		else:
			velocity.x = move_toward(velocity.x, dir * maxSpeed, ACCEL * delta)
		if is_on_floor() and is_on_wall():
			velocity.y = -330.0
		if is_on_floor() and absf(dir) > 0.1 and absf(velocity.x) < 12.0 and _turn_timer <= 0.0:
			_stuck_timer += delta
			if _stuck_timer >= 0.28:
				_stuck_timer = 0.0
				velocity.y = -330.0
		else:
			_stuck_timer = 0.0
		_try_drop_through_platform()
	else:
		velocity.x = move_toward(velocity.x, 0.0, 900.0 * delta)

	move_and_slide()

	if _sprite:
		_sprite.flip_h = facing_dir < 0.0
		var moving := absf(velocity.x) > 8.0
		_anim_t += delta * (8.0 if moving else 4.0)
		_sprite.frame = (4 if moving else 0) + (int(_anim_t) % 4)
	if _shield_root:
		_shield_root.scale.x = facing_dir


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


func filter_incoming_attack(attack: Attack) -> Attack:
	if _stun_timer > 0.0 or attack.is_aoe or attack.attack_position == Vector2.ZERO:
		return attack
	var to_hit := (attack.attack_position - global_position).normalized()
	var cos_ang := to_hit.dot(Vector2(facing_dir, 0.0))
	if cos_ang > 0.25:
		var reduced := Attack.new()
		reduced.attack_damage = maxf(1.0, roundf(attack.attack_damage * 0.25))
		reduced.knockback_force = attack.knockback_force
		reduced.attack_position = attack.attack_position
		reduced.is_crit = attack.is_crit
		velocity.x -= facing_dir * 65.0
		var world := get_tree().current_scene
		if world:
			var shield_pos := global_position + Vector2(facing_dir * 14.0, 0.0)
			Juice.impact_spark(world, shield_pos, Color(0.35, 0.95, 1.0, 0.95))
			Juice.ring(world, shield_pos, Color(0.35, 0.95, 1.0, 0.75), 14.0, 0.18, 1.2)
		AudioManager.play_sfx("shield_deflect", 0.06)
		return reduced
	return attack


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
	var away := signf(global_position.x - from_pos.x)
	if away == 0.0:
		away = 1.0
	velocity = Vector2(away * 195.0, -120.0)


func _on_health_component_die_animation() -> void:
	isDead = true
	Juice.play_enemy_death(self)
