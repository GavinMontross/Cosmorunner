extends Area2D

@export var value: int = 1
@export var magnet_radius: float = 0.0

var pop_velocity: Vector2 = Vector2.ZERO
var _collected: bool = false
var _time: float = 0.0
var _base_y: float = 0.0
var _settled: bool = true
var _magnetizing: bool = false
var _player: Node2D = null
var _spin_phase: float = 0.0


func _ready() -> void:
	_base_y = position.y
	_spin_phase = randf() * 4.0
	if pop_velocity.length() > 1.0:
		_settled = false
	else:
		# Defer floor snap 2 physics frames so procedural TileMap & platform colliders exist first
		_deferred_snap()
	body_entered.connect(_on_body_entered)
	_player = get_tree().get_first_node_in_group("player") as Node2D

	var spr := get_node_or_null("Sprite2D") as Sprite2D
	var glow := get_node_or_null("Glow") as Sprite2D
	if glow:
		glow.texture = Juice.get_glow_tex()
		glow.material = Juice.get_add_mat()
	if value >= 5:
		if spr:
			spr.modulate = Color(1.08, 0.96, 0.45)
			spr.scale = Vector2(1.2, 1.2)
		if glow:
			glow.modulate = Color(1.0, 0.85, 0.22, 0.48)
			glow.scale = Vector2(0.45, 0.45)
	else:
		if spr:
			spr.modulate = Color(1.0, 0.96, 0.72)
			spr.scale = Vector2(0.92, 0.92)
		if glow:
			glow.modulate = Color(1.0, 0.88, 0.35, 0.32)
			glow.scale = Vector2(0.32, 0.32)


func _deferred_snap() -> void:
	if not is_inside_tree():
		return
	await get_tree().physics_frame
	if not is_inside_tree():
		return
	await get_tree().physics_frame
	if is_instance_valid(self) and is_inside_tree() and _settled and not _collected:
		_snap_to_floor()


func _snap_to_floor() -> void:
	if not is_inside_tree():
		return
	var w2d := get_world_2d()
	if not w2d:
		return
	var space := w2d.direct_space_state
	if not space:
		return
	var q := PhysicsRayQueryParameters2D.create(global_position + Vector2(0, -4), global_position + Vector2(0, 72), 12)
	q.collide_with_areas = false
	var hit := space.intersect_ray(q)
	if not hit.is_empty():
		global_position = Vector2(hit["position"]) + Vector2(0, -6)
		_base_y = position.y
	else:
		_settled = false


func _physics_process(delta: float) -> void:
	if _collected:
		return
	_time += delta

	var spr := get_node_or_null("Sprite2D") as Sprite2D
	if spr and spr.hframes > 1:
		spr.frame = int((_time * 7.5 + _spin_phase)) % spr.hframes

	if not _settled and global_position.y > 1600.0:
		queue_free()
		return

	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
	var effective_radius := maxf(magnet_radius, GlobalScript.get_magnet_radius())
	if _player and is_instance_valid(_player) and not ("_is_dead" in _player and _player._is_dead) and not SceneTransition.is_transitioning:
		var dist := global_position.distance_to(_player.global_position)
		if dist <= effective_radius:
			_magnetizing = true
			pop_velocity = Vector2.ZERO
			global_position = global_position.move_toward(_player.global_position, 220.0 * delta)
			_base_y = position.y
			if dist <= 12.0:
				_collect()
			return
		elif _magnetizing:
			_magnetizing = false
			_settled = false
	elif _magnetizing:
		_magnetizing = false
		_settled = false

	if not _settled:
		pop_velocity.y += 420.0 * delta
		var next_pos := global_position + pop_velocity * delta
		var space := get_world_2d().direct_space_state
		if space:
			var solid_q := PhysicsRayQueryParameters2D.create(global_position, next_pos + pop_velocity.normalized() * 4.0, 4)
			solid_q.collide_with_areas = false
			var shit := space.intersect_ray(solid_q)
			if not shit.is_empty():
				var n: Vector2 = shit["normal"]
				var hpos: Vector2 = shit["position"]
				if n.y < -0.5:
					global_position = hpos + Vector2(0, -6)
					pop_velocity = Vector2.ZERO
					_base_y = position.y
					_settled = true
					return
				elif n.y > 0.5:
					next_pos.y = hpos.y + 4.0
					pop_velocity.y = maxf(0.0, pop_velocity.y * 0.25)
				elif absf(n.x) > 0.5:
					next_pos.x = hpos.x + n.x * 4.0
					pop_velocity.x = -pop_velocity.x * 0.45
			if pop_velocity.y > 0.0:
				var plat_q := PhysicsRayQueryParameters2D.create(global_position, next_pos + Vector2(0, 6), 8)
				plat_q.collide_with_areas = false
				var phit := space.intersect_ray(plat_q)
				if not phit.is_empty():
					global_position = Vector2(phit["position"]) + Vector2(0, -6)
					pop_velocity = Vector2.ZERO
					_base_y = position.y
					_settled = true
					return
		global_position = next_pos
		_base_y = position.y
	else:
		position.y = _base_y + sin(_time * 4.2 + global_position.x * 0.1) * 1.5


func _on_body_entered(body: Node) -> void:
	if _collected or SceneTransition.is_transitioning:
		return
	if body.is_in_group("player") and not ("_is_dead" in body and body._is_dead):
		_collect()


func _collect() -> void:
	_collected = true
	AudioManager.play_coin_pickup()
	var actual_val := maxi(1, int(round(float(value) * GlobalScript.get_gold_mult())))
	GlobalScript.add_minerals(actual_val)
	GlobalScript.run_gold_looted += actual_val
	GlobalScript.report_bounty_progress("collect_gold", actual_val)
	Juice.damage_number(get_tree().current_scene, global_position + Vector2(0, -10), "+%dG" % actual_val, {"color": Color(1.0, 0.88, 0.3)})
	Juice.ring(get_tree().current_scene, global_position, Color(1.0, 0.86, 0.28, 0.8), 11.0, 0.2, 1.2)
	queue_free()
