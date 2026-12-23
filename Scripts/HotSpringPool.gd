extends Area2D
## Interactive Hot Spring mineral pool: restores HP smoothly while the player soaks.

@export var pool_width: float = 160.0
@export var pool_depth: float = 16.0
@export var max_heal_amount: int = 6

const HEAL_PER_TICK: int = 2
const TICK_INTERVAL: float = 0.42
const SURFACE_SEGMENTS: int = 20

var heal_remaining: int = 6
var _player_in_pool: Node2D = null
var _tick_timer: float = 0.0
var _wave_t: float = 0.0
var _depleted: bool = false
var _last_label_key: String = ""

var _water_body: Polygon2D
var _water_surface: Polygon2D
var _pool_light: PointLight2D
var _lantern_lights: Array[PointLight2D] = []
var _steam_fx: CPUParticles2D
var _bubble_fx: CPUParticles2D
var _status_label: Label


func _ready() -> void:
	heal_remaining = max_heal_amount
	collision_layer = 0
	collision_mask = 1
	monitoring = true
	monitorable = false

	var col := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(maxf(24.0, pool_width - 6.0), 24.0)
	col.shape = rect
	col.position = Vector2(0.0, -12.0)
	add_child(col)

	_build_visuals()
	_refresh_label(true)

	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _build_visuals() -> void:
	var hw := pool_width * 0.5
	var water_top := -13.0

	# Submerged glowing mineral stones & crystals
	var stone_colors: Array[Color] = [
		Color(0.20, 0.54, 0.56, 0.90),
		Color(0.86, 0.64, 0.34, 0.72),
		Color(0.32, 0.88, 0.84, 0.78),
	]
	for i in range(9):
		var sx := lerpf(-hw + 14.0, hw - 14.0, float(i) / 8.0) + float((i % 3) - 1) * 3.0
		var sw := 5.0 + float(i % 3) * 2.2
		var sh := 3.5 + float((i * 7) % 4) * 1.1
		var rock := Polygon2D.new()
		rock.z_index = 1
		rock.color = stone_colors[i % stone_colors.size()]
		rock.polygon = PackedVector2Array([
			Vector2(sx - sw, 0.0),
			Vector2(sx - sw * 0.55, -sh),
			Vector2(sx + sw * 0.45, -sh * 0.9),
			Vector2(sx + sw, 0.0),
		])
		add_child(rock)

	# Deep glowing teal mineral water body
	_water_body = Polygon2D.new()
	_water_body.z_index = 2
	_water_body.color = Color(0.10, 0.72, 0.76, 0.62)
	_water_body.polygon = PackedVector2Array([
		Vector2(-hw, 0.0),
		Vector2(-hw, water_top),
		Vector2(hw, water_top),
		Vector2(hw, 0.0),
	])
	add_child(_water_body)

	# Animated shimmering top surface ribbon
	_water_surface = Polygon2D.new()
	_water_surface.z_index = 3
	_water_surface.color = Color(0.56, 1.0, 0.96, 0.85)
	add_child(_water_surface)
	_update_water_wave()

	# Flanking bathhouse stone lanterns resting on the raised banks (y = -16.0)
	for side in [-1.0, 1.0]:
		var lx: float = side * (hw + 8.0)
		var ly: float = -pool_depth
		var post := Polygon2D.new()
		post.z_index = 1
		post.color = Color(0.28, 0.31, 0.38, 1.0)
		post.polygon = PackedVector2Array([
			Vector2(lx - 5.0, ly),
			Vector2(lx - 3.0, ly - 18.0),
			Vector2(lx + 3.0, ly - 18.0),
			Vector2(lx + 5.0, ly),
		])
		add_child(post)

		var cap := Polygon2D.new()
		cap.z_index = 2
		cap.color = Color(0.36, 0.40, 0.48, 1.0)
		cap.polygon = PackedVector2Array([
			Vector2(lx - 7.0, ly - 24.0),
			Vector2(lx, ly - 29.0),
			Vector2(lx + 7.0, ly - 24.0),
		])
		add_child(cap)

		var bulb := Polygon2D.new()
		bulb.z_index = 2
		bulb.color = Color(1.0, 0.82, 0.46, 0.95)
		bulb.polygon = PackedVector2Array([
			Vector2(lx - 3.0, ly - 18.0),
			Vector2(lx - 3.0, ly - 24.0),
			Vector2(lx + 3.0, ly - 24.0),
			Vector2(lx + 3.0, ly - 18.0),
		])
		add_child(bulb)

		var ll := PointLight2D.new()
		ll.position = Vector2(lx, ly - 21.0)
		ll.color = Color(1.0, 0.78, 0.44, 1.0)
		ll.energy = 0.55
		ll.texture_scale = 0.95
		ll.blend_mode = Light2D.BLEND_MODE_ADD
		ll.texture = Juice.get_glow_tex()
		add_child(ll)
		_lantern_lights.append(ll)

	# Central warm aquamarine thermal glow
	_pool_light = PointLight2D.new()
	_pool_light.position = Vector2(0.0, -14.0)
	_pool_light.color = Color(0.32, 0.96, 0.90, 1.0)
	_pool_light.energy = 0.95
	_pool_light.texture_scale = 2.4
	_pool_light.blend_mode = Light2D.BLEND_MODE_ADD
	_pool_light.texture = Juice.get_glow_tex()
	add_child(_pool_light)

	# Rising mineral steam wisps
	_steam_fx = CPUParticles2D.new()
	_steam_fx.z_index = 4
	_steam_fx.position = Vector2(0.0, -12.0)
	_steam_fx.texture = Juice.get_glow_tex()
	_steam_fx.amount = 18
	_steam_fx.lifetime = 2.6
	_steam_fx.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_steam_fx.emission_rect_extents = Vector2(hw - 10.0, 2.0)
	_steam_fx.direction = Vector2(0.0, -1.0)
	_steam_fx.spread = 18.0
	_steam_fx.initial_velocity_min = 10.0
	_steam_fx.initial_velocity_max = 20.0
	_steam_fx.gravity = Vector2(0.0, -5.0)
	_steam_fx.scale_amount_min = 0.45
	_steam_fx.scale_amount_max = 0.85
	var sg := Gradient.new()
	sg.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	sg.colors = PackedColorArray([
		Color(0.75, 1.0, 0.96, 0.0),
		Color(0.75, 1.0, 0.96, 0.24),
		Color(0.85, 1.0, 0.98, 0.0),
	])
	_steam_fx.color_ramp = sg
	add_child(_steam_fx)

	# Rising thermal bubbles
	_bubble_fx = CPUParticles2D.new()
	_bubble_fx.z_index = 4
	_bubble_fx.position = Vector2(0.0, -4.0)
	_bubble_fx.texture = Juice.get_orb_tex()
	_bubble_fx.material = Juice.get_add_mat()
	_bubble_fx.amount = 12
	_bubble_fx.lifetime = 1.15
	_bubble_fx.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_bubble_fx.emission_rect_extents = Vector2(hw - 12.0, 2.0)
	_bubble_fx.direction = Vector2(0.0, -1.0)
	_bubble_fx.spread = 10.0
	_bubble_fx.initial_velocity_min = 12.0
	_bubble_fx.initial_velocity_max = 24.0
	_bubble_fx.gravity = Vector2(0.0, -10.0)
	_bubble_fx.scale_amount_min = 0.45
	_bubble_fx.scale_amount_max = 0.85
	_bubble_fx.scale_amount_curve = Juice.get_shrink_curve()
	var bg := Gradient.new()
	bg.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	bg.colors = PackedColorArray([
		Color(0.75, 1.0, 0.98, 0.85),
		Color(0.32, 0.96, 0.92, 0.65),
		Color(0.32, 0.96, 0.92, 0.0),
	])
	_bubble_fx.color_ramp = bg
	add_child(_bubble_fx)

	# Status prompt floating clearly above center of pool
	_status_label = Label.new()
	_status_label.position = Vector2(-95.0, -56.0)
	_status_label.size = Vector2(190.0, 24.0)
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_status_label.add_theme_font_size_override("font_size", 7)
	_status_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.9))
	_status_label.add_theme_constant_override("outline_size", 2)
	add_child(_status_label)


func _update_water_wave() -> void:
	if not _water_surface:
		return
	var hw := pool_width * 0.5
	var amp := 0.55 if _depleted else 1.25
	var top_pts := PackedVector2Array()
	var bot_pts := PackedVector2Array()
	for i in range(SURFACE_SEGMENTS + 1):
		var t := float(i) / float(SURFACE_SEGMENTS)
		var x := lerpf(-hw, hw, t)
		var wy := -13.0 + sin(_wave_t * 2.8 + t * TAU * 2.0) * amp
		top_pts.append(Vector2(x, wy - 1.2))
		bot_pts.append(Vector2(x, wy + 1.6))
	var poly := PackedVector2Array()
	for p in top_pts:
		poly.append(p)
	for i in range(bot_pts.size() - 1, -1, -1):
		poly.append(bot_pts[i])
	_water_surface.polygon = poly


func _process(delta: float) -> void:
	_wave_t += delta
	_update_water_wave()
	if _pool_light:
		if _depleted:
			_pool_light.energy = 0.35 + sin(_wave_t * 1.4) * 0.04
		else:
			_pool_light.energy = 0.95 + sin(_wave_t * 2.6) * 0.14


func _physics_process(delta: float) -> void:
	if is_instance_valid(_player_in_pool):
		var is_dead := "_is_dead" in _player_in_pool and bool(_player_in_pool._is_dead)
		if not is_dead and not SceneTransition.is_transitioning and heal_remaining > 0:
			var cur_hp := GlobalScript.get_player_health()
			var max_hp := GlobalScript.get_max_health()
			if cur_hp < max_hp:
				_tick_timer -= delta
				if _tick_timer <= 0.0:
					_tick_timer = TICK_INTERVAL
					_apply_heal_tick(cur_hp, max_hp)
			else:
				_tick_timer = 0.12
	_refresh_label(false)


func _apply_heal_tick(cur_hp: int, max_hp: int) -> void:
	var amt := mini(HEAL_PER_TICK, mini(heal_remaining, max_hp - cur_hp))
	if amt <= 0:
		return
	var new_hp := cur_hp + amt
	GlobalScript.set_player_health(new_hp)
	if is_instance_valid(_player_in_pool) and "health_component" in _player_in_pool and _player_in_pool.health_component:
		_player_in_pool.health_component.health = float(new_hp)
	heal_remaining -= amt

	var pitch := 0.88 + 0.08 * float(max_heal_amount - heal_remaining) / float(maxi(1, max_heal_amount))
	AudioManager.play_sfx("relic_claim", 0.03, -4.0, pitch)
	var world := get_tree().current_scene
	if world and is_instance_valid(_player_in_pool):
		Juice.ring(world, _player_in_pool.global_position, Color(0.35, 1.0, 0.88, 0.85), 18.0, 0.28, 1.4)
		Juice.energy_burst(world, _player_in_pool.global_position, Color(0.45, 1.0, 0.90), Vector2.UP, 6)
		Juice.damage_number(world, _player_in_pool.global_position + Vector2(0, -18), "+%d HP" % amt, {"color": Color(0.35, 1.0, 0.88)})

	if heal_remaining <= 0:
		_depleted = true
		if world:
			Juice.damage_number(world, global_position + Vector2(0, -34), "SPRING RESTORED", {"color": Color(0.65, 0.92, 0.96)})
		_apply_depleted_visuals()
	_refresh_label(true)


func _apply_depleted_visuals() -> void:
	if _water_body:
		_water_body.color = Color(0.16, 0.36, 0.42, 0.56)
	if _water_surface:
		_water_surface.color = Color(0.40, 0.64, 0.68, 0.62)
	if _pool_light:
		_pool_light.color = Color(0.34, 0.64, 0.68, 1.0)
		_pool_light.energy = 0.35
	if _steam_fx:
		_steam_fx.amount = 6
	if _bubble_fx:
		_bubble_fx.emitting = false


func _refresh_label(force: bool) -> void:
	if not _status_label:
		return
	var in_pool := is_instance_valid(_player_in_pool)
	var cur_hp := GlobalScript.get_player_health()
	var max_hp := GlobalScript.get_max_health()
	var state_key := "%d_%s_%d_%d" % [heal_remaining, str(in_pool), cur_hp, max_hp]
	if not force and state_key == _last_label_key:
		return
	_last_label_key = state_key
	if heal_remaining <= 0:
		_status_label.text = "HOT SPRING\nRestored"
		_status_label.add_theme_color_override("font_color", Color(0.62, 0.78, 0.82))
	elif in_pool and cur_hp >= max_hp:
		_status_label.text = "HOT SPRING\nHP FULL (+%d HP remaining)" % heal_remaining
		_status_label.add_theme_color_override("font_color", Color(0.66, 0.96, 0.94))
	elif in_pool:
		_status_label.text = "SOAKING... (+%d HP left)" % heal_remaining
		_status_label.add_theme_color_override("font_color", Color(0.35, 1.0, 0.88))
	else:
		_status_label.text = "HOT SPRING\nSoak to restore +%d HP" % heal_remaining
		_status_label.add_theme_color_override("font_color", Color(0.55, 1.0, 0.94))


func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player"):
		_player_in_pool = body as Node2D
		_tick_timer = 0.08
		_refresh_label(true)


func _on_body_exited(body: Node) -> void:
	if body == _player_in_pool:
		_player_in_pool = null
		_refresh_label(true)
