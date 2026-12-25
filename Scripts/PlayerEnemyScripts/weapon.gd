extends Sprite2D
## Procedural multi-part animated sci-fi weapon controller:
## Builds 4 richly shaded silhouettes ("pulse_rifle", "scatter_cannon", "rail_lance", "plasma_smg")
## with spring-damped recoil, moving slides/pump/magnetic rails/alternating twin barrels,
## crackling rail filament, sprint/jump tilt lag, Rail-Lance tracer beams, pump shell ejection,
## and full weapon tradeoff stat wiring.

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
var _rail_arc: Line2D
var _charge_ready_flash: float = 0.0
var _was_cooling: bool = false
var _pump_shell_ejected: bool = false
var _arc_t: float = 0.0

var _weapon_id: String = "pulse_rifle"
var _accent_col: Color = Color(0.42, 0.96, 1.0)
var _trim_col: Color = Color(1.0, 0.64, 0.24)
var _flash_light: PointLight2D
var _flash_tween: Tween
var _equip_tween: Tween

# Spring-damped kinematic state
var _recoil_x: float = 0.0
var _recoil_vx: float = 0.0
var _recoil_rot: float = 0.0
var _recoil_vrot: float = 0.0
var _tilt_rot: float = 0.0
var _slide_x: float = 0.0
var _rail_spread: float = 0.0
var _barrel_top_x: float = 0.0
var _barrel_bot_x: float = 0.0
var _barrel_toggle: int = 0
var _pump_phase: float = -1.0
var _heat: float = 0.0
var _bob_t: float = 0.0


func _ready() -> void:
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
	_flash_light.texture_scale = 0.68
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
	_rail_arc = null
	_pump_phase = -1.0
	_pump_shell_ejected = false
	_slide_x = 0.0
	_rail_spread = 0.0
	_barrel_top_x = 0.0
	_barrel_bot_x = 0.0
	_heat = 0.0
	_charge_ready_flash = 0.0

	_weapon_id = GlobalScript.equipped_weapon
	var wdef := GlobalScript.get_weapon_def()
	_accent_col = wdef.get("color", Color(0.42, 0.96, 1.0))
	var cdef: Dictionary = GlobalScript.COSMETIC_DEFS.get(GlobalScript.equipped_cosmetic, GlobalScript.COSMETIC_DEFS["eva_standard"])
	_trim_col = cdef.get("trim", Color(1.0, 0.64, 0.24))

	match _weapon_id:
		"scatter_cannon":
			_build_scatter_cannon()
			if has_node("muzzle"):
				$muzzle.position = Vector2(20.0, -0.5)
		"rail_lance":
			_build_rail_lance()
			if has_node("muzzle"):
				$muzzle.position = Vector2(26.5, -0.5)
		"plasma_smg":
			_build_plasma_smg()
			if has_node("muzzle"):
				$muzzle.position = Vector2(18.0, -0.5)
		_:
			_build_pulse_rifle()
			if has_node("muzzle"):
				$muzzle.position = Vector2(21.0, -0.5)

	if _flash_light:
		_flash_light.color = _accent_col

	if play_pop:
		if _equip_tween and _equip_tween.is_valid():
			_equip_tween.kill()
		var start_sc := Vector2(0.70, -1.24 if flip_v else 1.24)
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
	var outline := Color(0.05, 0.06, 0.10)
	var mid := Color(0.22, 0.29, 0.40)
	var bevel := Color(0.46, 0.58, 0.74)
	var spec := Color(0.74, 0.86, 0.96)

	# Collapsible stock + ergonomic grip + trigger guard
	_poly(_rig, PackedVector2Array([Vector2(-2.2, -1.4), Vector2(2.4, -1.4), Vector2(2.4, 2.0), Vector2(-1.8, 3.0), Vector2(-2.4, 2.4)]), outline, 0)
	_poly(_rig, PackedVector2Array([Vector2(-1.5, -0.8), Vector2(1.8, -0.8), Vector2(1.8, 1.3), Vector2(-1.2, 2.1)]), mid, 1)
	_poly(_rig, PackedVector2Array([Vector2(3.0, 1.4), Vector2(6.8, 1.4), Vector2(5.4, 5.6), Vector2(2.6, 5.0)]), outline, 0)
	_poly(_rig, PackedVector2Array([Vector2(3.6, 1.9), Vector2(6.0, 1.9), Vector2(4.9, 4.9), Vector2(3.2, 4.5)]), Color(0.14, 0.18, 0.26), 1)
	_poly(_rig, PackedVector2Array([Vector2(6.2, 2.0), Vector2(9.2, 2.0), Vector2(8.8, 3.4), Vector2(5.8, 3.4)]), outline, 0)
	_poly(_rig, PackedVector2Array([Vector2(6.6, 2.0), Vector2(8.5, 2.0), Vector2(8.2, 2.8), Vector2(6.3, 2.8)]), Color(0.08, 0.10, 0.14), 1)

	# Lower receiver + angled mag well + trim
	_poly(_rig, PackedVector2Array([Vector2(1.6, -1.4), Vector2(16.8, -1.4), Vector2(16.4, 2.4), Vector2(1.6, 2.4)]), outline, 0)
	_poly(_rig, PackedVector2Array([Vector2(2.2, -0.8), Vector2(15.8, -0.8), Vector2(15.4, 1.7), Vector2(2.2, 1.7)]), mid, 1)
	_poly(_rig, PackedVector2Array([Vector2(8.8, 1.8), Vector2(11.6, 1.8), Vector2(10.8, 5.2), Vector2(8.2, 4.8)]), outline, 0)
	_poly(_rig, PackedVector2Array([Vector2(9.2, 2.3), Vector2(11.0, 2.3), Vector2(10.4, 4.5), Vector2(8.8, 4.2)]), _accent_col.darkened(0.15), 2, true)
	_poly(_rig, PackedVector2Array([Vector2(3.6, 0.8), Vector2(7.8, 0.8), Vector2(7.8, 1.5), Vector2(3.6, 1.5)]), _trim_col, 2)

	# Chamber glow revealed when slide kicks back
	_chamber_glow = _poly(_rig, PackedVector2Array([Vector2(4.2, -2.1), Vector2(11.6, -2.1), Vector2(11.6, -0.3), Vector2(4.2, -0.3)]), Color(0.85, 1.0, 1.0, 0.25), 1, true)

	# Reciprocating upper plasma shroud + reflex sight + slotted barrel + muzzle brake
	_slide_node = Node2D.new()
	_rig.add_child(_slide_node)
	_poly(_slide_node, PackedVector2Array([Vector2(1.8, -3.5), Vector2(16.6, -3.5), Vector2(19.0, -2.2), Vector2(19.0, 0.2), Vector2(15.4, 0.4), Vector2(1.8, -0.1)]), outline, 2)
	_poly(_slide_node, PackedVector2Array([Vector2(2.5, -3.0), Vector2(16.2, -3.0), Vector2(17.8, -2.1), Vector2(2.5, -2.1)]), bevel, 3)
	_poly(_slide_node, PackedVector2Array([Vector2(3.0, -2.9), Vector2(15.2, -2.9), Vector2(15.6, -2.4), Vector2(3.0, -2.4)]), spec, 4)
	# Compact reflex sight hood + glowing reticle lens
	_poly(_slide_node, PackedVector2Array([Vector2(4.6, -4.9), Vector2(9.2, -4.9), Vector2(9.6, -3.5), Vector2(4.2, -3.5)]), outline, 3)
	_poly(_slide_node, PackedVector2Array([Vector2(5.2, -4.5), Vector2(8.6, -4.5), Vector2(8.6, -3.6), Vector2(5.2, -3.6)]), Color(0.14, 0.20, 0.30), 4)
	_poly(_slide_node, PackedVector2Array([Vector2(7.6, -4.3), Vector2(8.4, -4.3), Vector2(8.4, -3.7), Vector2(7.6, -3.7)]), _accent_col, 5, true)
	# Cooling vent slots + glowing plasma rail
	for vx in [11.2, 12.8, 14.4]:
		_poly(_slide_node, PackedVector2Array([Vector2(vx, -2.6), Vector2(vx + 0.9, -2.6), Vector2(vx + 0.6, -1.7), Vector2(vx - 0.3, -1.7)]), outline, 4)
	_core_node = _poly(_slide_node, PackedVector2Array([Vector2(5.8, -1.7), Vector2(18.0, -1.7), Vector2(18.4, -0.5), Vector2(5.8, -0.5)]), _accent_col, 4, true)
	# Slotted muzzle brake
	_poly(_slide_node, PackedVector2Array([Vector2(17.8, -2.2), Vector2(21.2, -1.8), Vector2(21.2, 0.4), Vector2(17.8, 0.5)]), outline, 2)
	_poly(_slide_node, PackedVector2Array([Vector2(18.4, -1.6), Vector2(20.6, -1.3), Vector2(20.6, -0.2), Vector2(18.4, -0.2)]), bevel, 3)
	_poly(_slide_node, PackedVector2Array([Vector2(19.2, -1.5), Vector2(19.8, -1.5), Vector2(19.8, 0.1), Vector2(19.2, 0.1)]), outline, 4)


func _build_scatter_cannon() -> void:
	var outline := Color(0.06, 0.05, 0.09)
	var hull := Color(0.28, 0.25, 0.28)
	var bevel := Color(0.56, 0.48, 0.42)
	var spec := Color(0.84, 0.72, 0.60)

	# Heavy braced stock + angled grip + wide-bore armored chassis
	_poly(_rig, PackedVector2Array([Vector2(-2.8, -1.6), Vector2(3.6, -2.0), Vector2(3.6, 2.2), Vector2(-2.4, 3.6), Vector2(-3.2, 2.8)]), outline, 0)
	_poly(_rig, PackedVector2Array([Vector2(-2.0, -1.0), Vector2(2.8, -1.2), Vector2(2.8, 1.5), Vector2(-1.8, 2.6)]), hull, 1)
	_poly(_rig, PackedVector2Array([Vector2(-1.8, -1.0), Vector2(2.6, -1.0), Vector2(2.6, -0.3), Vector2(-1.8, -0.3)]), _trim_col.lerp(bevel, 0.5), 2)
	_poly(_rig, PackedVector2Array([Vector2(3.4, 1.6), Vector2(7.0, 1.6), Vector2(5.6, 5.8), Vector2(2.8, 5.2)]), outline, 0)
	_poly(_rig, PackedVector2Array([Vector2(4.0, 2.1), Vector2(6.2, 2.1), Vector2(5.1, 5.0), Vector2(3.4, 4.6)]), Color(0.16, 0.14, 0.18), 1)

	# Over-under wide-bore dual barrels + heavy armored shroud + top heat shield
	_poly(_rig, PackedVector2Array([Vector2(2.2, -4.2), Vector2(18.6, -4.2), Vector2(19.2, 1.6), Vector2(2.2, 2.2)]), outline, 1)
	_poly(_rig, PackedVector2Array([Vector2(3.0, -3.6), Vector2(17.8, -3.6), Vector2(18.2, -1.5), Vector2(3.0, -1.5)]), bevel, 2)
	_poly(_rig, PackedVector2Array([Vector2(3.6, -3.5), Vector2(16.8, -3.5), Vector2(16.8, -2.8), Vector2(3.6, -2.8)]), spec, 3)
	_poly(_rig, PackedVector2Array([Vector2(3.0, -1.1), Vector2(18.0, -1.1), Vector2(18.0, 1.0), Vector2(3.0, 1.2)]), hull, 2)
	# Ribbed top heat-shield slots
	for vx in [5.5, 8.2, 10.9, 13.6]:
		_poly(_rig, PackedVector2Array([Vector2(vx, -3.8), Vector2(vx + 1.3, -3.8), Vector2(vx + 1.0, -2.4), Vector2(vx - 0.3, -2.4)]), outline, 4)

	# Chunky amber/red breaching muzzle shroud + wide plasma vents
	_poly(_rig, PackedVector2Array([Vector2(17.2, -4.0), Vector2(20.4, -3.6), Vector2(20.4, 1.4), Vector2(17.2, 1.6)]), outline, 3)
	_poly(_rig, PackedVector2Array([Vector2(17.8, -3.3), Vector2(19.8, -3.0), Vector2(19.8, -1.6), Vector2(17.8, -1.6)]), _trim_col.lerp(spec, 0.35), 4)
	_poly(_rig, PackedVector2Array([Vector2(17.8, -1.0), Vector2(19.8, -1.0), Vector2(19.8, 0.8), Vector2(17.8, 0.9)]), Color(0.20, 0.19, 0.24), 4)

	_core_node = _poly(_rig, PackedVector2Array([Vector2(10.6, -2.3), Vector2(16.4, -2.3), Vector2(16.4, -0.6), Vector2(10.6, -0.6)]), _accent_col, 4, true)
	_chamber_glow = _poly(_rig, PackedVector2Array([Vector2(4.2, -2.0), Vector2(9.4, -2.0), Vector2(9.4, -0.4), Vector2(4.2, -0.4)]), Color(1.0, 0.78, 0.30, 0.35), 4, true)

	# Chunky ribbed pump-action forend
	_slide_node = Node2D.new()
	_rig.add_child(_slide_node)
	_poly(_slide_node, PackedVector2Array([Vector2(7.6, 0.7), Vector2(15.6, 0.7), Vector2(15.4, 3.8), Vector2(7.8, 3.8)]), outline, 3)
	_poly(_slide_node, PackedVector2Array([Vector2(8.3, 1.2), Vector2(14.9, 1.2), Vector2(14.8, 3.2), Vector2(8.4, 3.2)]), _trim_col.lerp(bevel, 0.52), 4)
	for rx in [9.5, 11.4, 13.3]:
		_poly(_slide_node, PackedVector2Array([Vector2(rx, 1.2), Vector2(rx + 0.7, 1.2), Vector2(rx + 0.7, 3.2), Vector2(rx, 3.2)]), outline, 5)


func _build_rail_lance() -> void:
	var outline := Color(0.05, 0.05, 0.10)
	var titanium := Color(0.30, 0.28, 0.44)
	var bevel := Color(0.60, 0.54, 0.80)
	var spec := Color(0.86, 0.82, 0.98)

	# Rear capacitor stock + precision chassis + grip + long sniper scope
	_poly(_rig, PackedVector2Array([Vector2(-2.6, -2.2), Vector2(11.4, -2.8), Vector2(11.4, 2.5), Vector2(-2.2, 2.6)]), outline, 0)
	_poly(_rig, PackedVector2Array([Vector2(-1.8, -1.5), Vector2(10.6, -2.1), Vector2(10.6, 1.6), Vector2(-1.5, 1.8)]), titanium, 1)
	_poly(_rig, PackedVector2Array([Vector2(-1.0, -1.3), Vector2(10.2, -1.9), Vector2(10.2, -1.0), Vector2(-1.0, -0.5)]), bevel, 2)
	_poly(_rig, PackedVector2Array([Vector2(3.0, 1.8), Vector2(6.2, 1.8), Vector2(4.9, 5.6), Vector2(2.4, 5.1)]), outline, 0)
	_poly(_rig, PackedVector2Array([Vector2(3.6, 2.2), Vector2(5.5, 2.2), Vector2(4.5, 4.9), Vector2(3.0, 4.6)]), Color(0.14, 0.12, 0.22), 1)
	_poly(_rig, PackedVector2Array([Vector2(-0.6, -0.4), Vector2(3.8, -0.4), Vector2(3.8, 0.9), Vector2(-0.6, 0.9)]), _trim_col, 2)

	# Mounted long-range violet sniper scope
	_poly(_rig, PackedVector2Array([Vector2(2.6, -4.8), Vector2(11.8, -5.0), Vector2(12.2, -3.2), Vector2(2.2, -3.0)]), outline, 2)
	_poly(_rig, PackedVector2Array([Vector2(3.2, -4.3), Vector2(11.4, -4.5), Vector2(11.4, -3.6), Vector2(3.2, -3.4)]), bevel, 3)
	_poly(_rig, PackedVector2Array([Vector2(11.4, -4.6), Vector2(12.2, -4.6), Vector2(12.2, -3.4), Vector2(11.4, -3.4)]), _accent_col, 4, true)

	# Suspended electric-violet plasma core beam + crackling electric filament
	_core_node = _poly(_rig, PackedVector2Array([Vector2(8.8, -1.0), Vector2(25.2, -0.6), Vector2(25.2, 0.2), Vector2(8.8, 0.6)]), _accent_col, 2, true)
	_chamber_glow = _poly(_rig, PackedVector2Array([Vector2(5.0, -1.5), Vector2(9.6, -1.5), Vector2(9.6, 0.9), Vector2(5.0, 0.9)]), Color(0.95, 0.86, 1.0, 0.45), 3, true)

	_rail_arc = Line2D.new()
	_rail_arc.width = 1.0
	_rail_arc.default_color = Color(0.96, 0.90, 1.0, 0.92)
	_rail_arc.material = Juice.get_add_mat()
	_rail_arc.z_index = 5
	_rig.add_child(_rail_arc)

	# Upper magnetic accelerator rail (flares UP on shot) + induction coils
	_upper_rail = Node2D.new()
	_rig.add_child(_upper_rail)
	_poly(_upper_rail, PackedVector2Array([Vector2(7.6, -3.5), Vector2(26.6, -2.2), Vector2(25.4, -0.8), Vector2(7.6, -1.2)]), outline, 3)
	_poly(_upper_rail, PackedVector2Array([Vector2(8.4, -3.0), Vector2(25.6, -1.9), Vector2(25.0, -1.2), Vector2(8.4, -1.7)]), bevel, 4)
	_poly(_upper_rail, PackedVector2Array([Vector2(8.8, -2.9), Vector2(24.0, -1.9), Vector2(24.0, -1.5), Vector2(8.8, -2.4)]), spec, 5)
	for cx in [12.0, 16.0, 20.0]:
		_poly(_upper_rail, PackedVector2Array([Vector2(cx, -3.4), Vector2(cx + 1.5, -3.3), Vector2(cx + 1.5, -1.1), Vector2(cx, -1.2)]), _accent_col, 5, true)

	# Lower magnetic accelerator rail (flares DOWN on shot) + induction coils
	_lower_rail = Node2D.new()
	_rig.add_child(_lower_rail)
	_poly(_lower_rail, PackedVector2Array([Vector2(7.6, 0.7), Vector2(25.4, 0.4), Vector2(26.6, 1.9), Vector2(7.6, 3.0)]), outline, 3)
	_poly(_lower_rail, PackedVector2Array([Vector2(8.4, 1.1), Vector2(24.8, 0.8), Vector2(25.5, 1.5), Vector2(8.4, 2.3)]), bevel, 4)
	for cx in [12.0, 16.0, 20.0]:
		_poly(_lower_rail, PackedVector2Array([Vector2(cx, 0.7), Vector2(cx + 1.5, 0.7), Vector2(cx + 1.5, 2.7), Vector2(cx, 2.9)]), _accent_col, 5, true)


func _build_plasma_smg() -> void:
	var outline := Color(0.04, 0.08, 0.08)
	var hull := Color(0.18, 0.34, 0.30)
	var bevel := Color(0.42, 0.68, 0.56)
	var spec := Color(0.76, 0.96, 0.86)

	# Sleek compact body + angled battery mag + stub rear grip + low profile iron sight
	_poly(_rig, PackedVector2Array([Vector2(1.8, 1.4), Vector2(5.4, 1.4), Vector2(4.2, 5.4), Vector2(1.4, 5.0)]), outline, 0)
	_poly(_rig, PackedVector2Array([Vector2(2.4, 1.9), Vector2(4.7, 1.9), Vector2(3.8, 4.7), Vector2(2.0, 4.4)]), Color(0.10, 0.18, 0.16), 1)
	_poly(_rig, PackedVector2Array([Vector2(7.8, 1.3), Vector2(11.6, 1.3), Vector2(10.8, 5.6), Vector2(7.4, 5.2)]), outline, 0)
	_poly(_rig, PackedVector2Array([Vector2(8.4, 2.0), Vector2(10.7, 2.0), Vector2(10.1, 4.7), Vector2(8.1, 4.5)]), _accent_col, 2, true)
	# Compact frame
	_poly(_rig, PackedVector2Array([Vector2(0.8, -3.4), Vector2(12.8, -3.4), Vector2(12.8, 2.0), Vector2(0.8, 2.0)]), outline, 1)
	_poly(_rig, PackedVector2Array([Vector2(1.6, -2.8), Vector2(12.0, -2.8), Vector2(12.0, 1.2), Vector2(1.6, 1.2)]), hull, 2)
	_poly(_rig, PackedVector2Array([Vector2(2.0, -2.8), Vector2(11.8, -2.8), Vector2(11.8, -1.7), Vector2(2.0, -1.7)]), bevel, 3)
	_poly(_rig, PackedVector2Array([Vector2(2.4, -2.7), Vector2(11.0, -2.7), Vector2(11.0, -2.1), Vector2(2.4, -2.1)]), spec, 4)
	# Low-profile top rail & glowing dot sight
	_poly(_rig, PackedVector2Array([Vector2(4.6, -4.4), Vector2(7.8, -4.4), Vector2(8.0, -3.4), Vector2(4.4, -3.4)]), outline, 2)
	_poly(_rig, PackedVector2Array([Vector2(6.6, -4.1), Vector2(7.5, -4.1), Vector2(7.5, -3.5), Vector2(6.6, -3.5)]), _accent_col, 4, true)
	_poly(_rig, PackedVector2Array([Vector2(2.2, 0.2), Vector2(6.2, 0.2), Vector2(6.2, 0.9), Vector2(2.2, 0.9)]), _trim_col, 3)
	_core_node = _poly(_rig, PackedVector2Array([Vector2(3.8, -1.3), Vector2(10.8, -1.3), Vector2(10.8, -0.1), Vector2(3.8, -0.1)]), _accent_col, 3, true)
	_chamber_glow = _poly(_rig, PackedVector2Array([Vector2(10.6, -2.2), Vector2(13.2, -2.2), Vector2(13.2, 1.1), Vector2(10.6, 1.1)]), Color(0.85, 1.0, 0.92, 0.25), 2, true)

	# Twin alternating reciprocating ventilated barrels
	_barrel_top = Node2D.new()
	_rig.add_child(_barrel_top)
	_poly(_barrel_top, PackedVector2Array([Vector2(12.0, -2.8), Vector2(17.8, -2.5), Vector2(17.8, -0.9), Vector2(12.0, -0.9)]), outline, 2)
	_poly(_barrel_top, PackedVector2Array([Vector2(12.5, -2.3), Vector2(17.3, -2.1), Vector2(17.3, -1.3), Vector2(12.5, -1.3)]), bevel, 3)
	_poly(_barrel_top, PackedVector2Array([Vector2(16.6, -2.4), Vector2(17.8, -2.3), Vector2(17.8, -1.0), Vector2(16.6, -1.0)]), _accent_col, 4, true)

	_barrel_bot = Node2D.new()
	_rig.add_child(_barrel_bot)
	_poly(_barrel_bot, PackedVector2Array([Vector2(12.0, -0.4), Vector2(17.8, -0.4), Vector2(17.8, 1.2), Vector2(12.0, 1.4)]), outline, 2)
	_poly(_barrel_bot, PackedVector2Array([Vector2(12.5, -0.1), Vector2(17.3, -0.1), Vector2(17.3, 0.7), Vector2(12.5, 0.9)]), _trim_col.lerp(bevel, 0.45), 3)
	_poly(_barrel_bot, PackedVector2Array([Vector2(16.6, -0.3), Vector2(17.8, -0.3), Vector2(17.8, 1.0), Vector2(16.6, 1.1)]), _accent_col, 4, true)


func _process(delta: float) -> void:
	var owner_plr := get_parent()
	if not (get_tree().paused or GlobalScript.modal_ui_open or SceneTransition.is_transitioning):
		var blocked_state: bool = owner_plr != null and (("_is_dead" in owner_plr and owner_plr._is_dead) or ("_drop_in_active" in owner_plr and owner_plr._drop_in_active))
		if not blocked_state:
			look_at(get_global_mouse_position())
			if Input.is_action_pressed("fire") and has_node("FiringCooldown") and $FiringCooldown.is_stopped():
				shoot()
				var sfx_key := "gun_pulse"
				match _weapon_id:
					"scatter_cannon":
						sfx_key = "gun_scatter"
					"rail_lance":
						sfx_key = "gun_rail"
					"plasma_smg":
						sfx_key = "gun_smg"
				AudioManager.play_sfx(sfx_key, 0.05)
	cooltime = GlobalScript.get_effective_fire_rate()
	if has_node("FiringCooldown"):
		$FiringCooldown.wait_time = cooltime
	_animate_rig(delta, owner_plr)


func _animate_rig(delta: float, owner_plr: Node) -> void:
	if not is_instance_valid(_rig):
		return
	var dt := minf(delta, 0.05)

	# Critically-damped spring recoil recovery
	var k_x := 280.0
	var d_x := 26.0
	_recoil_vx += (-k_x * _recoil_x - d_x * _recoil_vx) * dt
	_recoil_x += _recoil_vx * dt

	var k_r := 260.0
	var d_r := 22.0
	_recoil_vrot += (-k_r * _recoil_rot - d_r * _recoil_vrot) * dt
	_recoil_rot += _recoil_vrot * dt

	_heat = maxf(0.0, _heat - dt * 4.8)
	_rail_spread = move_toward(_rail_spread, 0.0, dt * 8.2)
	_barrel_top_x = move_toward(_barrel_top_x, 0.0, dt * 28.0)
	_barrel_bot_x = move_toward(_barrel_bot_x, 0.0, dt * 28.0)

	# Scattergun 2-beat mechanical pump cycle + shell eject on pump backstroke
	if _weapon_id == "scatter_cannon" and _pump_phase >= 0.0:
		var dur := maxf(0.22, cooltime * 0.72)
		_pump_phase += dt / dur
		if _pump_phase >= 0.42 and not _pump_shell_ejected:
			_pump_shell_ejected = true
			_eject_plasma_casing(Vector2.RIGHT.rotated(global_rotation), true)
		if _pump_phase >= 1.0:
			_pump_phase = -1.0
			_slide_x = 0.0
		elif _pump_phase < 0.25:
			_slide_x = 0.0
		elif _pump_phase < 0.58:
			_slide_x = -3.8 * ((_pump_phase - 0.25) / 0.33)
		else:
			_slide_x = -3.8 * (1.0 - (_pump_phase - 0.58) / 0.42)
	else:
		_slide_x = move_toward(_slide_x, 0.0, dt * 24.0)

	# Alive idle breathing, run sway & subtle vertical air pitch lag
	var spd_ratio := 0.0
	var target_tilt := 0.0
	if owner_plr and "velocity" in owner_plr:
		var vel: Vector2 = owner_plr.velocity
		spd_ratio = clampf(absf(vel.x) / 170.0, 0.0, 1.0)
		target_tilt = clampf(vel.y * 0.00032, -0.09, 0.09)
	_tilt_rot = move_toward(_tilt_rot, target_tilt, dt * 1.4)
	_bob_t += dt * lerpf(3.0, 14.5, spd_ratio)
	var bob_y := sin(_bob_t) * lerpf(0.38, 0.85, spd_ratio)

	var sy := -1.0 if flip_v else 1.0
	_rig.position = Vector2(_recoil_x, bob_y)
	_rig.rotation = (_recoil_rot + _tilt_rot) * sy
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

	# Dynamic plasma core & Rail-Lance charge indicator + crackling electric filament
	var is_cooling: bool = has_node("FiringCooldown") and not $FiringCooldown.is_stopped()
	if _was_cooling and not is_cooling and _weapon_id == "rail_lance":
		_charge_ready_flash = 0.24
	_was_cooling = is_cooling
	_charge_ready_flash = maxf(0.0, _charge_ready_flash - dt)

	var charge_k := 1.0
	if is_instance_valid(_core_node):
		if _weapon_id == "rail_lance" and is_cooling and $FiringCooldown.wait_time > 0.01:
			charge_k = clampf(1.0 - $FiringCooldown.time_left / $FiringCooldown.wait_time, 0.0, 1.0)
			_core_node.modulate = Color(_accent_col.r * 0.35, _accent_col.g * 0.35, _accent_col.b * 0.35, 0.38).lerp(Color(1.0, 0.96, 1.0, 1.0), charge_k)
		else:
			var boost := clampf(_heat + _charge_ready_flash * 4.0, 0.0, 1.0)
			_core_node.modulate = Color.WHITE.lerp(Color(1.5, 1.5, 1.5, 1.0), boost * 0.65)
	if is_instance_valid(_chamber_glow):
		_chamber_glow.modulate.a = clampf(0.20 + _heat * 0.85, 0.0, 1.0)

	if is_instance_valid(_rail_arc):
		_arc_t += dt
		if _arc_t >= 0.045:
			_arc_t = 0.0
			var pts := PackedVector2Array()
			var amp := 0.35 + charge_k * 0.95 + _rail_spread * 0.6
			for i in range(6):
				var tx := lerpf(9.0, 25.0, float(i) / 5.0)
				var ty := 0.0 if (i == 0 or i == 5) else randf_range(-amp, amp)
				pts.append(Vector2(tx, ty))
			_rail_arc.points = pts
		_rail_arc.default_color.a = clampf(0.25 + charge_k * 0.72 + _charge_ready_flash * 2.0, 0.25, 1.0)

	# Keep WeaponRelicVisuals locked tightly to animated GunRig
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
	var b_range_time: float = float(wdef.get("range_time", 2.0))
	var b_knock: float = float(wdef.get("knockback", 24.0))
	var b_proc: float = float(wdef.get("proc_coeff", 1.0))
	var b_bypass: bool = bool(wdef.get("bypass_shield", false))
	var self_recoil: float = float(wdef.get("self_recoil", 0.0))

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
		b.max_lifetime = b_range_time
		b.knockbackForce = b_knock
		b.proc_coeff = b_proc
		b.bypass_shield = b_bypass
		b.bolt_style = _weapon_id
		b.bolt_color = b_tint
		if b_pierce >= 2:
			b.scale = Vector2(1.22, 1.12)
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
				sb.max_lifetime = b_range_time
				sb.knockbackForce = b_knock * 0.6
				sb.proc_coeff = b_proc * 0.75
				sb.bypass_shield = b_bypass
				sb.bolt_style = _weapon_id
				sb.bolt_color = b_tint
				target_parent.add_child(sb)
		if spread_stacks % 2 == 0:
			var extra_b = bullet.instantiate()
			extra_b.rotation = global_rotation + deg_to_rad(randf_range(-6.0, 6.0))
			extra_b.global_position = spawn_pos
			extra_b.speed = b_speed
			extra_b.scale = Vector2(0.88, 0.88)
			extra_b.attackDamage = extra_dmg
			extra_b.bonus_pierce = b_pierce
			extra_b.max_lifetime = b_range_time
			extra_b.knockbackForce = b_knock * 0.6
			extra_b.proc_coeff = b_proc * 0.75
			extra_b.bypass_shield = b_bypass
			extra_b.bolt_style = _weapon_id
			extra_b.bolt_color = b_tint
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
		m.max_lifetime = maxf(0.8, b_range_time)
		m.knockbackForce = b_knock * 0.4
		m.proc_coeff = b_proc * 0.75
		m.bypass_shield = b_bypass
		m.bolt_style = "plasma_smg"
		m.bolt_color = Color(1.0, 0.68, 0.35)
		target_parent.add_child(m)

	# Physical recoil pushback on heavy weapons when not dashing
	var owner_plr := get_parent()
	if self_recoil > 0.0 and owner_plr is CharacterBody2D:
		if not ("isDashing" in owner_plr and owner_plr.isDashing):
			(owner_plr as CharacterBody2D).velocity += Vector2(-aim_dir.x * self_recoil, -aim_dir.y * self_recoil * 0.45)

	if _weapon_id == "rail_lance":
		_spawn_rail_tracer(spawn_pos, aim_dir)
		_spawn_rail_vent(spawn_pos, aim_dir)
	elif _weapon_id != "scatter_cannon":
		_eject_plasma_casing(aim_dir, false)

	_trigger_recoil_kick()
	_spawn_muzzle_flash(spawn_pos, aim_dir)

	var kick_amt := 3.0 if _weapon_id in ["scatter_cannon", "rail_lance"] else 1.4
	Juice.kick(-aim_dir, kick_amt)
	Juice.shake(0.13 if kick_amt > 2.0 else 0.06)
	$FiringCooldown.wait_time = GlobalScript.get_effective_fire_rate()
	$FiringCooldown.start()


func _trigger_recoil_kick() -> void:
	_heat = 1.0
	match _weapon_id:
		"scatter_cannon":
			_recoil_x = -5.0
			_recoil_vx = -15.0
			_recoil_rot = -0.28
			_recoil_vrot = -0.55
			_pump_phase = 0.0
			_pump_shell_ejected = false
		"rail_lance":
			_recoil_x = -4.8
			_recoil_vx = -13.0
			_recoil_rot = -0.22
			_recoil_vrot = -0.45
			_slide_x = -3.0
			_rail_spread = 2.2
		"plasma_smg":
			_recoil_x = -2.2
			_recoil_vx = -7.5
			_recoil_rot = -0.10
			_recoil_vrot = -0.22
			_barrel_toggle = 1 - _barrel_toggle
			if _barrel_toggle == 0:
				_barrel_top_x = -3.0
			else:
				_barrel_bot_x = -3.0
		_:
			_recoil_x = -3.2
			_recoil_vx = -9.5
			_recoil_rot = -0.15
			_recoil_vrot = -0.32
			_slide_x = -3.2


func _spawn_rail_tracer(origin: Vector2, aim_dir: Vector2) -> void:
	var world := get_tree().current_scene
	if not world:
		return
	var end_pos := origin + aim_dir * 340.0
	var space := get_world_2d().direct_space_state
	if space:
		var q := PhysicsRayQueryParameters2D.create(origin, end_pos, 4)
		q.collide_with_areas = false
		q.collide_with_bodies = true
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			end_pos = Vector2(hit["position"])
	var beam := Line2D.new()
	beam.top_level = true
	beam.z_index = 9
	beam.width = 2.8
	beam.antialiased = true
	beam.default_color = Color(_accent_col.r, _accent_col.g, _accent_col.b, 0.92)
	beam.material = Juice.get_add_mat()
	beam.points = PackedVector2Array([origin, end_pos])
	world.add_child(beam)

	var core := Line2D.new()
	core.width = 1.1
	core.antialiased = true
	core.default_color = Color(1.0, 0.96, 1.0, 0.98)
	core.material = Juice.get_add_mat()
	core.points = PackedVector2Array([origin, end_pos])
	beam.add_child(core)

	var tw := beam.create_tween().set_parallel(true)
	tw.tween_property(beam, "width", 0.3, 0.12)
	tw.tween_property(beam, "modulate:a", 0.0, 0.12)
	tw.chain().tween_callback(beam.queue_free)


func _spawn_rail_vent(origin: Vector2, aim_dir: Vector2) -> void:
	var world := get_tree().current_scene
	if not world:
		return
	var up_dir := Vector2(-aim_dir.y, aim_dir.x)
	if up_dir.y > 0.0:
		up_dir = -up_dir
	for ox in [-4.0, 2.0]:
		var wisp := Polygon2D.new()
		wisp.top_level = true
		wisp.z_index = 8
		wisp.color = Color(_accent_col.r, _accent_col.g, _accent_col.b, 0.72).lerp(Color.WHITE, 0.45)
		wisp.material = Juice.get_add_mat()
		wisp.polygon = PackedVector2Array([Vector2(-1.6, -1.6), Vector2(1.6, -1.6), Vector2(1.6, 1.6), Vector2(-1.6, 1.6)])
		wisp.global_position = origin + aim_dir * (ox - 10.0)
		world.add_child(wisp)
		var tw := wisp.create_tween().set_parallel(true)
		tw.tween_property(wisp, "global_position", wisp.global_position + up_dir * randf_range(12.0, 18.0) - aim_dir * 4.0, 0.22)
		tw.tween_property(wisp, "scale", Vector2(2.2, 2.2), 0.22)
		tw.tween_property(wisp, "modulate:a", 0.0, 0.22)
		tw.chain().tween_callback(wisp.queue_free)


func _spawn_muzzle_flash(muzzle_pos: Vector2, aim_dir: Vector2) -> void:
	if _flash_tween and _flash_tween.is_valid():
		_flash_tween.kill()

	var is_heavy := _weapon_id in ["scatter_cannon", "rail_lance"]
	_flash_tween = create_tween()
	if _flash_light:
		_flash_light.color = _accent_col.lerp(Color.WHITE, 0.28)
		_flash_light.texture_scale = 1.35 if is_heavy else 1.05
		_flash_light.energy = 1.65 if is_heavy else 1.15
		_flash_tween.tween_property(_flash_light, "energy", 0.0, 0.085 if is_heavy else 0.065)

	var world := get_tree().current_scene
	if not world:
		return

	Juice.muzzle_sparks(world, muzzle_pos + aim_dir * 2.0, aim_dir, _accent_col)

	var base_ang := aim_dir.angle()
	var flash_root := Node2D.new()
	flash_root.top_level = true
	flash_root.z_index = 10
	flash_root.global_position = muzzle_pos + aim_dir * 1.5
	flash_root.rotation = base_ang
	world.add_child(flash_root)

	var lance_pts: PackedVector2Array
	if _weapon_id == "rail_lance":
		lance_pts = PackedVector2Array([Vector2(0, -1.6), Vector2(18.0, 0), Vector2(0, 1.6)])
	elif _weapon_id == "scatter_cannon":
		lance_pts = PackedVector2Array([Vector2(0, -4.0), Vector2(10.0, -7.2), Vector2(13.5, 0), Vector2(10.0, 7.2), Vector2(0, 4.0)])
	elif _weapon_id == "plasma_smg":
		lance_pts = PackedVector2Array([Vector2(0, -1.5), Vector2(8.0, -2.4), Vector2(10.4, 0), Vector2(8.0, 2.4), Vector2(0, 1.5)])
	else:
		lance_pts = PackedVector2Array([Vector2(0, -2.0), Vector2(9.2, -3.5), Vector2(13.2, 0), Vector2(9.2, 3.5), Vector2(0, 2.0)])
	_poly(flash_root, lance_pts, Color(_accent_col.r, _accent_col.g, _accent_col.b, 0.96), 0, true)

	var star := _poly(flash_root, PackedVector2Array([
		Vector2(0, -4.8), Vector2(1.3, -1.3), Vector2(7.8, 0), Vector2(1.3, 1.3),
		Vector2(0, 4.8), Vector2(-1.3, 1.3), Vector2(-2.4, 0), Vector2(-1.3, -1.3),
	]), Color(1.0, 0.99, 0.94, 1.0), 1, true)
	star.rotation = randf_range(-0.18, 0.18)

	var ftw := flash_root.create_tween()
	ftw.set_parallel(true)
	ftw.tween_property(flash_root, "scale", Vector2(1.38, 0.34), 0.06)
	ftw.tween_property(flash_root, "modulate:a", 0.0, 0.06)
	ftw.chain().tween_callback(flash_root.queue_free)

	var r_sz := 15.0 if is_heavy else 9.0
	Juice.ring(world, muzzle_pos + aim_dir * 2.0, Color(_accent_col.r, _accent_col.g, _accent_col.b, 0.78), r_sz, 0.09, 1.45)


func _eject_plasma_casing(aim_dir: Vector2, is_shotgun_shell: bool = false) -> void:
	var world := get_tree().current_scene
	if not world:
		return
	var casing := Polygon2D.new()
	casing.top_level = true
	casing.z_index = 7
	if is_shotgun_shell:
		casing.polygon = PackedVector2Array([Vector2(-2.1, -1.1), Vector2(2.1, -1.1), Vector2(2.1, 1.1), Vector2(-2.1, 1.1)])
		casing.color = Color(0.95, 0.28, 0.20)
		var brass := Polygon2D.new()
		brass.polygon = PackedVector2Array([Vector2(-2.1, -1.1), Vector2(-0.7, -1.1), Vector2(-0.7, 1.1), Vector2(-2.1, 1.1)])
		brass.color = Color(1.0, 0.84, 0.30)
		casing.add_child(brass)
	else:
		casing.polygon = PackedVector2Array([Vector2(-1.5, -0.7), Vector2(1.5, -0.7), Vector2(1.5, 0.7), Vector2(-1.5, 0.7)])
		casing.color = _accent_col.lerp(Color.WHITE, 0.55)
		casing.material = Juice.get_add_mat()
	casing.global_position = global_position + aim_dir * 6.0
	world.add_child(casing)

	var up_dir := Vector2(-aim_dir.y, aim_dir.x)
	if up_dir.y > 0.0:
		up_dir = -up_dir
	var vel := up_dir * randf_range(54.0, 82.0) - aim_dir * randf_range(24.0, 44.0)
	var peak := casing.global_position + vel * 0.11
	var end_pos := peak + Vector2(-aim_dir.x * 8.0, 26.0)
	var spin := randf_range(9.0, 15.0) * (-1.0 if flip_v else 1.0)

	var ctw := casing.create_tween()
	ctw.tween_property(casing, "global_position", peak, 0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	ctw.parallel().tween_property(casing, "rotation", spin * 0.45, 0.11)
	ctw.tween_property(casing, "global_position", end_pos, 0.17).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	ctw.parallel().tween_property(casing, "rotation", spin, 0.17)
	ctw.parallel().tween_property(casing, "modulate:a", 0.0, 0.17)
	ctw.tween_callback(casing.queue_free)
