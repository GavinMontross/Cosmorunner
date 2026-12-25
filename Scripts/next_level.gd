extends Area2D

var enemies_gone = false
var _triggered = false
var _beacon_timer: float = 0.0
var _portal_light: PointLight2D
var _portal_particles: CPUParticles2D
var _vortex: Node2D
var _vortex_core: Polygon2D
var _exit_label: Label


func _ready() -> void:
	_setup_portal_visuals()


func _setup_portal_visuals() -> void:
	var col := get_node_or_null("CollisionShape2D") as Node2D
	var center: Vector2 = col.position if col else Vector2(0, -24)

	# Sleek metallic Portal Archway flush on floor at (0, 0)
	var arch := Node2D.new()
	arch.name = "PortalArchway"
	arch.z_index = -1
	add_child(arch)

	var base := Polygon2D.new()
	base.color = Color(0.16, 0.21, 0.30, 1.0)
	base.polygon = PackedVector2Array([Vector2(-20, 0), Vector2(20, 0), Vector2(16, -4), Vector2(-16, -4)])
	arch.add_child(base)

	for sx in [-1.0, 1.0]:
		var pillar := Polygon2D.new()
		pillar.color = Color(0.20, 0.26, 0.36, 1.0)
		pillar.polygon = PackedVector2Array([
			Vector2(sx * 14, -4), Vector2(sx * 18, -4),
			Vector2(sx * 16, -44), Vector2(sx * 11, -44),
		])
		arch.add_child(pillar)

	var lintel := Polygon2D.new()
	lintel.color = Color(0.24, 0.31, 0.42, 1.0)
	lintel.polygon = PackedVector2Array([Vector2(-18, -44), Vector2(18, -44), Vector2(14, -49), Vector2(-14, -49)])
	arch.add_child(lintel)

	# Animated Portal Vortex inside the archway
	_vortex = Node2D.new()
	_vortex.position = center
	_vortex.z_index = 0
	add_child(_vortex)

	var outer := Polygon2D.new()
	outer.color = Color(1.0, 1.0, 1.0, 0.55)
	outer.polygon = PackedVector2Array([Vector2(0, -16), Vector2(10, 0), Vector2(0, 16), Vector2(-10, 0)])
	_vortex.add_child(outer)

	_vortex_core = Polygon2D.new()
	_vortex_core.color = Color(1.0, 0.28, 0.25, 0.45)
	_vortex_core.polygon = PackedVector2Array([Vector2(0, -11), Vector2(7, 0), Vector2(0, 11), Vector2(-7, 0)])
	_vortex.add_child(_vortex_core)
	_vortex.modulate = Color(1.0, 0.28, 0.25, 0.45)

	_exit_label = Label.new()
	_exit_label.text = "EXIT ->"
	_exit_label.position = Vector2(-28, -62)
	_exit_label.size = Vector2(56, 14)
	_exit_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_exit_label.add_theme_font_size_override("font_size", 7)
	_exit_label.add_theme_color_override("font_color", Color(0.25, 1.0, 0.72))
	_exit_label.visible = false
	add_child(_exit_label)

	_portal_light = PointLight2D.new()
	_portal_light.position = center
	_portal_light.color = Color(0.95, 0.32, 0.28, 1.0)
	_portal_light.energy = 0.28
	_portal_light.texture_scale = 0.5
	_portal_light.blend_mode = Light2D.BLEND_MODE_ADD
	_portal_light.texture = Juice.get_glow_tex()
	add_child(_portal_light)

	_portal_particles = CPUParticles2D.new()
	_portal_particles.position = center + Vector2(0, 14)
	_portal_particles.texture = Juice.get_orb_tex()
	_portal_particles.material = Juice.get_add_mat()
	_portal_particles.amount = 8
	_portal_particles.lifetime = 1.1
	_portal_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_portal_particles.emission_rect_extents = Vector2(8, 3)
	_portal_particles.direction = Vector2(0, -1)
	_portal_particles.spread = 8.0
	_portal_particles.initial_velocity_min = 14.0
	_portal_particles.initial_velocity_max = 26.0
	_portal_particles.gravity = Vector2.ZERO
	_portal_particles.scale_amount_curve = Juice.get_shrink_curve()
	_portal_particles.color_ramp = _make_portal_ramp(Color(0.95, 0.35, 0.3, 0.35))
	add_child(_portal_particles)


func _make_portal_ramp(col: Color) -> Gradient:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
	var bright := col.lerp(Color.WHITE, 0.25)
	bright.a = col.a
	g.colors = PackedColorArray([bright, col, Color(col.r, col.g, col.b, 0.0)])
	return g


func _process(delta: float) -> void:
	if _triggered:
		return
	_beacon_timer += delta
	if _vortex:
		_vortex.rotation += delta * (3.6 if enemies_gone else 0.9)
	if _portal_light:
		var base_e: float = 0.78 if enemies_gone else 0.26
		_portal_light.energy = base_e + sin(_beacon_timer * 2.4) * 0.10
	if _exit_label and enemies_gone:
		_exit_label.position.y = -62.0 + sin(_beacon_timer * 3.0) * 2.0


func _on_body_entered(body):
	if _triggered or SceneTransition.is_transitioning:
		return
	if body.is_in_group("player") and enemies_gone == true and not ("_is_dead" in body and body._is_dead):
		_triggered = true
		SceneTransition.switch()
		await get_tree().create_timer(1.0).timeout
		if not is_inside_tree():
			return
		Randomizer.generate()
		SceneTransition.end()


func unlock_portal(silent: bool = false) -> void:
	if enemies_gone:
		return
	enemies_gone = true
	if not silent:
		AudioManager.play_sfx("portal_unlock", 0.02)
		GlobalScript.notify_portal_unlocked()
	if _vortex:
		_vortex.modulate = Color(0.25, 1.0, 0.72, 1.0)
	if _vortex_core:
		_vortex_core.color = Color(0.85, 1.0, 0.95, 0.95)
	if _exit_label:
		_exit_label.visible = true
	if _portal_light:
		_portal_light.color = Color(0.25, 1.0, 0.72, 1.0)
		_portal_light.energy = 0.78
		_portal_light.texture_scale = 0.95
	if _portal_particles:
		_portal_particles.color_ramp = _make_portal_ramp(Color(0.3, 1.0, 0.78, 0.58))
		_portal_particles.amount = 14
	if not silent:
		var col := get_node_or_null("CollisionShape2D") as Node2D
		var beacon_pos: Vector2 = col.global_position if col else global_position
		Juice.ring(get_tree().current_scene, beacon_pos, Color(0.25, 1.0, 0.72, 0.48), 22.0, 0.45, 1.4)
	for body in get_overlapping_bodies():
		if body.is_in_group("player"):
			_on_body_entered(body)
			break


func _on_enemy_checker_enemies_gone() -> void:
	var silent: bool = Randomizer.is_treasure_room or Randomizer.is_hot_spring_room or (get_parent() != null and str(get_parent().name) in ["Level 4", "Level4", "Level 8", "Level8"])
	unlock_portal(silent)
