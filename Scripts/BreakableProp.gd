extends Node2D

@export var min_drops: int = 2
@export var max_drops: int = 3
@export_enum("crate", "barrel", "urn", "canister") var prop_type: String = "crate"

const TEX_BOX := preload("res://Assets/NewCaveAssets/DeepCave/DeepCave-CubeAssets/SingleTile/Box-Base.png")
const TEX_BOX_BREAK := preload("res://Assets/NewCaveAssets/DeepCave/DeepCave-CubeAssets/SingleTile/Box-Destroy.png")
const SCN_MINERAL := preload("res://Scenes/Mineral.tscn")

var _broken: bool = false
var _custom_root: Node2D


func _ready() -> void:
	add_to_group("breakable")
	var spr := get_node_or_null("Sprite2D") as Sprite2D
	var glow := get_node_or_null("Glow") as Sprite2D
	if glow:
		glow.visible = false

	if prop_type == "crate":
		if spr and TEX_BOX:
			spr.visible = true
			spr.texture = TEX_BOX
			spr.scale = Vector2(0.55, 0.55)
			spr.offset = Vector2(0.0, -12.0)
	else:
		if spr:
			spr.visible = false
		_build_custom_prop_visual()

	_deferred_snap()


func _add_poly(pts: PackedVector2Array, col: Color, z: int = 0) -> void:
	var p := Polygon2D.new()
	p.polygon = pts
	p.color = col
	p.z_index = z
	_custom_root.add_child(p)


func _build_custom_prop_visual() -> void:
	if is_instance_valid(_custom_root):
		_custom_root.queue_free()
	_custom_root = Node2D.new()
	add_child(_custom_root)

	match prop_type:
		"barrel":
			# Gunmetal industrial barrel with hazard stripe (bottom flush at y=0)
			_add_poly(PackedVector2Array([Vector2(-6, 0), Vector2(6, 0), Vector2(6.5, -14), Vector2(-6.5, -14)]), Color(0.24, 0.28, 0.34), 0)
			_add_poly(PackedVector2Array([Vector2(-6.5, -5), Vector2(6.5, -5), Vector2(6.5, -9), Vector2(-6.5, -9)]), Color(0.92, 0.44, 0.18), 1)
			_add_poly(PackedVector2Array([Vector2(-7, -14), Vector2(7, -14), Vector2(7, -12.5), Vector2(-7, -12.5)]), Color(0.45, 0.50, 0.58), 2)
			_add_poly(PackedVector2Array([Vector2(-7, 0), Vector2(7, 0), Vector2(7, -1.5), Vector2(-7, -1.5)]), Color(0.16, 0.18, 0.24), 2)
		"urn":
			# Ancient terracotta / mossy cavern urn
			_add_poly(PackedVector2Array([Vector2(-4, 0), Vector2(4, 0), Vector2(6, -6), Vector2(5, -11), Vector2(3, -13), Vector2(-3, -13), Vector2(-5, -11), Vector2(-6, -6)]), Color(0.62, 0.36, 0.24), 0)
			_add_poly(PackedVector2Array([Vector2(-4.5, -13), Vector2(4.5, -13), Vector2(4.5, -15), Vector2(-4.5, -15)]), Color(0.76, 0.48, 0.32), 1)
			_add_poly(PackedVector2Array([Vector2(-5.5, -7), Vector2(5.5, -7), Vector2(5.2, -9), Vector2(-5.2, -9)]), Color(0.32, 0.58, 0.42), 1)
		"canister":
			# Sci-fi glowing cryo/supply canister
			_add_poly(PackedVector2Array([Vector2(-5, 0), Vector2(5, 0), Vector2(5.5, -15), Vector2(-5.5, -15)]), Color(0.18, 0.24, 0.34), 0)
			_add_poly(PackedVector2Array([Vector2(-3.5, -3), Vector2(3.5, -3), Vector2(3.5, -12), Vector2(-3.5, -12)]), Color(0.28, 0.88, 1.0, 0.9), 1)
			_add_poly(PackedVector2Array([Vector2(-6, -15), Vector2(6, -15), Vector2(5, -16.5), Vector2(-5, -16.5)]), Color(0.42, 0.52, 0.64), 2)
			_add_poly(PackedVector2Array([Vector2(-6, 0), Vector2(6, 0), Vector2(6, -2), Vector2(-6, -2)]), Color(0.32, 0.38, 0.48), 2)


func _deferred_snap() -> void:
	if not is_inside_tree():
		return
	await get_tree().physics_frame
	if not is_inside_tree():
		return
	await get_tree().physics_frame
	if not is_instance_valid(self) or not is_inside_tree() or _broken:
		return
	var w2d := get_world_2d()
	if not w2d:
		return
	var space := w2d.direct_space_state
	if not space:
		return
	var q := PhysicsRayQueryParameters2D.create(global_position + Vector2(0, -6), global_position + Vector2(0, 64), 12)
	q.collide_with_areas = false
	var hit := space.intersect_ray(q)
	if not hit.is_empty():
		global_position = Vector2(hit["position"])


func _on_health_component_die_animation() -> void:
	if _broken:
		return
	_broken = true
	AudioManager.play_sfx("crate_break", 0.10)

	var hb_col := get_node_or_null("HitboxComponent/CollisionShape2D") as CollisionShape2D
	if hb_col:
		hb_col.set_deferred("disabled", true)

	if prop_type == "crate":
		var spr := get_node_or_null("Sprite2D") as Sprite2D
		if spr:
			spr.texture = TEX_BOX_BREAK
			var tw := spr.create_tween()
			tw.tween_property(spr, "modulate:a", 0.0, 0.32)
	elif is_instance_valid(_custom_root):
		var ctw := _custom_root.create_tween()
		ctw.tween_property(_custom_root, "scale", Vector2(1.25, 0.45), 0.14)
		ctw.parallel().tween_property(_custom_root, "modulate:a", 0.0, 0.18)

	var world := get_tree().current_scene
	var burst_col := Color(0.76, 0.54, 0.32)
	if prop_type == "barrel":
		burst_col = Color(0.86, 0.44, 0.24)
	elif prop_type == "urn":
		burst_col = Color(0.72, 0.44, 0.30)
	elif prop_type == "canister":
		burst_col = Color(0.32, 0.92, 1.0)

	if world:
		Juice.shake(0.06)
		Juice.ring(world, global_position + Vector2(0, -8), Color(burst_col.r, burst_col.g, burst_col.b, 0.85), 14.0, 0.2, 1.3)
		Juice.dust_puff(world, global_position + Vector2(0, -6), Color(burst_col.r, burst_col.g, burst_col.b, 0.75), Vector2.UP, 6)
		Juice.splatter_burst(world, global_position + Vector2(0, -8), burst_col, Vector2.UP, 6)

		var count := randi_range(min_drops, max_drops)
		for i in count:
			var m := SCN_MINERAL.instantiate()
			m.global_position = global_position + Vector2(randf_range(-4, 4), -8)
			m.value = 3 if (i == 0 and randf() < 0.15) else 1
			m.pop_velocity = Vector2(randf_range(-65.0, 65.0), randf_range(-140.0, -80.0))
			world.call_deferred("add_child", m)
