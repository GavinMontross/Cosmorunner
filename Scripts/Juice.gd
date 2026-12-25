extends Node
## Consolidated game-feel autoload for CosmoRunner:
## Bounded Camera2D shake/kick (zero rotation shimmer), hitstop, flash, pop,
## squash/stretch, dash afterimages, pooled damage numbers, rings, & splatters.

const MAX_DECALS := 80
const MAX_SHAKE_PX := 6.0
const MAX_KICK_PX := 3.0
const DamageNumber := preload("res://Scripts/DamageNumber.gd")

const FX_DEFS := {
	"fire_sparks": {"path": "res://Assets/Fire+Sparks-SpriteSheet.png", "h": 4, "v": 5, "frames": 19, "fps": 32.0, "add": true},
	"gravity": {"path": "res://Assets/Gravity-SpriteSheet.png", "h": 4, "v": 5, "frames": 20, "fps": 30.0, "add": true},
	"death_burst": {"path": "res://Assets/Spawns/deathanimation.png", "h": 6, "v": 1, "frames": 6, "fps": 18.0, "add": false},
	"spawn_portal": {"path": "res://Assets/Spawns/enemyspawn.png", "h": 7, "v": 1, "frames": 7, "fps": 22.0, "add": true},
	"laser_hit": {"path": "res://Assets/weapon/bullets/laserbulletcollision.png", "h": 4, "v": 1, "frames": 4, "fps": 24.0, "add": true},
	"enemy_hit": {"path": "res://Assets/weapon/bullets/enemybulletcollision.png", "h": 5, "v": 1, "frames": 5, "fps": 24.0, "add": true},
	"warped_spark": {"path": "res://Assets/WarpedShootingFX/Warped shooting fx files/Assets/Pixelart/spark/spritesheet.png", "h": 5, "v": 1, "frames": 5, "fps": 24.0, "add": true},
	"warped_pulse": {"path": "res://Assets/WarpedShootingFX/Warped shooting fx files/Assets/Pixelart/Pulse/spritesheet.png", "h": 4, "v": 1, "frames": 4, "fps": 24.0, "add": true},
	"warped_hit": {"path": "res://Assets/WarpedShootingFX/Warped shooting fx files/Assets/Pixelart/hits/Hits-2/spritesheet.png", "h": 7, "v": 1, "frames": 7, "fps": 26.0, "add": true},
	"warped_charged": {"path": "res://Assets/WarpedShootingFX/Warped shooting fx files/Assets/Pixelart/charged/spritesheet.png", "h": 6, "v": 1, "frames": 6, "fps": 24.0, "add": true},
	"warped_bolt": {"path": "res://Assets/WarpedShootingFX/Warped shooting fx files/Assets/Pixelart/Bolt/spritesheet.png", "h": 4, "v": 1, "frames": 4, "fps": 24.0, "add": true},
}
var _fx_textures: Dictionary = {}

var _trauma: float = 0.0
var _kick: Vector2 = Vector2.ZERO
var _zoom_punch: float = 0.0
var _base_zoom: Vector2 = Vector2.ONE
var _last_cam: Camera2D = null
var _last_scene: Node = null
var _time: float = 0.0
var _decals: Array[Sprite2D] = []
var _spark_tex: ImageTexture
var _orb_tex: ImageTexture
var _dust_tex: ImageTexture
var _droplet_tex: ImageTexture
var _shrink_curve: Curve
var _splat_tex: ImageTexture
var _glow_tex: ImageTexture
var _cone_tex: ImageTexture
var _add_mat: CanvasItemMaterial
var _hitstop_token: int = 0
var camera_override: bool = false
var zoom_override: bool = false
var _current_shake_offset: Vector2 = Vector2.ZERO
var _flashes: Dictionary = {}
var _pops: Dictionary = {}
var _dmg_pool: Array[Node] = []


func _ready() -> void:
	# 1) 6x2 bright tapered spark streak
	var sp_img := Image.create(6, 2, false, Image.FORMAT_RGBA8)
	sp_img.fill(Color(0, 0, 0, 0))
	for x in range(6):
		var a := 1.0 if (x >= 1 and x <= 4) else 0.55
		sp_img.set_pixel(x, 0, Color(1, 1, 1, a))
		sp_img.set_pixel(x, 1, Color(1, 1, 1, a * 0.75))
	_spark_tex = ImageTexture.create_from_image(sp_img)

	# 2) 5x5 soft-edged circular pixel orb
	var ob_img := Image.create(5, 5, false, Image.FORMAT_RGBA8)
	for y in range(5):
		for x in range(5):
			var d := Vector2(x - 2.0, y - 2.0).length()
			var a := clampf(1.0 - d / 2.6, 0.0, 1.0)
			ob_img.set_pixel(x, y, Color(1, 1, 1, a * a))
	_orb_tex = ImageTexture.create_from_image(ob_img)

	# 3) 4x4 soft rounded dust puff
	var du_img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	for y in range(4):
		for x in range(4):
			var d := Vector2(x - 1.5, y - 1.5).length()
			var a := clampf(1.0 - d / 2.2, 0.0, 1.0) * 0.85
			du_img.set_pixel(x, y, Color(1, 1, 1, a))
	_dust_tex = ImageTexture.create_from_image(du_img)

	# 4) 3x3 rounded opaque pixel blood/slime droplet (no soft halo)
	var dr_img := Image.create(3, 3, false, Image.FORMAT_RGBA8)
	dr_img.fill(Color(0, 0, 0, 0))
	dr_img.set_pixel(1, 0, Color.WHITE)
	dr_img.set_pixel(0, 1, Color.WHITE)
	dr_img.set_pixel(1, 1, Color.WHITE)
	dr_img.set_pixel(2, 1, Color.WHITE)
	dr_img.set_pixel(1, 2, Color.WHITE)
	_droplet_tex = ImageTexture.create_from_image(dr_img)

	_shrink_curve = Curve.new()
	_shrink_curve.add_point(Vector2(0.0, 1.2))
	_shrink_curve.add_point(Vector2(0.45, 0.85))
	_shrink_curve.add_point(Vector2(1.0, 0.0))

	var s_img := Image.create(6, 4, false, Image.FORMAT_RGBA8)
	s_img.fill(Color(0, 0, 0, 0))
	for y in range(1, 3):
		for x in range(1, 5):
			s_img.set_pixel(x, y, Color.WHITE)
	s_img.set_pixel(0, 2, Color.WHITE)
	s_img.set_pixel(5, 1, Color.WHITE)
	_splat_tex = ImageTexture.create_from_image(s_img)

	_add_mat = CanvasItemMaterial.new()
	_add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow_tex = _bake_glow_tex(96)
	_cone_tex = _bake_cone_tex(128)


func get_glow_tex() -> ImageTexture:
	return _glow_tex


func get_cone_tex() -> ImageTexture:
	return _cone_tex


func get_add_mat() -> CanvasItemMaterial:
	return _add_mat


func get_orb_tex() -> ImageTexture:
	return _orb_tex


func get_spark_tex() -> ImageTexture:
	return _spark_tex


func get_dust_tex() -> ImageTexture:
	return _dust_tex


func get_shrink_curve() -> Curve:
	return _shrink_curve


func _bake_glow_tex(sz: int) -> ImageTexture:
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c := Vector2(sz * 0.5, sz * 0.5)
	var r := sz * 0.48
	for y in sz:
		for x in sz:
			var d := Vector2(float(x), float(y)).distance_to(c)
			if d < r:
				var nd := d / r
				var inv := 1.0 / (1.0 + 10.0 * nd * nd)
				var edge := clampf(1.0 - nd, 0.0, 1.0)
				img.set_pixel(x, y, Color(1, 1, 1, clampf(inv * edge * 1.15, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)


func _bake_cone_tex(sz: int) -> ImageTexture:
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var o := Vector2(10.0, sz * 0.5)
	var max_d := float(sz) - 14.0
	for y in sz:
		for x in sz:
			var d := Vector2(float(x), float(y)) - o
			var dist := d.length()
			if dist > max_d or d.x <= 0.0:
				continue
			var ang := absf(atan2(d.y, d.x))
			if ang > 0.44:
				continue
			var nd := dist / max_d
			var a := (1.0 / (1.0 + 3.5 * nd * nd)) * (1.0 - nd) * pow(clampf(1.0 - ang / 0.44, 0.0, 1.0), 0.75)
			img.set_pixel(x, y, Color(1.0, 0.96, 0.88, clampf(a, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)


func impact_spark(world: Node, pos: Vector2, color: Color = Color(0.55, 0.95, 1.0, 0.9)) -> void:
	if world == null or not is_instance_valid(world) or _glow_tex == null:
		return
	var s := Sprite2D.new()
	s.texture = _glow_tex
	s.material = _add_mat
	s.global_position = pos
	s.scale = Vector2(0.09, 0.09)
	s.modulate = color
	s.z_index = 8
	world.add_child(s)
	var tw := s.create_tween()
	tw.set_parallel(true)
	tw.tween_property(s, "scale", Vector2(0.18, 0.18), 0.10).set_ease(Tween.EASE_OUT)
	tw.tween_property(s, "modulate:a", 0.0, 0.10)
	tw.chain().tween_callback(s.queue_free)


func muzzle_sparks(world: Node, pos: Vector2, dir: Vector2, color: Color = Color(0.55, 0.96, 1.0, 0.95)) -> void:
	if world == null or not is_instance_valid(world) or _spark_tex == null:
		return
	var p := CPUParticles2D.new()
	p.texture = _spark_tex
	p.material = _add_mat
	p.global_position = pos
	p.z_index = 7
	p.emitting = true
	p.one_shot = true
	p.amount = 4
	p.lifetime = 0.15
	p.explosiveness = 0.95
	p.direction = dir.normalized() if dir.length() > 0.05 else Vector2.RIGHT
	p.spread = 28.0
	p.gravity = Vector2.ZERO
	p.damping_min = 120.0
	p.damping_max = 220.0
	p.initial_velocity_min = 45.0
	p.initial_velocity_max = 95.0
	p.scale_amount_min = 0.40
	p.scale_amount_max = 0.70
	p.particle_flag_align_y = true
	p.scale_amount_curve = _shrink_curve
	p.color_ramp = _make_color_ramp(color)
	world.add_child(p)
	get_tree().create_timer(0.22).timeout.connect(func():
		if is_instance_valid(p):
			p.queue_free()
	)


func blaster_impact(world: Node, pos: Vector2, normal: Vector2, color: Color = Color(0.38, 0.94, 1.0), is_heavy: bool = false, is_wall: bool = true) -> void:
	if world == null or not is_instance_valid(world):
		return
	var n := normal.normalized() if normal.length() > 0.05 else Vector2.UP

	# 1) Dynamic real-time impact flash lighting up surrounding walls & sprites
	if _glow_tex:
		var fl := PointLight2D.new()
		fl.top_level = true
		fl.global_position = pos + n * 2.0
		fl.texture = _glow_tex
		fl.blend_mode = Light2D.BLEND_MODE_ADD
		fl.color = color.lerp(Color(1.0, 0.94, 0.78), 0.45)
		fl.energy = 2.1 if is_heavy else 1.35
		fl.texture_scale = 1.45 if is_heavy else 0.95
		world.add_child(fl)
		var ltw := fl.create_tween()
		ltw.tween_property(fl, "energy", 0.0, 0.14 if is_heavy else 0.10).set_ease(Tween.EASE_OUT)
		ltw.tween_callback(fl.queue_free)

	# 2) Blazing incandescent white-hot 4-point star flare
	var flare := Node2D.new()
	flare.top_level = true
	flare.z_index = 10
	flare.global_position = pos + n * 1.0
	flare.rotation = n.angle()
	world.add_child(flare)

	var sc := 1.45 if is_heavy else 1.0
	var outer := Polygon2D.new()
	outer.material = _add_mat
	outer.color = Color(color.r, color.g, color.b, 0.95)
	outer.polygon = PackedVector2Array([
		Vector2(-2.0 * sc, 0), Vector2(0, -6.5 * sc), Vector2(9.0 * sc, 0), Vector2(0, 6.5 * sc),
	])
	flare.add_child(outer)

	var inner := Polygon2D.new()
	inner.material = _add_mat
	inner.color = Color(1.0, 0.98, 0.92, 1.0)
	inner.polygon = PackedVector2Array([
		Vector2(-1.2 * sc, 0), Vector2(0, -3.2 * sc), Vector2(5.5 * sc, 0), Vector2(0, 3.2 * sc),
	])
	flare.add_child(inner)

	var ftw := flare.create_tween().set_parallel(true)
	ftw.tween_property(flare, "scale", Vector2(1.45, 0.25), 0.085).set_ease(Tween.EASE_OUT)
	ftw.tween_property(flare, "modulate:a", 0.0, 0.085)
	ftw.chain().tween_callback(flare.queue_free)

	# 3) Directional incandescent ricochet spark shower with gravity (Battlefront / Fallen Order feel)
	if _spark_tex:
		var sp := CPUParticles2D.new()
		sp.top_level = true
		sp.texture = _spark_tex
		sp.material = _add_mat
		sp.global_position = pos + n * 1.5
		sp.z_index = 9
		sp.emitting = true
		sp.one_shot = true
		sp.amount = 14 if is_heavy else 9
		sp.lifetime = 0.28 if is_heavy else 0.22
		sp.explosiveness = 0.95
		sp.direction = n
		sp.spread = 68.0
		sp.gravity = Vector2(0.0, 290.0)
		sp.damping_min = 45.0
		sp.damping_max = 110.0
		sp.initial_velocity_min = 58.0 if is_heavy else 44.0
		sp.initial_velocity_max = 155.0 if is_heavy else 118.0
		sp.scale_amount_min = 0.45
		sp.scale_amount_max = 0.95 if is_heavy else 0.72
		sp.particle_flag_align_y = true
		sp.scale_amount_curve = _shrink_curve
		var grad := Gradient.new()
		grad.offsets = PackedFloat32Array([0.0, 0.28, 0.72, 1.0])
		grad.colors = PackedColorArray([
			Color(1.0, 0.99, 0.90, 1.0),
			Color(1.0, 0.78, 0.34, 0.98),
			Color(color.r, color.g, color.b, 0.85),
			Color(color.r * 0.5, color.g * 0.4, color.b * 0.4, 0.0),
		])
		sp.color_ramp = grad
		world.add_child(sp)
		get_tree().create_timer(0.36).timeout.connect(func():
			if is_instance_valid(sp):
				sp.queue_free()
		)

	# 4) Wall hits leave a cooling molten blaster scorch mark + tiny rising vapor wisp
	if is_wall:
		var scorch := Sprite2D.new()
		scorch.top_level = true
		scorch.texture = _orb_tex
		scorch.global_position = pos
		scorch.z_index = 2
		var s_rad := 1.45 if is_heavy else 1.05
		scorch.scale = Vector2(s_rad, s_rad)
		scorch.modulate = Color(0.06, 0.05, 0.06, 0.82)
		world.add_child(scorch)

		var ember := Sprite2D.new()
		ember.texture = _orb_tex
		ember.material = _add_mat
		ember.scale = Vector2(0.72, 0.72)
		ember.modulate = Color(1.0, 0.72, 0.26, 0.95)
		scorch.add_child(ember)

		var etw := ember.create_tween().set_parallel(true)
		etw.tween_property(ember, "modulate", Color(0.9, 0.22, 0.05, 0.0), 1.35).set_ease(Tween.EASE_OUT)
		etw.tween_property(ember, "scale", Vector2(0.35, 0.35), 1.35)

		_decals.append(scorch)
		while _decals.size() > MAX_DECALS:
			var old := _decals.pop_front() as Sprite2D
			if is_instance_valid(old):
				old.queue_free()

		var stw := scorch.create_tween()
		stw.tween_interval(5.5)
		stw.tween_property(scorch, "modulate:a", 0.0, 1.2)
		stw.tween_callback(func():
			_decals.erase(scorch)
			if is_instance_valid(scorch):
				scorch.queue_free()
		)

		if _dust_tex:
			var wisp := Sprite2D.new()
			wisp.top_level = true
			wisp.texture = _dust_tex
			wisp.global_position = pos + n * 2.0
			wisp.z_index = 7
			wisp.scale = Vector2(0.75, 0.75)
			wisp.modulate = Color(0.28, 0.28, 0.32, 0.55)
			world.add_child(wisp)
			var wtw := wisp.create_tween().set_parallel(true)
			wtw.tween_property(wisp, "global_position", wisp.global_position + Vector2(randf_range(-5.0, 5.0), -14.0), 0.34).set_ease(Tween.EASE_OUT)
			wtw.tween_property(wisp, "scale", Vector2(1.8, 1.8), 0.34)
			wtw.tween_property(wisp, "modulate:a", 0.0, 0.34)
			wtw.chain().tween_callback(wisp.queue_free)


func shake(amount: float = 0.25) -> void:
	if not GlobalScript.screen_shake_enabled:
		return
	_trauma = clampf(_trauma + amount, 0.0, 1.0)


func kick(dir: Vector2, amount: float = 2.0) -> void:
	if not GlobalScript.screen_shake_enabled:
		return
	if dir.length() > 0.001:
		_kick += dir.normalized() * amount
		if _kick.length() > MAX_KICK_PX:
			_kick = _kick.normalized() * MAX_KICK_PX


func set_base_zoom(z: Vector2) -> void:
	_base_zoom = z


func zoom_punch(amount: float = 0.025) -> void:
	_zoom_punch = maxf(_zoom_punch, amount)


func get_shake_offset() -> Vector2:
	return _current_shake_offset


func _prune_dict(d: Dictionary) -> void:
	for k in d.keys():
		if not is_instance_valid(k):
			d.erase(k)


func _process(delta: float) -> void:
	var cur := get_tree().current_scene
	if cur != _last_scene:
		_last_scene = cur
		_decals.clear()
		_flashes.clear()
		_pops.clear()
		_trauma = 0.0
		_kick = Vector2.ZERO
		_zoom_punch = 0.0
		_current_shake_offset = Vector2.ZERO
		camera_override = false
		zoom_override = false

	_kick = _kick.move_toward(Vector2.ZERO, _kick.length() * 14.0 * delta + 2.0 * delta)
	_zoom_punch = maxf(_zoom_punch - 8.0 * _zoom_punch * delta - 0.02 * delta, 0.0)

	_time += delta
	_trauma = maxf(_trauma - 2.6 * delta, 0.0)
	var shake_amt := _trauma * _trauma
	var raw_offset := _kick
	if shake_amt > 0.0:
		var nx := sin(_time * 32.0 + 1.0) * cos(_time * 22.0 + 2.0)
		var ny := sin(_time * 32.0 + 13.0) * cos(_time * 22.0 + 26.0)
		raw_offset += Vector2(MAX_SHAKE_PX * shake_amt * nx, MAX_SHAKE_PX * 0.75 * shake_amt * ny)
	var max_mag: float = MAX_SHAKE_PX + MAX_KICK_PX
	_current_shake_offset = Vector2(clampf(raw_offset.x, -max_mag, max_mag), clampf(raw_offset.y, -max_mag, max_mag))

	var cam := get_viewport().get_camera_2d()
	if cam == null or not is_instance_valid(cam):
		return
	if camera_override:
		return
	if cam != _last_cam:
		_last_cam = cam
		_base_zoom = cam.zoom
		cam.ignore_rotation = true
		cam.limit_smoothed = false
		cam.rotation_degrees = 0.0
		cam.offset = Vector2.ZERO
		cam.reset_smoothing()
		cam.force_update_scroll()

	if not zoom_override:
		cam.zoom = _base_zoom * (1.0 + _zoom_punch)

	# Clamp camera offset so shake never peeks past room limits
	cam.offset = _clamp_cam_offset(cam, _current_shake_offset)
	cam.rotation_degrees = 0.0


func _clamp_cam_offset(cam: Camera2D, off: Vector2) -> Vector2:
	var max_mag: float = MAX_SHAKE_PX + MAX_KICK_PX
	var ox: float = clampf(off.x, -max_mag, max_mag)
	var oy: float = clampf(off.y, -max_mag, max_mag)
	if cam.limit_left > -1000000 and cam.limit_right < 1000000:
		var half_view := get_viewport().get_visible_rect().size * 0.5 / cam.zoom
		var c := cam.get_screen_center_position()
		var lim_min_x := float(cam.limit_left) + half_view.x
		var lim_max_x := float(cam.limit_right) - half_view.x
		var lim_min_y := float(cam.limit_top) + half_view.y
		var lim_max_y := float(cam.limit_bottom) - half_view.y
		if lim_min_x <= lim_max_x:
			var base_x := clampf(c.x, lim_min_x, lim_max_x)
			ox = clampf(ox, lim_min_x - base_x, lim_max_x - base_x)
		else:
			ox = 0.0
		if lim_min_y <= lim_max_y:
			var base_y := clampf(c.y, lim_min_y, lim_max_y)
			oy = clampf(oy, lim_min_y - base_y, lim_max_y - base_y)
		else:
			oy = 0.0
	return Vector2(ox, oy)


func cancel_hitstop() -> void:
	_hitstop_token += 1
	Engine.time_scale = 1.0


func hitstop(duration: float = 0.05, time_scale: float = 0.05) -> void:
	var plr := get_tree().get_first_node_in_group("player")
	if plr and "_is_dead" in plr and plr._is_dead:
		return
	_hitstop_token += 1
	var token := _hitstop_token
	Engine.time_scale = time_scale
	await get_tree().create_timer(duration, true, false, true).timeout
	plr = get_tree().get_first_node_in_group("player")
	if plr and "_is_dead" in plr and plr._is_dead:
		return
	if token == _hitstop_token:
		Engine.time_scale = 1.0


func flash(target: CanvasItem, color: Color = Color(3.0, 3.0, 3.0, 1.0), duration: float = 0.12, back_to: Variant = null) -> void:
	if target == null or not is_instance_valid(target):
		return
	_prune_dict(_flashes)
	var rest: Color
	if _flashes.has(target):
		var e: Dictionary = _flashes[target]
		rest = e["rest"]
		var old: Tween = e["tween"]
		if old != null and old.is_valid():
			old.kill()
	else:
		rest = target.modulate
	if back_to != null:
		rest = back_to
	target.modulate = color
	var t := target.create_tween()
	t.tween_property(target, "modulate", rest, duration)
	_flashes[target] = {"tween": t, "rest": rest}
	t.finished.connect(func() -> void:
		if is_instance_valid(target):
			target.modulate = rest
		_flashes.erase(target))


func stop_pop(node: Node) -> void:
	if _pops.has(node):
		var old: Tween = _pops[node].get("tween")
		if old != null and old.is_valid():
			old.kill()
		_pops.erase(node)


func pop(node: Node, scale_mult: float = 1.25, duration: float = 0.18) -> void:
	if node == null or not is_instance_valid(node) or not ("scale" in node):
		return
	_prune_dict(_pops)
	var base: Vector2
	if _pops.has(node):
		var e: Dictionary = _pops[node]
		base = e["base"]
		var old: Tween = e["tween"]
		if old != null and old.is_valid():
			old.kill()
	else:
		base = node.scale
	node.scale = base * scale_mult
	var t := node.create_tween()
	t.tween_property(node, "scale", base, duration).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	_pops[node] = {"tween": t, "base": base}
	t.finished.connect(func() -> void:
		if is_instance_valid(node):
			node.scale = base
		_pops.erase(node))


func squash(node: Node2D, base_scale: Vector2, amount: float = 0.22, duration: float = 0.18) -> void:
	if node == null or not is_instance_valid(node):
		return
	_prune_dict(_pops)
	if _pops.has(node):
		var old: Tween = _pops[node]["tween"]
		if old != null and old.is_valid():
			old.kill()
	node.scale = Vector2(base_scale.x * (1.0 + amount), base_scale.y * (1.0 - amount))
	var tw := node.create_tween()
	tw.tween_property(node, "scale", base_scale, duration).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	_pops[node] = {"tween": tw, "base": base_scale}
	tw.finished.connect(func() -> void:
		if is_instance_valid(node):
			node.scale = base_scale
		_pops.erase(node))


func stretch(node: Node2D, base_scale: Vector2, amount: float = 0.22, duration: float = 0.18) -> void:
	squash(node, base_scale, -amount, duration)


func damage_number(parent: Node, world_pos: Vector2, value: Variant, options: Dictionary = {}) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var n: Node = _dmg_pool.pop_back() if not _dmg_pool.is_empty() else DamageNumber.new()
	if n.get_parent() != parent:
		if n.get_parent() != null:
			n.get_parent().remove_child(n)
		parent.add_child(n)
	n.global_position = world_pos
	n.play(value, options, Callable(self, "_recycle_dmg").bind(n))


func _recycle_dmg(n: Node) -> void:
	if is_instance_valid(n):
		if n.get_parent() != null:
			n.get_parent().remove_child(n)
		_dmg_pool.append(n)


func afterimage(world: Node, sprite: Sprite2D, tint: Color = Color(0.55, 0.9, 1.0, 0.5), duration: float = 0.22) -> void:
	if world == null or not is_instance_valid(world) or sprite == null:
		return
	var ghost := Sprite2D.new()
	ghost.texture = sprite.texture
	ghost.hframes = sprite.hframes
	ghost.vframes = sprite.vframes
	ghost.frame = sprite.frame
	ghost.offset = sprite.offset
	ghost.global_position = sprite.global_position
	ghost.global_rotation = sprite.global_rotation
	ghost.global_scale = sprite.global_scale
	ghost.flip_h = sprite.flip_h
	ghost.modulate = tint
	ghost.z_index = sprite.z_index - 1
	world.add_child(ghost)
	var tw := ghost.create_tween()
	tw.tween_property(ghost, "modulate:a", 0.0, duration)
	tw.tween_callback(ghost.queue_free)


func ring(world: Node, pos: Vector2, color: Color = Color.WHITE, radius: float = 18.0, duration: float = 0.28, width: float = 1.5) -> void:
	if world == null or not is_instance_valid(world):
		return
	var line := Line2D.new()
	line.closed = true
	line.antialiased = true
	line.points = _circle_points(radius * 0.35, 28)
	line.width = width
	line.default_color = color
	line.global_position = pos
	line.z_index = 6
	world.add_child(line)
	var grow := func(r: float) -> void:
		if is_instance_valid(line):
			line.points = _circle_points(r, 28)
	var tw := line.create_tween()
	tw.set_parallel(true)
	tw.tween_method(grow, radius * 0.35, radius, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(line, "modulate:a", 0.0, duration)
	tw.chain().tween_callback(line.queue_free)


func _make_color_ramp(color: Color) -> Gradient:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.25, 0.75, 1.0])
	var hot := color.lerp(Color.WHITE, 0.55)
	hot.a = color.a
	var mid := color
	var tail := Color(color.r, color.g, color.b, 0.0)
	g.colors = PackedColorArray([hot, mid, mid, tail])
	return g


func blood_burst(world: Node, pos: Vector2, color: Color, dir: Vector2 = Vector2.UP, count: int = 16, leave_decal: bool = true) -> void:
	if world == null or not is_instance_valid(world) or _droplet_tex == null:
		return
	var p := CPUParticles2D.new()
	p.texture = _droplet_tex
	p.global_position = pos
	p.z_index = 6
	p.emitting = true
	p.one_shot = true
	p.amount = count
	p.lifetime = 0.50
	p.explosiveness = 0.92
	p.direction = dir.normalized() if dir.length() > 0.05 else Vector2.UP
	p.spread = 85.0
	p.gravity = Vector2(0, 360.0)
	p.damping_min = 30.0
	p.damping_max = 70.0
	p.initial_velocity_min = 65.0
	p.initial_velocity_max = 155.0
	p.scale_amount_min = 0.8
	p.scale_amount_max = 1.4
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.72, 1.0])
	g.colors = PackedColorArray([color, color, Color(color.r, color.g, color.b, 0.0)])
	p.color_ramp = g
	world.add_child(p)
	get_tree().create_timer(0.58).timeout.connect(func():
		if is_instance_valid(p):
			p.queue_free()
	)

	if leave_decal and world is Node2D:
		var space := (world as Node2D).get_world_2d().direct_space_state
		if space:
			for _d in range(3):
				var from := pos + Vector2(randf_range(-12.0, 12.0), 0.0)
				var query := PhysicsRayQueryParameters2D.create(from, from + Vector2(0.0, 140.0), 12)
				query.collide_with_areas = false
				var hit := space.intersect_ray(query)
				if not hit.is_empty():
					var decal := Sprite2D.new()
					decal.texture = _splat_tex
					decal.global_position = Vector2(hit["position"]) + Vector2(0.0, -1.0)
					decal.scale = Vector2(randf_range(1.2, 2.0), 0.50)
					decal.modulate = Color(color.r, color.g, color.b, 0.92)
					decal.z_index = 0
					world.add_child(decal)
					_decals.append(decal)
					while _decals.size() > MAX_DECALS:
						var old: Sprite2D = _decals.pop_front()
						if is_instance_valid(old):
							old.queue_free()


func splatter_burst(world: Node, pos: Vector2, color: Color, dir: Vector2 = Vector2.UP, count: int = 8, leave_decal: bool = true) -> void:
	if world == null or not is_instance_valid(world):
		return
	var p := CPUParticles2D.new()
	p.texture = _spark_tex
	p.material = _add_mat
	p.global_position = pos
	p.z_index = 6
	p.emitting = true
	p.one_shot = true
	p.amount = count
	p.lifetime = 0.42
	p.explosiveness = 0.92
	p.direction = dir.normalized() if dir.length() > 0.05 else Vector2.UP
	p.spread = 75.0
	p.gravity = Vector2(0, 220)
	p.damping_min = 75.0
	p.damping_max = 155.0
	p.initial_velocity_min = 75.0
	p.initial_velocity_max = 165.0
	p.scale_amount_min = 1.65
	p.scale_amount_max = 2.85
	p.particle_flag_align_y = true
	p.scale_amount_curve = _shrink_curve
	p.color_ramp = _make_color_ramp(color)
	world.add_child(p)
	get_tree().create_timer(0.52).timeout.connect(func():
		if is_instance_valid(p):
			p.queue_free()
	)

	if leave_decal and world is Node2D:
		var space := (world as Node2D).get_world_2d().direct_space_state
		if space:
			for _d in range(2):
				var from := pos + Vector2(randf_range(-10.0, 10.0), 0.0)
				var query := PhysicsRayQueryParameters2D.create(from, from + Vector2(0.0, 140.0), 12)
				query.collide_with_areas = false
				var hit := space.intersect_ray(query)
				if not hit.is_empty():
					var decal := Sprite2D.new()
					decal.texture = _splat_tex
					decal.global_position = Vector2(hit["position"]) + Vector2(0.0, -1.0)
					decal.scale = Vector2(randf_range(1.4, 2.2), 0.55)
					decal.modulate = Color(color.r, color.g, color.b, 0.85)
					decal.z_index = 0
					world.add_child(decal)
					_decals.append(decal)
					while _decals.size() > MAX_DECALS:
						var old: Sprite2D = _decals.pop_front()
						if is_instance_valid(old):
							old.queue_free()


func energy_burst(world: Node, pos: Vector2, color: Color, dir: Vector2 = Vector2.UP, count: int = 10) -> void:
	if world == null or not is_instance_valid(world):
		return
	var p := CPUParticles2D.new()
	p.texture = _orb_tex
	p.material = _add_mat
	p.global_position = pos
	p.z_index = 7
	p.emitting = true
	p.one_shot = true
	p.amount = count
	p.lifetime = 0.34
	p.explosiveness = 0.9
	p.direction = dir.normalized() if dir.length() > 0.05 else Vector2.UP
	p.spread = 180.0
	p.gravity = Vector2.ZERO
	p.damping_min = 90.0
	p.damping_max = 170.0
	p.initial_velocity_min = 40.0
	p.initial_velocity_max = 110.0
	p.scale_amount_curve = _shrink_curve
	p.color_ramp = _make_color_ramp(color)
	world.add_child(p)
	get_tree().create_timer(0.45).timeout.connect(func():
		if is_instance_valid(p):
			p.queue_free()
	)


func dust_puff(world: Node, pos: Vector2, color: Color = Color(0.82, 0.88, 0.95, 0.65), dir: Vector2 = Vector2.UP, count: int = 5, speed_scale: float = 1.0, spread_deg: float = 65.0) -> void:
	if world == null or not is_instance_valid(world):
		return
	var p := CPUParticles2D.new()
	p.texture = _dust_tex
	p.global_position = pos
	p.z_index = 4
	p.emitting = true
	p.one_shot = true
	p.amount = count
	p.lifetime = 0.48
	p.explosiveness = 0.88
	p.direction = dir.normalized() if dir.length() > 0.05 else Vector2.UP
	p.spread = spread_deg
	p.gravity = Vector2(0, 12)
	p.damping_min = 48.0
	p.damping_max = 95.0
	p.initial_velocity_min = 28.0 * speed_scale
	p.initial_velocity_max = 68.0 * speed_scale
	p.scale_amount_min = 1.65
	p.scale_amount_max = 2.90
	p.scale_amount_curve = _shrink_curve
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	g.colors = PackedColorArray([color, Color(color.r, color.g, color.b, color.a * 0.6), Color(color.r, color.g, color.b, 0.0)])
	p.color_ramp = g
	world.add_child(p)
	get_tree().create_timer(0.56).timeout.connect(func():
		if is_instance_valid(p):
			p.queue_free()
	)


func landing_dust(world: Node, pos: Vector2, color: Color = Color(0.84, 0.90, 0.98, 0.72), intensity: float = 1.0) -> void:
	var count := clampi(int(round(3.0 * intensity)), 2, 6)
	dust_puff(world, pos + Vector2(-3, 0), color, Vector2(-1.0, -0.25), count, 0.85 * intensity, 28.0)
	dust_puff(world, pos + Vector2(3, 0), color, Vector2(1.0, -0.25), count, 0.85 * intensity, 28.0)


func _circle_points(r: float, steps: int = 16) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(steps):
		var a := TAU * float(i) / steps
		pts.append(Vector2(cos(a), sin(a)) * r)
	return pts


func play_enemy_death(enemy: Node2D) -> void:
	if not is_instance_valid(enemy):
		return
	AudioManager.play_sfx("enemy_death", 0.08)
	if enemy.is_in_group("Enemies"):
		enemy.remove_from_group("Enemies")
	if enemy is CharacterBody2D:
		(enemy as CharacterBody2D).velocity = Vector2.ZERO
	for col in enemy.find_children("*", "CollisionShape2D", true, false):
		(col as CollisionShape2D).set_deferred("disabled", true)
	for hide_name in ["Sprite", "Sprite2D", "AnimatedSprite2D", "weaponEnemy", "enemyWeapon", "burstWeapon"]:
		var n := enemy.get_node_or_null(hide_name) as CanvasItem
		if n:
			n.visible = false

	var world := get_tree().current_scene
	if not world or not is_instance_valid(world):
		return
	var pos := enemy.global_position
	var ename := enemy.name.to_lower()
	var spath := ""
	if enemy.get_script() != null:
		spath = str((enemy.get_script() as Script).resource_path).to_lower()
	var mob_t := str(enemy.get("mob_type")).to_lower() if "mob_type" in enemy else ""

	if "bat" in ename or "bat.gd" in spath or mob_t in ["bee", "dusk_bat", "rat", "demon_imp", "blood_fiend"]:
		# Bats/blood mobs explode in real opaque dark crimson blood droplets + floor splatters (Bees in golden ichor)
		var c_main := Color(0.92, 0.72, 0.16) if mob_t == "bee" else Color(0.68, 0.04, 0.08)
		var c_dark := Color(0.58, 0.42, 0.08) if mob_t == "bee" else Color(0.42, 0.02, 0.05)
		blood_burst(world, pos, c_main, Vector2.UP, 20, true)
		blood_burst(world, pos, c_dark, Vector2.ZERO, 12, true)
	elif mob_t == "crab":
		blood_burst(world, pos, Color(0.86, 0.36, 0.22), Vector2.UP, 18, true)
		blood_burst(world, pos, Color(0.58, 0.20, 0.12), Vector2.ZERO, 10, true)
	elif "slime" in ename or "enemy1.gd" in spath or "leaper" in ename or "voidleaper.gd" in spath or mob_t in ["snail", "spiked_slime"]:
		# Slimes explode in opaque blue/violet/emerald slime droplets + floor puddles
		var is_void := "leaper" in ename or "voidleaper.gd" in spath
		var is_green := mob_t in ["snail", "spiked_slime"]
		var c1 := Color(0.48, 0.16, 0.78) if is_void else (Color(0.24, 0.78, 0.36) if is_green else Color(0.14, 0.44, 0.85))
		var c2 := Color(0.32, 0.08, 0.56) if is_void else (Color(0.14, 0.50, 0.22) if is_green else Color(0.08, 0.28, 0.62))
		blood_burst(world, pos, c1, Vector2.UP, 20, true)
		blood_burst(world, pos, c2, Vector2.ZERO, 12, true)
	elif "golem" in ename or "golem.gd" in spath or "aegis" in ename or "aegisguard.gd" in spath or mob_t == "pebble":
		# Golems & pebbles break down into falling ragdoll rocks with physics
		dust_puff(world, pos, Color(0.62, 0.60, 0.64, 0.85), Vector2.UP, 12, 1.2, 100.0)
		_spawn_golem_rock_ragdoll(world, enemy, pos)
	elif "skull" in ename or "skull.gd" in spath or mob_t == "bone_skull":
		# Skulls shatter into physics bone shards + non-additive bone dust (no white light flash)
		_spawn_skull_bone_shards(world, pos)
		dust_puff(world, pos, Color(0.88, 0.84, 0.74, 0.80), Vector2.UP, 12, 1.1, 115.0)
	else:
		blood_burst(world, pos, Color(0.68, 0.06, 0.10), Vector2.UP, 14, true)


func _add_child_if_valid(world: Variant, child: Node) -> void:
	if is_instance_valid(world) and world is Node and (world as Node).is_inside_tree():
		(world as Node).add_child(child)
	elif is_instance_valid(child):
		child.free()


func _spawn_skull_bone_shards(world: Node, pos: Vector2) -> void:
	var pmat := PhysicsMaterial.new()
	pmat.bounce = 0.36
	pmat.friction = 0.70

	for i in range(5):
		var rb := RigidBody2D.new()
		rb.collision_layer = 0
		rb.collision_mask = 12
		rb.physics_material_override = pmat
		rb.gravity_scale = 0.95
		rb.global_position = pos + Vector2(randf_range(-6.0, 6.0), randf_range(-6.0, 4.0))
		rb.linear_velocity = Vector2(randf_range(-125.0, 125.0), randf_range(-180.0, -60.0))
		rb.angular_velocity = randf_range(-12.0, 12.0)
		rb.z_index = 4

		var col := CollisionShape2D.new()
		var shp := CircleShape2D.new()
		shp.radius = 2.5
		col.shape = shp
		rb.add_child(col)

		var poly := Polygon2D.new()
		poly.color = Color(0.92, 0.88, 0.78, 1.0)
		poly.polygon = PackedVector2Array([
			Vector2(-3.5, -1.5), Vector2(3.5, -1.2), Vector2(2.8, 1.5), Vector2(-2.8, 1.2)
		])
		rb.add_child(poly)

		rb.ready.connect(func() -> void:
			var tw := rb.create_tween()
			tw.tween_interval(1.4)
			tw.tween_property(rb, "modulate:a", 0.0, 0.55)
			tw.tween_callback(rb.queue_free)
		)
		call_deferred("_add_child_if_valid", world, rb)


func _spawn_golem_rock_ragdoll(world: Node, enemy: Node2D, pos: Vector2) -> void:
	var pmat := PhysicsMaterial.new()
	pmat.bounce = 0.34
	pmat.friction = 0.75

	var spr := enemy.get_node_or_null("Sprite2D") as Sprite2D
	if spr == null:
		spr = enemy.get_node_or_null("Sprite") as Sprite2D
	var tex: Texture2D = spr.texture if spr else null
	var fw: int = 32
	var fh: int = 32
	var fx: int = 0
	var fy: int = 0
	if spr and tex:
		fw = maxi(8, tex.get_width() / maxi(1, int(spr.hframes)))
		fh = maxi(8, tex.get_height() / maxi(1, int(spr.vframes)))
		fx = (int(spr.frame) % maxi(1, int(spr.hframes))) * fw
		fy = (int(spr.frame) / maxi(1, int(spr.hframes))) * fh

	var rock_count := 7
	for i in range(rock_count):
		var rb := RigidBody2D.new()
		rb.collision_layer = 0
		rb.collision_mask = 12 # WorldSolid (4) + OneWayPlatforms (8)
		rb.physics_material_override = pmat
		rb.gravity_scale = 0.95
		rb.mass = 1.2
		rb.global_position = pos + Vector2(randf_range(-8.0, 8.0), randf_range(-8.0, 6.0))
		rb.linear_velocity = Vector2(randf_range(-135.0, 135.0), randf_range(-195.0, -70.0))
		rb.angular_velocity = randf_range(-11.0, 11.0)
		rb.z_index = 4

		var col := CollisionShape2D.new()
		var shp := CircleShape2D.new()
		var rad := randf_range(3.0, 4.8)
		shp.radius = rad
		col.shape = shp
		rb.add_child(col)

		if tex and i < 4:
			# Slice actual golem sprite fragments for top/bottom/left/right chunks
			var piece := Sprite2D.new()
			piece.texture = tex
			piece.region_enabled = true
			var qx := fx + (fw / 2 if (i % 2 == 1) else 0)
			var qy := fy + (fh / 2 if (i >= 2) else 0)
			piece.region_rect = Rect2(qx + 4, qy + 4, maxi(6, fw / 2 - 6), maxi(6, fh / 2 - 6))
			piece.scale = spr.scale * 0.72
			rb.add_child(piece)
		else:
			# Jagged stone chunk polygon
			var poly := Polygon2D.new()
			var shade := randf_range(0.36, 0.56)
			poly.color = Color(shade, shade * 0.98, shade * 1.06, 1.0)
			poly.polygon = PackedVector2Array([
				Vector2(-rad, -rad * 0.4),
				Vector2(-rad * 0.3, -rad),
				Vector2(rad * 0.85, -rad * 0.6),
				Vector2(rad, rad * 0.5),
				Vector2(-rad * 0.2, rad),
			])
			rb.add_child(poly)

		rb.ready.connect(func() -> void:
			var tw := rb.create_tween()
			tw.tween_interval(1.5)
			tw.tween_property(rb, "modulate:a", 0.0, 0.65)
			tw.tween_callback(rb.queue_free)
		)
		call_deferred("_add_child_if_valid", world, rb)


func play_fx(world: Node, fx_id: String, pos: Vector2, options: Dictionary = {}) -> void:
	if world == null or not is_instance_valid(world) or not FX_DEFS.has(fx_id):
		return
	var def: Dictionary = FX_DEFS[fx_id]
	var tex: Texture2D = _fx_textures.get(fx_id)
	if tex == null:
		tex = load(def["path"]) as Texture2D
		if tex == null:
			return
		_fx_textures[fx_id] = tex

	var spr := Sprite2D.new()
	spr.texture = tex
	spr.hframes = int(def["h"])
	spr.vframes = int(def["v"])
	spr.frame = 0
	spr.global_position = pos
	var scl: float = float(options.get("scale", 1.0))
	spr.scale = Vector2(scl, scl)
	spr.rotation = float(options.get("rotation", 0.0))
	spr.modulate = options.get("color", Color.WHITE)
	spr.z_index = int(options.get("z_index", 8))
	if bool(def["add"]):
		spr.material = _add_mat
	world.add_child(spr)

	var total_frames: int = int(def["frames"])
	var step_dt: float = 1.0 / float(def["fps"])
	var tw := spr.create_tween()
	if bool(options.get("ignore_time_scale", false)):
		tw.set_ignore_time_scale(true)
	for f in range(1, total_frames):
		tw.tween_interval(step_dt)
		tw.tween_callback(func() -> void:
			if is_instance_valid(spr):
				spr.frame = f
		)
	tw.tween_interval(step_dt)
	tw.tween_callback(spr.queue_free)


func lightning_arc(world: Node, from_pos: Vector2, to_pos: Vector2, col: Color = Color(0.45, 0.96, 1.0)) -> void:
	if not world or not is_instance_valid(world):
		return
	var diff := to_pos - from_pos
	var dist := diff.length()
	if dist < 2.0:
		return
	var dir := diff / dist
	var perp := Vector2(-dir.y, dir.x)
	var segs := clampi(int(dist / 16.0), 4, 8)
	var pts := PackedVector2Array()
	pts.append(from_pos)
	for i in range(1, segs):
		var t := float(i) / float(segs)
		var jitter := randf_range(-8.0, 8.0)
		pts.append(from_pos.lerp(to_pos, t) + perp * jitter)
	pts.append(to_pos)

	var holder := Node2D.new()
	holder.top_level = true
	holder.z_index = 12
	world.add_child(holder)

	var glow := Line2D.new()
	glow.width = 4.2
	glow.default_color = Color(col.r, col.g, col.b, 0.55)
	glow.material = _add_mat
	glow.points = pts
	holder.add_child(glow)

	var core := Line2D.new()
	core.width = 1.4
	core.default_color = Color(1.0, 1.0, 1.0, 0.98)
	core.material = _add_mat
	core.points = pts
	holder.add_child(core)

	# 1-2 short forked micro-branches off mid-vertices
	if pts.size() >= 4:
		var bi := randi_range(1, pts.size() - 3)
		var b_start: Vector2 = pts[bi]
		var b_dir := (dir + perp * randf_range(-0.9, 0.9)).normalized()
		var branch := Line2D.new()
		branch.width = 1.1
		branch.default_color = Color(col.r, col.g, col.b, 0.78)
		branch.material = _add_mat
		branch.points = PackedVector2Array([b_start, b_start + b_dir * randf_range(8.0, 14.0)])
		holder.add_child(branch)

	energy_burst(world, to_pos, col, dir, 4)
	AudioManager.play_sfx("lightning", 0.08)
	var tw := holder.create_tween()
	tw.tween_property(holder, "modulate:a", 0.0, 0.16)
	tw.tween_callback(holder.queue_free)


func _exit_tree() -> void:
	for n in _dmg_pool:
		if is_instance_valid(n):
			n.free()
	_dmg_pool.clear()
	_decals.clear()
	_flashes.clear()
	_pops.clear()
	_fx_textures.clear()
