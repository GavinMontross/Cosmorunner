extends Sprite2D
## Procedural multi-part animated sci-fi weapon controller:
## Builds 4 distinct weapon rigs ("pulse_rifle", "scatter_cannon", "rail_lance", "plasma_smg")
## with spring-damped recoil, moving slides/pump/magnetic rails/alternating twin barrels,
## dynamic heat & charge glow, crisp geometric muzzle flashes, and upright plasma casings.

@onready var cooltime: float = GlobalScript.fire_rate
@onready var bullet := preload("res://Scenes/PlayerStuff/bullet.tscn")

var _rig: Node2D
var _slide_node: Node2D
var _upper_rail: Node2D
var _lower_rail: Node2D
var _barrel_top: Node2D
var _barrel_bot: Node2D
var _core_node: CanvasItem
var _chamber_glow: CanvasItem
var _charge_ready_flash: float = 0.0
var _was_cooling: bool = false

var _weapon_id: String = "pulse_rifle"
var _accent_col: Color = Color(0.38, 0.96, 1.0)
var _trim_col: Color = Color(1.0, 0.64, 0.24)
var _flash_light: PointLight2D
var _flash_tween: Tween
var _equip_tween: Tween

# Spring-damped kinematic state
var _recoil_x: float = 0.0
var _recoil_vx: float = 0.0
var _recoil_rot: float = 0.0
var _recoil_vrot: float = 0.0
var _slide_x: float = 0.0
var _rail_spread: float = 0.0
var _barrel_top_x: float = 0.0
var _barrel_bot_x: float = 0.0
var _barrel_toggle: int = 0
var _pump_phase: float = -1.0
var _heat: float = 0.0
var _bob_t: float = 0.0


func _ready() -> void:
	# Hide static single-frame texture; render procedural animated GunRig instead
	texture = null
	offset = Vector2.ZERO
	self_modulate = Color.WHITE
	modulate = Color.WHITE

	_rig = Node2D.new()
	_rig.name = "GunRig"
	add_child(_rig)

	if has_node("FiringCooldown"):
		$FiringCooldown.wait_time = cooltime

	_flash_light = PointLight2D.new()
	_flash_light.color = Color(0.55, 0.92, 1.0, 1.0)
	_flash_light.energy = 0.0
	_flash_light.texture_scale = 0.62
	_flash_light.range_layer_min = 0
	_flash_light.blend_mode = Light2D.BLEND_MODE_ADD
	_flash_light.texture = Juice.get_glow_tex()
	if has_node("muzzle"):
		$muzzle.add_child(_flash_light)

	if not GlobalScript.weapon_changed.is_connected(_on_weapon_changed):
		GlobalScript.weapon_changed.connect(_on_weapon_changed)
	if not GlobalScript.cosmetic_changed.is_connected(_on_cosmetic_changed):
		GlobalScript.cosmetic_changed.connect(_on_cosmetic_changed)

	refresh_visuals(false)


func _exit_tree() -> void:
	if GlobalScript.weapon_changed.is_connected(_on_weapon_changed):
		GlobalScript.weapon_changed.disconnect(_on_weapon_changed)
	if GlobalScript.cosmetic_changed.is_connected(_on_cosmetic_changed):
		GlobalScript.cosmetic_changed.disconnect(_on_cosmetic_changed)


func _on_weapon_changed(_wid: String) -> void:
	refresh_visuals(true)


func _on_cosmetic_changed(_cid: String) -> void:
	refresh_visuals(false)


func refresh_visuals(play_pop: bool = true) -> void:
	if not is_instance_valid(_rig):
		return
	for ch in _rig.get_children():
		_rig.remove_child(ch)
		ch.queue_free()

	_slide_node = null
	_upper_rail = null
	_lower_rail = null
	_barrel_top = null
	_barrel_bot = null
	_core_node = null
	_chamber_glow = null
	_pump_phase = -1.0
	_slide_x = 0.0
	_rail_spread = 0.0
	_barrel_top_x = 0.0
	_barrel_bot_x = 0.0
	_heat = 0.0
	_charge_ready_flash = 0.0

	_weapon_id = GlobalScript.equipped_weapon
	var wdef := GlobalScript.get_weapon_def()
	_accent_col = wdef.get("color", Color(0.38, 0.96, 1.0))
	var cdef: Dictionary = GlobalScript.COSMETIC_DEFS.get(GlobalScript.equipped_cosmetic, GlobalScript.COSMETIC_DEFS["eva_standard"])
	_trim_col = cdef.get("trim", Color(1.0, 0.64, 0.24))

	match _weapon_id:
		"scatter_cannon":
			_build_scatter_cannon()
			if has_node("muzzle"):
				$muzzle.position = Vector2(18.0, -0.5)
		"rail_lance":
			_build_rail_lance()
			if has_node("muzzle"):
				$muzzle.position = Vector2(24.0, -0.5)
		"plasma_smg":
			_build_plasma_smg()
			if has_node("muzzle"):
				$muzzle.position = Vector2(16.0, -0.5)
		_:
			_build_pulse_rifle()
			if has_node("muzzle"):
				$muzzle.position = Vector2(19.0, -0.5)

	if _flash_light:
		_flash_light.color = _accent_col

	if play_pop:
		if _equip_tween and _equip_tween.is_valid():
			_equip_tween.kill()
		var start_sc := Vector2(0.72, -1.22 if flip_v else 1.22)
		var end_sc := Vector2(1.0, -1.0 if flip_v else 1.0)
		_rig.scale = start_sc
		_equip_tween = create_tween().set_parallel(true)
		_equip_tween.tween_property(_rig, "scale", end_sc, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		var wv := get_node_or_null("WeaponRelicVisuals") as Node2D
		if wv:
			wv.scale = start_sc
			_equip_tween.tween_property(wv, "scale", end_sc, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _poly(parent: Node, pts: PackedVector2Array, col: Color, z: int = 0, additive: bool = false) -> Polygon2D:
	var p := Polygon2D.new()
	p.polygon = pts
	p.color = col
	p.z_index = z
	if additive:
		p.material = Juice.get_add_mat()
	parent.add_child(p)
	return p


func _build_pulse_rifle() -> void:
	var dark := Color(0.08, 0.10, 0.15)
	var steel := Color(0.24, 0.30, 0.40)
	var highlight := Color(0.46, 0.56, 0.68)

	# Ergonomic angled grip + lower receiver + trim accent
	_poly(_rig, PackedVector2Array([Vector2(3, 1.5), Vector2(6.5, 1.5), Vector2(5.2, 5.2), Vector2(2.6, 4.8)]), dark, 0)
	_poly(_rig, PackedVector2Array([Vector2(1.5, -1.0), Vector2(14.5, -1.0), Vector2(14.0, 2.2), Vector2(2.0, 2.2)]), dark, 0)
	_poly(_rig, PackedVector2Array([Vector2(2.0, -0.4), Vector2(13.8, -0.4), Vector2(13.5, 1.4), Vector2(2.5, 1.4)]), steel, 1)
	_poly(_rig, PackedVector2Array([Vector2(3.5, 0.8), Vector2(7.0, 0.8), Vector2(7.0, 1.6), Vector2(3.5, 1.6)]), _trim_col, 2)
	# Chamber glow revealed when upper slide kicks back
	_chamber_glow = _poly(_rig, PackedVector2Array([Vector2(4.0, -2.0), Vector2(10.5, -2.0), Vector2(10.5, -0.3), Vector2(4.0, -0.3)]), Color(0.85, 1.0, 1.0, 0.25), 1, true)

	# Moving upper plasma shroud / barrel slide
	_slide_node = Node2D.new()
	_rig.add_child(_slide_node)
	_poly(_slide_node, PackedVector2Array([Vector2(2.0, -3.2), Vector2(16.0, -3.2), Vector2(18.5, -1.8), Vector2(18.5, -0.1), Vector2(15.0, 0.2), Vector2(2.0, -0.2)]), dark, 2)
	_poly(_slide_node, PackedVector2Array([Vector2(2.8, -2.7), Vector2(15.5, -2.7), Vector2(17.2, -1.8), Vector2(2.8, -1.8)]), highlight, 3)
	_poly(_slide_node, PackedVector2Array([Vector2(14.2, -1.8), Vector2(18.8, -1.4), Vector2(18.8, 0.1), Vector2(14.2, 0.1)]), steel, 3)
	# Glowing plasma rail
	_core_node = _poly(_slide_node, PackedVector2Array([Vector2(5.5, -1.6), Vector2(16.8, -1.6), Vector2(17.2, -0.5), Vector2(5.5, -0.5)]), _accent_col, 4, true)


func _build_scatter_cannon() -> void:
	var dark := Color(0.10, 0.10, 0.14)
	var hull := Color(0.30, 0.28, 0.30)
	var highlight := Color(0.56, 0.50, 0.46)

	# Heavy stock & grip + armored wide-bore receiver
	_poly(_rig, PackedVector2Array([Vector2(-1.5, -1.0), Vector2(3.5, -1.4), Vector2(3.5, 2.2), Vector2(-1.8, 3.0)]), dark, 0)
	_poly(_rig, PackedVector2Array([Vector2(3.5, 1.8), Vector2(6.8, 1.8), Vector2(5.6, 5.5), Vector2(3.0, 5.0)]), dark, 0)
	_poly(_rig, PackedVector2Array([Vector2(2.2, -3.6), Vector2(17.4, -3.6), Vector2(17.8, 1.2), Vector2(2.2, 2.0)]), dark, 1)
	_poly(_rig, PackedVector2Array([Vector2(3.0, -3.0), Vector2(16.6, -3.0), Vector2(16.6, -1.5), Vector2(3.0, -1.5)]), highlight, 2)
	_poly(_rig, PackedVector2Array([Vector2(3.0, -1.2), Vector2(16.8, -1.2), Vector2(16.8, 0.8), Vector2(3.0, 0.8)]), hull, 2)
	_poly(_rig, PackedVector2Array([Vector2(15.2, -3.4), Vector2(18.0, -3.2), Vector2(18.0, 0.9), Vector2(15.2, 1.1)]), Color(0.18, 0.18, 0.22), 3)
	# Wide twin orange plasma vents
	_core_node = _poly(_rig, PackedVector2Array([Vector2(10.0, -2.1), Vector2(15.0, -2.1), Vector2(15.0, -0.7), Vector2(10.0, -0.7)]), _accent_col, 4, true)
	_chamber_glow = _poly(_rig, PackedVector2Array([Vector2(4.2, -1.8), Vector2(8.8, -1.8), Vector2(8.8, -0.4), Vector2(4.2, -0.4)]), Color(1.0, 0.82, 0.38, 0.35), 4, true)

	# Animated pump-action forend
	_slide_node = Node2D.new()
	_rig.add_child(_slide_node)
	_poly(_slide_node, PackedVector2Array([Vector2(7.5, 0.6), Vector2(14.5, 0.6), Vector2(14.5, 3.2), Vector2(7.5, 3.2)]), dark, 3)
	_poly(_slide_node, PackedVector2Array([Vector2(8.2, 1.1), Vector2(13.8, 1.1), Vector2(13.8, 2.6), Vector2(8.2, 2.6)]), _trim_col.lerp(highlight, 0.55), 4)
	_poly(_slide_node, PackedVector2Array([Vector2(9.4, 1.1), Vector2(10.0, 1.1), Vector2(10.0, 2.6), Vector2(9.4, 2.6)]), dark, 5)
	_poly(_slide_node, PackedVector2Array([Vector2(11.6, 1.1), Vector2(12.2, 1.1), Vector2(12.2, 2.6), Vector2(11.6, 2.6)]), dark, 5)


func _build_rail_lance() -> void:
	var dark := Color(0.08, 0.08, 0.14)
	var titanium := Color(0.32, 0.30, 0.46)
	var rim := Color(0.62, 0.56, 0.80)

	# Precision chassis + grip + rear capacitor pack
	_poly(_rig, PackedVector2Array([Vector2(2.8, 1.5), Vector2(6.0, 1.5), Vector2(4.8, 5.2), Vector2(2.4, 4.8)]), dark, 0)
	_poly(_rig, PackedVector2Array([Vector2(0.0, -2.6), Vector2(10.5, -2.6), Vector2(10.5, 2.2), Vector2(0.0, 1.8)]), dark, 0)
	_poly(_rig, PackedVector2Array([Vector2(0.8, -1.9), Vector2(9.6, -1.9), Vector2(9.6, 1.3), Vector2(0.8, 1.1)]), titanium, 1)
	_poly(_rig, PackedVector2Array([Vector2(1.4, -0.6), Vector2(4.4, -0.6), Vector2(4.4, 0.6), Vector2(1.4, 0.6)]), _trim_col, 2)

	# Suspended electric-violet plasma core beam (charges between rails!)
	_core_node = _poly(_rig, PackedVector2Array([Vector2(8.5, -1.0), Vector2(22.2, -0.7), Vector2(22.2, 0.2), Vector2(8.5, 0.5)]), _accent_col, 2, true)
	_chamber_glow = _poly(_rig, PackedVector2Array([Vector2(5.2, -1.3), Vector2(9.2, -1.3), Vector2(9.2, 0.7), Vector2(5.2, 0.7)]), Color(0.95, 0.86, 1.0, 0.45), 3, true)

	# Upper magnetic accelerator rail (flares UP on shot)
	_upper_rail = Node2D.new()
	_rig.add_child(_upper_rail)
	_poly(_upper_rail, PackedVector2Array([Vector2(7.0, -3.2), Vector2(23.5, -2.2), Vector2(22.5, -0.9), Vector2(7.0, -1.1)]), dark, 3)
	_poly(_upper_rail, PackedVector2Array([Vector2(7.8, -2.7), Vector2(22.4, -1.9), Vector2(22.0, -1.3), Vector2(7.8, -1.6)]), rim, 4)

	# Lower magnetic accelerator rail (flares DOWN on shot)
	_lower_rail = Node2D.new()
	_rig.add_child(_lower_rail)
	_poly(_lower_rail, PackedVector2Array([Vector2(7.0, 0.6), Vector2(22.5, 0.4), Vector2(23.5, 1.7), Vector2(7.0, 2.7)]), dark, 3)
	_poly(_lower_rail, PackedVector2Array([Vector2(7.8, 1.0), Vector2(21.8, 0.8), Vector2(22.4, 1.4), Vector2(7.8, 2.1)]), rim, 4)


func _build_plasma_smg() -> void:
	var dark := Color(0.07, 0.12, 0.11)
	var hull := Color(0.20, 0.34, 0.30)
	var highlight := Color(0.42, 0.66, 0.56)

	# Compact tactical body + forward battery mag + grip
	_poly(_rig, PackedVector2Array([Vector2(2.6, 1.6), Vector2(5.6, 1.6), Vector2(4.6, 5.0), Vector2(2.2, 4.7)]), dark, 0)
	_poly(_rig, PackedVector2Array([Vector2(8.0, 1.4), Vector2(10.8, 1.4), Vector2(10.2, 4.8), Vector2(7.6, 4.6)]), dark, 0)
	_poly(_rig, PackedVector2Array([Vector2(8.4, 2.2), Vector2(10.0, 2.2), Vector2(9.7, 4.1), Vector2(8.2, 4.0)]), _accent_col, 2, true)
	_poly(_rig, PackedVector2Array([Vector2(1.8, -3.0), Vector2(12.2, -3.0), Vector2(12.2, 1.8), Vector2(1.8, 1.8)]), dark, 1)
	_poly(_rig, PackedVector2Array([Vector2(2.5, -2.4), Vector2(11.4, -2.4), Vector2(11.4, 0.9), Vector2(2.5, 0.9)]), hull, 2)
	_poly(_rig, PackedVector2Array([Vector2(2.8, -2.4), Vector2(11.2, -2.4), Vector2(11.2, -1.6), Vector2(2.8, -1.6)]), highlight, 3)
	_core_node = _poly(_rig, PackedVector2Array([Vector2(4.0, -1.2), Vector2(10.4, -1.2), Vector2(10.4, -0.1), Vector2(4.0, -0.1)]), _accent_col, 3, true)
	_chamber_glow = _poly(_rig, PackedVector2Array([Vector2(10.2, -2.0), Vector2(12.6, -2.0), Vector2(12.6, 1.0), Vector2(10.2, 1.0)]), Color(0.85, 1.0, 0.92, 0.25), 2, true)

	# Twin alternating reciprocating barrels
	_barrel_top = Node2D.new()
	_rig.add_child(_barrel_top)
	_poly(_barrel_top, PackedVector2Array([Vector2(11.5, -2.5), Vector2(16.0, -2.3), Vector2(16.0, -0.8), Vector2(11.5, -0.8)]), dark, 2)
	_poly(_barrel_top, PackedVector2Array([Vector2(12.0, -2.1), Vector2(15.6, -1.9), Vector2(15.6, -1.2), Vector2(12.0, -1.2)]), highlight, 3)

	_barrel_bot = Node2D.new()
	_rig.add_child(_barrel_bot)
	_poly(_barrel_bot, PackedVector2Array([Vector2(11.5, -0.4), Vector2(16.0, -0.4), Vector2(16.0, 1.1), Vector2(11.5, 1.3)]), dark, 2)
	_poly(_barrel_bot, PackedVector2Array([Vector2(12.0, -0.1), Vector2(15.6, -0.1), Vector2(15.6, 0.7), Vector2(12.0, 0.8)]), _trim_col.lerp(highlight, 0.45), 3)


func _process(delta: float) -> void:
	var owner_plr := get_parent()
	if not (get_tree().paused or GlobalScript.modal_ui_open or SceneTransition.is_transitioning):
		if not (owner_plr and "_is_dead" in owner_plr and owner_plr._is_dead):
			look_at(get_global_mouse_position())
			if Input.is_action_pressed("fire") and has_node("FiringCooldown") and $FiringCooldown.is_stopped():
				var wdef := GlobalScript.get_weapon_def()
				shoot()
				AudioManager.play_sfx("gun", 0.05, 0.0, float(wdef.get("pitch", 1.0)))
	cooltime = GlobalScript.get_effective_fire_rate()
	if has_node("FiringCooldown"):
		$FiringCooldown.wait_time = cooltime
	_animate_rig(delta, owner_plr)


func _animate_rig(delta: float, owner_plr: Node) -> void:
	if not is_instance_valid(_rig):
		return
	var dt := minf(delta, 0.05)

	# Critically-damped spring recoil recovery (snappy kick, zero jitter at any fire rate!)
	var k_x := 280.0
	var d_x := 26.0
	_recoil_vx += (-k_x * _recoil_x - d_x * _recoil_vx) * dt
	_recoil_x += _recoil_vx * dt

	var k_r := 260.0
	var d_r := 22.0
	_recoil_vrot += (-k_r * _recoil_rot - d_r * _recoil_vrot) * dt
	_recoil_rot += _recoil_vrot * dt

	_heat = maxf(0.0, _heat - dt * 4.8)
	_rail_spread = move_toward(_rail_spread, 0.0, dt * 8.5)
	_barrel_top_x = move_toward(_barrel_top_x, 0.0, dt * 26.0)
	_barrel_bot_x = move_toward(_barrel_bot_x, 0.0, dt * 26.0)

	# Scattergun 2-beat mechanical pump cycle vs spring slide return
	if _weapon_id == "scatter_cannon" and _pump_phase >= 0.0:
		var dur := maxf(0.18, cooltime * 0.72)
		_pump_phase += dt / dur
		if _pump_phase >= 1.0:
			_pump_phase = -1.0
			_slide_x = 0.0
		elif _pump_phase < 0.28:
			_slide_x = 0.0
		elif _pump_phase < 0.62:
			_slide_x = -3.4 * ((_pump_phase - 0.28) / 0.34)
		else:
			_slide_x = -3.4 * (1.0 - (_pump_phase - 0.62) / 0.38)
	else:
		_slide_x = move_toward(_slide_x, 0.0, dt * 24.0)

	# Alive idle breathing + subtle run sway
	var spd_ratio := 0.0
	if owner_plr and "velocity" in owner_plr:
		spd_ratio = clampf(absf(owner_plr.velocity.x) / 170.0, 0.0, 1.0)
	_bob_t += dt * lerpf(3.0, 14.0, spd_ratio)
	var bob_y := sin(_bob_t) * lerpf(0.38, 0.80, spd_ratio)

	var sy := -1.0 if flip_v else 1.0
	_rig.position = Vector2(_recoil_x, bob_y)
	_rig.rotation = _recoil_rot * sy
	if not (_equip_tween and _equip_tween.is_valid() and _equip_tween.is_running()):
		_rig.scale = Vector2(1.0, sy)

	if is_instance_valid(_slide_node):
		_slide_node.position = Vector2(_slide_x, 0.0)
	if is_instance_valid(_upper_rail):
		_upper_rail.position = Vector2(_slide_x * 0.4, -_rail_spread)
	if is_instance_valid(_lower_rail):
		_lower_rail.position = Vector2(_slide_x * 0.4, _rail_spread)
	if is_instance_valid(_barrel_top):
		_barrel_top.position = Vector2(_barrel_top_x, 0.0)
	if is_instance_valid(_barrel_bot):
		_barrel_bot.position = Vector2(_barrel_bot_x, 0.0)

	# Dynamic plasma core & Rail-Lance charge indicator
	var is_cooling: bool = has_node("FiringCooldown") and not $FiringCooldown.is_stopped()
	if _was_cooling and not is_cooling and _weapon_id == "rail_lance":
		_charge_ready_flash = 0.20
	_was_cooling = is_cooling
	_charge_ready_flash = maxf(0.0, _charge_ready_flash - dt)

	if is_instance_valid(_core_node):
		if _weapon_id == "rail_lance" and is_cooling and $FiringCooldown.wait_time > 0.01:
			var charge_k := clampf(1.0 - $FiringCooldown.time_left / $FiringCooldown.wait_time, 0.0, 1.0)
			_core_node.modulate = Color(_accent_col.r * 0.45, _accent_col.g * 0.45, _accent_col.b * 0.45, 0.45).lerp(Color(1.0, 0.96, 1.0, 1.0), charge_k)
		else:
			var boost := clampf(_heat + _charge_ready_flash * 4.0, 0.0, 1.0)
			_core_node.modulate = Color.WHITE.lerp(Color(1.5, 1.5, 1.5, 1.0), boost * 0.65)
	if is_instance_valid(_chamber_glow):
		_chamber_glow.modulate.a = clampf(0.20 + _heat * 0.85, 0.0, 1.0)

	# Keep WeaponRelicVisuals locked tightly to the animated GunRig!
	var wv := get_node_or_null("WeaponRelicVisuals") as Node2D
	if wv:
		wv.position = _rig.position
		wv.rotation = _rig.rotation
		wv.scale = _rig.scale


func shoot() -> void:
	var muzzle_pos: Vector2 = $muzzle.global_position
	var aim_dir := Vector2.RIGHT.rotated(global_rotation)
	var spawn_pos: Vector2 = muzzle_pos
	var space := get_world_2d().direct_space_state
	if space:
		var wall_q := PhysicsRayQueryParameters2D.create(global_position, muzzle_pos, 4)
		wall_q.collide_with_areas = false
		wall_q.collide_with_bodies = true
		wall_q.hit_from_inside = true
		var whit := space.intersect_ray(wall_q)
		if not whit.is_empty():
			spawn_pos = Vector2(whit["position"]) - aim_dir * 2.0
		else:
			var hb_q := PhysicsRayQueryParameters2D.create(global_position, muzzle_pos, 2)
			hb_q.collide_with_areas = true
			hb_q.collide_with_bodies = false
			hb_q.hit_from_inside = true
			var hhit := space.intersect_ray(hb_q)
			if not hhit.is_empty() and hhit["collider"] is HitboxComponent and hhit["collider"].name != "PlayerHitboxComponent":
				spawn_pos = global_position

	var wdef := GlobalScript.get_weapon_def()
	var cdef: Dictionary = GlobalScript.COSMETIC_DEFS.get(GlobalScript.equipped_cosmetic, GlobalScript.COSMETIC_DEFS["eva_standard"])
	var w_col: Color = wdef.get("color", Color.WHITE)
	var b_tint: Color = cdef.get("bullet", Color.WHITE).lerp(w_col, 0.55)

	var world := get_tree().current_scene
	var target_parent: Node = world if world else get_parent()

	var base_dmg: int = maxi(1, int(round(float(GlobalScript.attack_damage) * float(wdef.get("dmg_mult", 1.0)))))
	var b_speed: float = float(wdef.get("speed", 520.0))
	var b_pierce: int = int(wdef.get("pierce", 0))
	var pellets: int = int(wdef.get("pellets", 1))
	var spread_deg: float = float(wdef.get("spread_deg", 0.0))

	for i in range(pellets):
		var offset_ang := 0.0
		if pellets > 1:
			var t := float(i) / float(pellets - 1) - 0.5
			offset_ang = deg_to_rad(t * spread_deg + randf_range(-2.0, 2.0))
		elif spread_deg > 0.0:
			offset_ang = deg_to_rad(randf_range(-spread_deg, spread_deg))

		var b := bullet.instantiate()
		b.rotation = global_rotation + offset_ang
		b.global_position = spawn_pos
		b.speed = b_speed
		b.attackDamage = base_dmg
		b.bonus_pierce = b_pierce
		if b_pierce >= 2:
			b.scale = Vector2(1.25, 1.15)
		b.modulate = b_tint
		target_parent.add_child(b)

	var spread_stacks: int = GlobalScript.get_relic("spread_shot")
	if spread_stacks > 0:
		var pairs: int = 1 + (spread_stacks - 1) / 2
		var extra_dmg: int = maxi(1, int(round(float(base_dmg) * 0.55)))
		for p_idx in range(1, pairs + 1):
			var ang: float = deg_to_rad(10.0 * float(p_idx))
			for sign_v in [-1.0, 1.0]:
				var sb = bullet.instantiate()
				sb.rotation = global_rotation + ang * sign_v
				sb.global_position = spawn_pos
				sb.speed = b_speed
				sb.scale = Vector2(0.88, 0.88)
				sb.attackDamage = extra_dmg
				sb.bonus_pierce = b_pierce
				sb.modulate = b_tint
				target_parent.add_child(sb)
		if spread_stacks % 2 == 0:
			var extra_b = bullet.instantiate()
			extra_b.rotation = global_rotation + deg_to_rad(randf_range(-6.0, 6.0))
			extra_b.global_position = spawn_pos
			extra_b.speed = b_speed
			extra_b.scale = Vector2(0.88, 0.88)
			extra_b.attackDamage = extra_dmg
			extra_b.bonus_pierce = b_pierce
			extra_b.modulate = b_tint
			target_parent.add_child(extra_b)

	# Swarm Matrix Synergy (spread_shot + homing): fire +1 extra micro-seeker bolt
	if GlobalScript.has_synergy("swarm_matrix"):
		var m := bullet.instantiate()
		m.rotation = global_rotation + deg_to_rad(randf_range(-16.0, 16.0))
		m.global_position = spawn_pos
		m.speed = b_speed * 0.92
		m.scale = Vector2(0.82, 0.82)
		m.attackDamage = maxi(1, int(round(float(base_dmg) * 0.50)))
		m.bonus_pierce = b_pierce
		m.modulate = Color(1.0, 0.68, 0.35)
		target_parent.add_child(m)

	_trigger_recoil_kick()
	_spawn_muzzle_flash(spawn_pos, aim_dir)
	_eject_plasma_casing(aim_dir)

	var kick_amt := 2.6 if _weapon_id in ["scatter_cannon", "rail_lance"] else 1.4
	Juice.kick(-aim_dir, kick_amt)
	Juice.shake(0.11 if kick_amt > 2.0 else 0.06)
	$FiringCooldown.wait_time = GlobalScript.get_effective_fire_rate()
	$FiringCooldown.start()


func _trigger_recoil_kick() -> void:
	_heat = 1.0
	match _weapon_id:
		"scatter_cannon":
			_recoil_x = -4.6
			_recoil_vx = -14.0
			_recoil_rot = -0.26
			_recoil_vrot = -0.5
			_pump_phase = 0.0
		"rail_lance":
			_recoil_x = -4.4
			_recoil_vx = -12.0
			_recoil_rot = -0.20
			_recoil_vrot = -0.4
			_slide_x = -2.8
			_rail_spread = 1.9
		"plasma_smg":
			_recoil_x = -2.1
			_recoil_vx = -7.0
			_recoil_rot = -0.09
			_recoil_vrot = -0.2
			_barrel_toggle = 1 - _barrel_toggle
			if _barrel_toggle == 0:
				_barrel_top_x = -2.8
			else:
				_barrel_bot_x = -2.8
		_:
			_recoil_x = -3.0
			_recoil_vx = -9.0
			_recoil_rot = -0.14
			_recoil_vrot = -0.3
			_slide_x = -3.0


func _spawn_muzzle_flash(muzzle_pos: Vector2, aim_dir: Vector2) -> void:
	if _flash_tween and _flash_tween.is_valid():
		_flash_tween.kill()

	_flash_tween = create_tween()
	if _flash_light:
		_flash_light.color = _accent_col
		_flash_light.energy = 0.65
		_flash_tween.tween_property(_flash_light, "energy", 0.0, 0.055)

	var world := get_tree().current_scene
	if not world:
		return

	var base_ang := aim_dir.angle()
	var flash_root := Node2D.new()
	flash_root.top_level = true
	flash_root.z_index = 10
	flash_root.global_position = muzzle_pos + aim_dir * 1.5
	flash_root.rotation = base_ang
	world.add_child(flash_root)

	# Weapon-colored precision lance cone
	var lance_pts: PackedVector2Array
	if _weapon_id == "rail_lance":
		lance_pts = PackedVector2Array([Vector2(0, -1.2), Vector2(14.0, 0), Vector2(0, 1.2)])
	elif _weapon_id == "scatter_cannon":
		lance_pts = PackedVector2Array([Vector2(0, -3.2), Vector2(8.5, -5.8), Vector2(11.0, 0), Vector2(8.5, 5.8), Vector2(0, 3.2)])
	elif _weapon_id == "plasma_smg":
		lance_pts = PackedVector2Array([Vector2(0, -1.4), Vector2(7.0, -2.0), Vector2(9.2, 0), Vector2(7.0, 2.0), Vector2(0, 1.4)])
	else:
		lance_pts = PackedVector2Array([Vector2(0, -1.8), Vector2(8.0, -3.0), Vector2(11.5, 0), Vector2(8.0, 3.0), Vector2(0, 1.8)])
	_poly(flash_root, lance_pts, Color(_accent_col.r, _accent_col.g, _accent_col.b, 0.95), 0, true)

	# Crisp white-hot 4-point star core
	var star := _poly(flash_root, PackedVector2Array([
		Vector2(0, -4.2), Vector2(1.2, -1.2), Vector2(6.5, 0), Vector2(1.2, 1.2),
		Vector2(0, 4.2), Vector2(-1.2, 1.2), Vector2(-2.2, 0), Vector2(-1.2, -1.2),
	]), Color(1.0, 1.0, 1.0, 0.98), 1, true)
	star.rotation = randf_range(-0.18, 0.18)

	var ftw := flash_root.create_tween()
	ftw.set_parallel(true)
	ftw.tween_property(flash_root, "scale", Vector2(1.32, 0.36), 0.055)
	ftw.tween_property(flash_root, "modulate:a", 0.0, 0.055)
	ftw.chain().tween_callback(flash_root.queue_free)

	# Subtle crisp muzzle ring
	var r_sz := 13.0 if _weapon_id in ["scatter_cannon", "rail_lance"] else 8.0
	Juice.ring(world, muzzle_pos + aim_dir * 2.0, Color(_accent_col.r, _accent_col.g, _accent_col.b, 0.72), r_sz, 0.09, 1.3)


func _eject_plasma_casing(aim_dir: Vector2) -> void:
	var world := get_tree().current_scene
	if not world:
		return
	var casing := Polygon2D.new()
	casing.top_level = true
	casing.z_index = 7
	casing.polygon = PackedVector2Array([Vector2(-1.5, -0.7), Vector2(1.5, -0.7), Vector2(1.5, 0.7), Vector2(-1.5, 0.7)])
	casing.color = _accent_col.lerp(Color.WHITE, 0.55)
	casing.material = Juice.get_add_mat()
	casing.global_position = global_position + aim_dir * 6.0
	world.add_child(casing)

	# Flip-aware upward ejection vector so spent cell ALWAYS arcs UP out of top breech!
	var up_dir := Vector2(-aim_dir.y, aim_dir.x)
	if up_dir.y > 0.0:
		up_dir = -up_dir
	var vel := up_dir * randf_range(52.0, 78.0) - aim_dir * randf_range(22.0, 42.0)
	var peak := casing.global_position + vel * 0.11
	var end_pos := peak + Vector2(-aim_dir.x * 8.0, 26.0)
	var spin := randf_range(9.0, 15.0) * (-1.0 if flip_v else 1.0)

	var ctw := casing.create_tween()
	ctw.tween_property(casing, "global_position", peak, 0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	ctw.parallel().tween_property(casing, "rotation", spin * 0.45, 0.11)
	ctw.tween_property(casing, "global_position", end_pos, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	ctw.parallel().tween_property(casing, "rotation", spin, 0.16)
	ctw.parallel().tween_property(casing, "modulate:a", 0.0, 0.16)
	ctw.tween_callback(casing.queue_free)
