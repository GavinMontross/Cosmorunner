extends Area2D

@export_enum("extract", "continue") var portal_mode: String = "extract"

var _in_range: bool = false
var _used: bool = false
var _beacon_t: float = 0.0
var _primary_col: Color = Color(1.0, 0.84, 0.22)
var _core_col: Color = Color(1.0, 0.98, 0.78)
var _frame_col: Color = Color(0.26, 0.24, 0.18)

var _monument: Node2D
var _beam_outer: Polygon2D
var _beam_inner: Polygon2D
var _vortex_ring: Line2D
var _vortex_star: Polygon2D
var _vortex_core: Polygon2D
var _portal_light: PointLight2D
var _portal_particles: CPUParticles2D
var _title_label: Label

@onready var _label: Label = $Label
@onready var _glow: Sprite2D = $Glow


func _ready() -> void:
	add_to_group("ExtractionPortals")
	if portal_mode == "extract":
		_primary_col = Color(1.0, 0.84, 0.22)
		_core_col = Color(1.0, 0.98, 0.78)
		_frame_col = Color(0.26, 0.24, 0.18)
	else:
		_primary_col = Color(0.80, 0.36, 1.0)
		_core_col = Color(0.95, 0.82, 1.0)
		_frame_col = Color(0.20, 0.16, 0.30)

	if _glow:
		_glow.texture = Juice.get_glow_tex()
		_glow.material = Juice.get_add_mat()
		_glow.position = Vector2(0, -28)
		_glow.scale = Vector2(1.15, 1.35)
		_glow.modulate = Color(_primary_col.r, _primary_col.g, _primary_col.b, 0.42)

	_build_portal_monument()

	if _label:
		_label.visible = false
		_refresh_label()

	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	call_deferred("_deferred_snap")

	# Spawn-in pop + ring burst
	if _monument:
		_monument.scale = Vector2(0.15, 0.15)
		var tw := create_tween()
		tw.tween_property(_monument, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var world := get_tree().current_scene
	if world:
		Juice.ring(world, global_position + Vector2(0, -28), Color(_primary_col.r, _primary_col.g, _primary_col.b, 0.85), 42.0, 0.42, 2.2)


func _build_portal_monument() -> void:
	_monument = Node2D.new()
	_monument.name = "PortalMonument"
	add_child(_monument)

	# 1. Tall vertical sky-beam for instant room-wide readability
	_beam_outer = Polygon2D.new()
	_beam_outer.color = Color(_primary_col.r, _primary_col.g, _primary_col.b, 0.16)
	_beam_outer.material = Juice.get_add_mat()
	_beam_outer.z_index = -2
	_beam_outer.polygon = PackedVector2Array([
		Vector2(-14, -6), Vector2(14, -6),
		Vector2(22, -125), Vector2(-22, -125),
	])
	_monument.add_child(_beam_outer)

	_beam_inner = Polygon2D.new()
	_beam_inner.color = Color(_core_col.r, _core_col.g, _core_col.b, 0.24)
	_beam_inner.material = Juice.get_add_mat()
	_beam_inner.z_index = -2
	_beam_inner.polygon = PackedVector2Array([
		Vector2(-5, -6), Vector2(5, -6),
		Vector2(9, -115), Vector2(-9, -115),
	])
	_monument.add_child(_beam_inner)

	# 2. Heavy ornate metallic archway
	var arch := Node2D.new()
	arch.name = "PortalArchway"
	arch.z_index = -1
	_monument.add_child(arch)

	var base := Polygon2D.new()
	base.color = _frame_col
	base.polygon = PackedVector2Array([Vector2(-24, 0), Vector2(24, 0), Vector2(21, -6), Vector2(-21, -6)])
	arch.add_child(base)

	var base_trim := Polygon2D.new()
	base_trim.color = Color(_primary_col.r, _primary_col.g, _primary_col.b, 0.85)
	base_trim.material = Juice.get_add_mat()
	base_trim.polygon = PackedVector2Array([Vector2(-19, -5), Vector2(19, -5), Vector2(19, -3.5), Vector2(-19, -3.5)])
	arch.add_child(base_trim)

	for sx in [-1.0, 1.0]:
		var pillar := Polygon2D.new()
		pillar.color = _frame_col.lightened(0.08)
		pillar.polygon = PackedVector2Array([
			Vector2(sx * 17.0, -6.0), Vector2(sx * 22.0, -6.0),
			Vector2(sx * 21.0, -54.0), Vector2(sx * 16.0, -54.0),
		])
		arch.add_child(pillar)

		var conduit := Polygon2D.new()
		conduit.color = Color(_primary_col.r, _primary_col.g, _primary_col.b, 0.92)
		conduit.material = Juice.get_add_mat()
		conduit.polygon = PackedVector2Array([
			Vector2(sx * 18.5, -8.0), Vector2(sx * 20.5, -8.0),
			Vector2(sx * 19.8, -51.0), Vector2(sx * 17.8, -51.0),
		])
		arch.add_child(conduit)

	var lintel := Polygon2D.new()
	lintel.color = _frame_col.lightened(0.14)
	lintel.polygon = PackedVector2Array([
		Vector2(-23, -54), Vector2(23, -54),
		Vector2(17, -61), Vector2(-17, -61),
	])
	arch.add_child(lintel)

	var crest := Polygon2D.new()
	crest.color = _core_col
	crest.material = Juice.get_add_mat()
	crest.polygon = PackedVector2Array([
		Vector2(0, -63), Vector2(5, -57.5), Vector2(0, -52), Vector2(-5, -57.5),
	])
	arch.add_child(crest)

	# 3. High-contrast dark interior portal oval
	var center := Vector2(0, -28)
	var oval := Polygon2D.new()
	oval.name = "PortalVoid"
	oval.color = Color(0.03, 0.02, 0.07, 0.90)
	oval.z_index = 0
	var oval_pts := PackedVector2Array()
	for i in range(16):
		var a := float(i) * (TAU / 16.0)
		oval_pts.append(center + Vector2(cos(a) * 14.0, sin(a) * 22.0))
	oval.polygon = oval_pts
	_monument.add_child(oval)

	# 4. Outer animated energy ring (24-seg closed antialiased)
	_vortex_ring = Line2D.new()
	_vortex_ring.name = "PortalRing"
	_vortex_ring.position = center
	_vortex_ring.width = 2.4
	_vortex_ring.closed = true
	_vortex_ring.antialiased = true
	_vortex_ring.default_color = _primary_col
	_vortex_ring.material = Juice.get_add_mat()
	_vortex_ring.z_index = 2
	var r_pts := PackedVector2Array()
	for i in range(24):
		var a := float(i) * (TAU / 24.0)
		r_pts.append(Vector2(cos(a) * 14.5, sin(a) * 22.5))
	_vortex_ring.points = r_pts
	_monument.add_child(_vortex_ring)

	# 5. Counter-rotating inner vortex star & pulsing bright core diamond
	_vortex_star = Polygon2D.new()
	_vortex_star.name = "VortexStar"
	_vortex_star.position = center
	_vortex_star.color = Color(_primary_col.r, _primary_col.g, _primary_col.b, 0.88)
	_vortex_star.material = Juice.get_add_mat()
	_vortex_star.z_index = 2
	var s_pts := PackedVector2Array()
	for i in range(8):
		var a := float(i) * (TAU / 8.0)
		var rad: float = 11.5 if (i % 2 == 0) else 5.2
		s_pts.append(Vector2(cos(a) * rad, sin(a) * rad))
	_vortex_star.polygon = s_pts
	_monument.add_child(_vortex_star)

	_vortex_core = Polygon2D.new()
	_vortex_core.name = "VortexCore"
	_vortex_core.position = center
	_vortex_core.color = _core_col
	_vortex_core.material = Juice.get_add_mat()
	_vortex_core.z_index = 3
	_vortex_core.polygon = PackedVector2Array([
		Vector2(0, -8.5), Vector2(5.5, 0), Vector2(0, 8.5), Vector2(-5.5, 0),
	])
	_monument.add_child(_vortex_core)

	# 6. Rising additive particles
	_portal_particles = CPUParticles2D.new()
	_portal_particles.position = Vector2(0, -4)
	_portal_particles.texture = Juice.get_orb_tex()
	_portal_particles.material = Juice.get_add_mat()
	_portal_particles.amount = 16
	_portal_particles.lifetime = 1.25
	_portal_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_portal_particles.emission_rect_extents = Vector2(13, 4)
	_portal_particles.direction = Vector2(0, -1)
	_portal_particles.spread = 10.0
	_portal_particles.initial_velocity_min = 24.0
	_portal_particles.initial_velocity_max = 48.0
	_portal_particles.gravity = Vector2.ZERO
	_portal_particles.scale_amount_curve = Juice.get_shrink_curve()
	_portal_particles.color_ramp = _make_ramp(_primary_col)
	_portal_particles.z_index = 4
	_monument.add_child(_portal_particles)

	# 7. Strong PointLight2D illuminating nearby terrain
	_portal_light = PointLight2D.new()
	_portal_light.position = center
	_portal_light.color = _primary_col
	_portal_light.energy = 0.95
	_portal_light.texture_scale = 1.25
	_portal_light.range_layer_min = 0
	_portal_light.blend_mode = Light2D.BLEND_MODE_ADD
	_portal_light.texture = Juice.get_glow_tex()
	_monument.add_child(_portal_light)

	# 8. Always-visible overhead header so players see which gate is which across the arena
	_title_label = Label.new()
	_title_label.name = "OverheadTitle"
	_title_label.z_index = 14
	_title_label.position = Vector2(-64, -76)
	_title_label.size = Vector2(128, 16)
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.add_theme_font_size_override("font_size", 7)
	_title_label.add_theme_constant_override("outline_size", 3)
	_title_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
	if portal_mode == "extract":
		_title_label.text = "EXTRACT"
		_title_label.add_theme_color_override("font_color", Color(1.0, 0.90, 0.30))
	else:
		_title_label.text = "DIFFICULTY %d" % (Randomizer.get_loop() + 2)
		_title_label.add_theme_color_override("font_color", Color(0.86, 0.50, 1.0))
	add_child(_title_label)


func _make_ramp(col: Color) -> Gradient:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
	var bright := col.lerp(Color.WHITE, 0.35)
	bright.a = 0.85
	g.colors = PackedColorArray([bright, Color(col.r, col.g, col.b, 0.65), Color(col.r, col.g, col.b, 0.0)])
	return g


func _deferred_snap() -> void:
	for _i in range(2):
		if not is_inside_tree():
			return
		await get_tree().physics_frame
	if not is_inside_tree():
		return
	var space := get_world_2d().direct_space_state
	if not space:
		return
	var q := PhysicsRayQueryParameters2D.create(global_position + Vector2(0, -40), global_position + Vector2(0, 180), 12)
	q.collide_with_areas = false
	q.collide_with_bodies = true
	var hit := space.intersect_ray(q)
	if not hit.is_empty():
		global_position.y = (hit["position"] as Vector2).y


func _refresh_label() -> void:
	if not _label:
		return
	if portal_mode == "extract":
		_label.text = "[E] EXTRACT TO SHIP\nBank %d GOLD safely" % GlobalScript.minerals
		_label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.32))
	else:
		var next_diff := Randomizer.get_loop() + 2
		var next_mult := 1.0 + 0.50 * float(Randomizer.get_loop() + 1)
		_label.text = "[E] DIFFICULTY %d\nHigher Threat · x%.1f GOLD" % [next_diff, next_mult]
		_label.add_theme_color_override("font_color", Color(0.86, 0.50, 1.0))


func _process(delta: float) -> void:
	if _used:
		return
	_beacon_t += delta
	if _glow:
		_glow.modulate.a = 0.38 + sin(_beacon_t * 2.6) * 0.10
	if _vortex_star:
		_vortex_star.rotation += delta * 2.6
		var star_sc := 0.92 + sin(_beacon_t * 4.2) * 0.10
		_vortex_star.scale = Vector2(star_sc, star_sc)
	if _vortex_core:
		_vortex_core.rotation -= delta * 3.4
		var core_sc := 0.88 + sin(_beacon_t * 5.6) * 0.16
		_vortex_core.scale = Vector2(core_sc, core_sc)
	if _vortex_ring:
		var ring_sc := 0.97 + sin(_beacon_t * 3.2) * 0.04
		_vortex_ring.scale = Vector2(ring_sc, ring_sc)
	if _beam_outer:
		_beam_outer.color.a = 0.13 + sin(_beacon_t * 2.1) * 0.04
	if _beam_inner:
		_beam_inner.color.a = 0.21 + sin(_beacon_t * 3.4) * 0.05
	if _portal_light:
		_portal_light.energy = 0.95 + sin(_beacon_t * 2.8) * 0.14
	if _title_label:
		_title_label.visible = not _in_range
		_title_label.position.y = -76.0 + sin(_beacon_t * 2.8) * 2.0
	if _in_range:
		_refresh_label()


func _on_body_entered(body: Node) -> void:
	if _used:
		return
	if body.is_in_group("player"):
		_in_range = true
		_refresh_label()
		if _label:
			_label.visible = true
		if _title_label:
			_title_label.visible = false


func _on_body_exited(body: Node) -> void:
	if body.is_in_group("player"):
		_in_range = false
		if _label:
			_label.visible = false
		if _title_label:
			_title_label.visible = true


func _input(event: InputEvent) -> void:
	if _used or not _in_range or GlobalScript.modal_ui_open or get_tree().paused or SceneTransition.is_transitioning:
		return
	var p := get_tree().get_first_node_in_group("player")
	if p and "_is_dead" in p and p._is_dead:
		return
	if event.is_action_pressed("interact") and not event.is_echo():
		get_viewport().set_input_as_handled()
		_activate()


func _activate() -> void:
	for portal in get_tree().get_nodes_in_group("ExtractionPortals"):
		if is_instance_valid(portal) and "_used" in portal:
			portal._used = true
	_used = true
	if _label:
		_label.visible = false
	if _title_label:
		_title_label.visible = false
	SceneTransition.switch()
	await get_tree().create_timer(0.55).timeout
	if not is_inside_tree():
		return
	if portal_mode == "extract":
		Randomizer.extract_to_hub()
	else:
		Randomizer.generate()
	SceneTransition.end()
