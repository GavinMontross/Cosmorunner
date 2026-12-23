extends Node2D
## Breakable ceiling stalactite:
## Shoot or AoE-blast it to detach; it falls with gravity, dealing 5 rock-crush damage
## to any enemy or player below, then shatters into tumbling physics rock shards.

const CRUSH_DAMAGE := 5.0
const GRAVITY := 980.0

var _falling: bool = false
var _vy: float = 0.0
var _shattered: bool = false
var _hit_ids: Dictionary = {}

@onready var _poly: Polygon2D = $RockPoly
@onready var _edge: Polygon2D = $RockHighlight


func _ready() -> void:
	if not is_in_group("breakable"):
		add_to_group("breakable")
	# Subtle size/shape variation
	var s := randf_range(0.9, 1.15)
	scale = Vector2(s, s)


func trigger_fall() -> void:
	if _falling or _shattered:
		return
	_falling = true
	AudioManager.play_sfx("crate_break", 0.12)
	var hb_col := get_node_or_null("HitboxComponent/CollisionShape2D") as CollisionShape2D
	if hb_col:
		hb_col.set_deferred("disabled", true)
	var world := get_tree().current_scene
	if world:
		Juice.dust_puff(world, global_position + Vector2(0, 4), Color(0.55, 0.56, 0.62, 0.8), Vector2.DOWN, 5)


func _on_health_component_die_animation() -> void:
	trigger_fall()


func _physics_process(delta: float) -> void:
	if not _falling or _shattered:
		return
	_vy = minf(540.0, _vy + GRAVITY * delta)
	var next_y := global_position.y + _vy * delta
	var w2d := get_world_2d()
	var space := w2d.direct_space_state if w2d else null
	if space:
		var tip_off_y := 20.0 * scale.y
		# Check for Player or Enemy HitboxComponents directly below (3 rays past non-hitbox areas)
		for x_off in [-4.0 * scale.x, 0.0, 4.0 * scale.x]:
			var r_from := global_position + Vector2(x_off, tip_off_y)
			var r_to := Vector2(global_position.x + x_off, next_y + tip_off_y)
			var excludes: Array[RID] = []
			for _iter in range(6):
				var aq := PhysicsRayQueryParameters2D.create(r_from, r_to, 3)
				aq.collide_with_areas = true
				aq.collide_with_bodies = false
				aq.hit_from_inside = true
				aq.exclude = excludes
				var ahit := space.intersect_ray(aq)
				if ahit.is_empty():
					break
				var collider: Object = ahit["collider"]
				if collider is HitboxComponent:
					var hb := collider as HitboxComponent
					var oid := hb.get_instance_id()
					if not _hit_ids.has(oid) and hb.get_parent() != self:
						_hit_ids[oid] = true
						var atk := Attack.new()
						atk.attack_damage = CRUSH_DAMAGE
						atk.is_aoe = true
						atk.attack_position = global_position
						hb.damage(atk)
						global_position.y = next_y
						_shatter()
						return
				excludes.append(ahit["rid"])

		# Check for solid floor / platform impact
		var tip := global_position + Vector2(0, tip_off_y)
		var next_tip := Vector2(global_position.x, next_y + tip_off_y)
		var wq := PhysicsRayQueryParameters2D.create(tip, next_tip, 12)
		wq.collide_with_areas = false
		wq.collide_with_bodies = true
		var whit := space.intersect_ray(wq)
		if not whit.is_empty():
			global_position.y = (whit["position"] as Vector2).y - 16.0 * scale.y
			_shatter()
			return

	global_position.y = next_y
	if global_position.y > 1200.0:
		queue_free()


func _shatter() -> void:
	if _shattered:
		return
	_shattered = true
	_falling = false
	AudioManager.play_sfx("golem_attack", 0.12)
	var world := get_tree().current_scene
	if world:
		Juice.shake(0.14)
		Juice.dust_puff(world, global_position + Vector2(0, 14), Color(0.55, 0.56, 0.62, 0.85), Vector2.UP, 8)
		_spawn_rock_shards(world, global_position + Vector2(0, 12))
	queue_free()


func _add_child_if_valid(world: Variant, child: Node) -> void:
	if is_instance_valid(world) and world is Node and (world as Node).is_inside_tree():
		(world as Node).add_child(child)
	elif is_instance_valid(child):
		child.free()


func _spawn_rock_shards(world: Node, origin: Vector2) -> void:
	for i in range(6):
		var rb := RigidBody2D.new()
		rb.top_level = true
		rb.collision_layer = 0
		rb.collision_mask = 12
		rb.global_position = origin + Vector2(randf_range(-5.0, 5.0), randf_range(-6.0, 2.0))
		rb.linear_velocity = Vector2(randf_range(-110.0, 110.0), randf_range(-140.0, -45.0))
		rb.angular_velocity = randf_range(-10.0, 10.0)
		var poly := Polygon2D.new()
		var sz := randf_range(2.5, 4.5)
		poly.polygon = PackedVector2Array([
			Vector2(-sz, -sz * 0.7),
			Vector2(sz * 0.8, -sz),
			Vector2(sz, sz * 0.6),
			Vector2(-sz * 0.6, sz),
		])
		poly.color = Color(0.42, 0.44, 0.50) if i % 2 == 0 else Color(0.30, 0.32, 0.38)
		rb.add_child(poly)
		var col := CollisionShape2D.new()
		var shp := CircleShape2D.new()
		shp.radius = 2.5
		col.shape = shp
		rb.add_child(col)
		rb.ready.connect(func() -> void:
			var tw := rb.create_tween()
			tw.tween_interval(0.55)
			tw.tween_property(rb, "modulate:a", 0.0, 0.3)
			tw.tween_callback(rb.queue_free)
		)
		call_deferred("_add_child_if_valid", world, rb)
