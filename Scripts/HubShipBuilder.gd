extends Node
## Dynamically constructs a sealed, expandable sci-fi spaceship (MK-I / MK-II / MK-III)
## with opaque metallic bulkheads, framed space viewport windows, cockpit flight deck,
## orbiting planet backdrop, Batcave suit capsules, Weapon Locker, Ship Command Terminal,
## Astrogation Holotable, dedicated Warp Control Computer, and hyperdrive thruster hooks.

const FLOOR_Y: float = 168.0
const COLLIDER_THICK: float = 40.0
const PLANET_RADIUS: float = 1120.0
const PLANET_LIMB_Y: float = 58.0
const SCR_NAV_CONSOLE := preload("res://Scripts/HubNavConsole.gd")
const SCR_SUIT_BAY := preload("res://Scripts/HubSuitBay.gd")
const SCR_WEAPON_LOCKER := preload("res://Scripts/HubWeaponLocker.gd")

var _ship_root: Node2D
var _nav_console: Area2D
var _suit_bay: Area2D
var _weapon_locker: Area2D
var _orbit_planet: Node2D
var _displayed_planet_id: String = "cavern_prime"

var _thruster_plumes: Array[CPUParticles2D] = []
var _thruster_flares: Array[Sprite2D] = []
var _ship_accent: Color = Color(1.0, 0.56, 0.24)
var _ship_center: Vector2 = Vector2(0.0, 96.0)
var _hyperdrive_intensity: float = 0.0
var _planet_t: float = 0.0
var _initial_spawn_done: bool = false


func _ready() -> void:
	_displayed_planet_id = GlobalScript.selected_planet
	_hide_legacy_hub_geometry()
	_ensure_player_setup()
	call_deferred("_ensure_orbit_planet")
	call_deferred("_rebuild_ship")
	if not GlobalScript.ship_upgraded.is_connected(_on_ship_upgraded):
		GlobalScript.ship_upgraded.connect(_on_ship_upgraded)
	if not GlobalScript.planet_changed.is_connected(_on_planet_changed):
		GlobalScript.planet_changed.connect(_on_planet_changed)


func _exit_tree() -> void:
	if GlobalScript.ship_upgraded.is_connected(_on_ship_upgraded):
		GlobalScript.ship_upgraded.disconnect(_on_ship_upgraded)
	if GlobalScript.planet_changed.is_connected(_on_planet_changed):
		GlobalScript.planet_changed.disconnect(_on_planet_changed)


func _process(delta: float) -> void:
	_planet_t += delta
	if is_instance_valid(_orbit_planet):
		_orbit_planet.queue_redraw()


func _on_ship_upgraded(_tier: int) -> void:
	_rebuild_ship()


func _on_planet_changed(planet_id: String) -> void:
	# Only update the orbiting planet backdrop — never rebuild/destroy the ship hull mid-flight!
	set_displayed_planet(planet_id)


func set_displayed_planet(pid: String) -> void:
	_displayed_planet_id = pid
	if is_instance_valid(_orbit_planet):
		_orbit_planet.queue_redraw()


func get_orbit_planet() -> Node2D:
	return _orbit_planet


func get_ship_root() -> Node2D:
	return _ship_root


func get_ship_center() -> Vector2:
	return _ship_center


func get_orbit_planet_home() -> Vector2:
	return Vector2(_ship_center.x, PLANET_LIMB_Y + PLANET_RADIUS)


func set_hyperdrive_intensity(intensity: float) -> void:
	_hyperdrive_intensity = clampf(intensity, 0.0, 1.0)
	for p in _thruster_plumes:
		if not is_instance_valid(p):
			continue
		p.initial_velocity_min = lerpf(65.0, 280.0, _hyperdrive_intensity)
		p.initial_velocity_max = lerpf(115.0, 480.0, _hyperdrive_intensity)
		p.scale_amount_min = lerpf(1.2, 2.0, _hyperdrive_intensity)
		p.scale_amount_max = lerpf(2.0, 3.8, _hyperdrive_intensity)
		p.lifetime = lerpf(0.38, 0.62, _hyperdrive_intensity)
		p.spread = lerpf(14.0, 7.0, _hyperdrive_intensity)
	for f in _thruster_flares:
		if not is_instance_valid(f):
			continue
		var s := lerpf(0.38, 1.15, _hyperdrive_intensity)
		f.scale = Vector2(s * 1.4, s * 0.72)
		f.modulate = _ship_accent.lerp(Color(0.85, 0.98, 1.0), _hyperdrive_intensity * 0.65)
		f.modulate.a = lerpf(0.45, 0.95, _hyperdrive_intensity)


func _ensure_orbit_planet() -> void:
	var hub := get_parent()
	if not hub:
		return
	if not is_instance_valid(_orbit_planet):
		_orbit_planet = Node2D.new()
		_orbit_planet.name = "OrbitPlanetBackdrop"
		_orbit_planet.z_index = -14
		_orbit_planet.position = get_orbit_planet_home()
		_orbit_planet.draw.connect(_draw_orbit_planet)
		hub.add_child(_orbit_planet)
	_orbit_planet.position = get_orbit_planet_home()
	_orbit_planet.queue_redraw()


func _planet_cap_poly(radius: float, a0: float, a1: float, steps: int = 96) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(steps + 1):
		var a := lerpf(a0, a1, float(i) / float(steps))
		pts.append(Vector2(cos(a) * radius, sin(a) * radius))
	return pts


func _draw_planet_blob(r: float, ang_offset: float, depth: float, blob_r: float, col: Color) -> void:
	var a := -PI * 0.5 + ang_offset
	var dist := r - depth
	var clamped_r := minf(blob_r, maxf(1.0, depth - 3.0))
	_orbit_planet.draw_circle(Vector2(cos(a) * dist, sin(a) * dist), clamped_r, col)


func _draw_orbit_planet() -> void:
	if not is_instance_valid(_orbit_planet):
		return
	var r := PLANET_RADIUS
	var pid := _displayed_planet_id
	var a_start := -PI * 0.84
	var a_end := -PI * 0.16
	var atm_start := -PI * 0.82
	var atm_end := -PI * 0.18
	var lit_start := -PI * 0.80
	var lit_end := -PI * 0.36
	var drift := sin(_planet_t * 0.09) * 0.014

	if pid == "verdant_wilds":
		# 1. Luminous 4-layer emerald-teal atmosphere
		for spec in [[22.0, 14.0, Color(0.20, 0.90, 0.56, 0.08)], [13.0, 10.0, Color(0.32, 0.96, 0.66, 0.14)], [6.0, 7.0, Color(0.46, 1.0, 0.74, 0.22)], [2.0, 4.0, Color(0.72, 1.0, 0.84, 0.30)]]:
			_orbit_planet.draw_arc(Vector2.ZERO, r + float(spec[0]), atm_start, atm_end, 96, spec[2], float(spec[1]))

		# 2. High-res curved sphere cap (ocean base + sunlit upper-left sheen)
		_orbit_planet.draw_colored_polygon(_planet_cap_poly(r, a_start, a_end, 96), Color(0.05, 0.20, 0.21, 1.0))
		_orbit_planet.draw_arc(Vector2.ZERO, r - 64.0, lit_start, lit_end, 72, Color(0.10, 0.38, 0.34, 0.42), 120.0)
		_orbit_planet.draw_arc(Vector2.ZERO, r - 24.0, lit_start, lit_end, 72, Color(0.18, 0.56, 0.46, 0.26), 44.0)

		# 3. Sweeping turquoise coastal shelves & emerald continents across windows & under-ship
		for feat in [
			[-0.31, 44.0, 36.0, Color(0.12, 0.50, 0.44, 0.55)],
			[-0.28, 36.0, 26.0, Color(0.19, 0.60, 0.34, 0.78)],
			[-0.17, 50.0, 38.0, Color(0.11, 0.46, 0.40, 0.52)],
			[-0.14, 42.0, 28.0, Color(0.22, 0.65, 0.35, 0.76)],
			[0.02, 46.0, 34.0, Color(0.14, 0.52, 0.42, 0.50)],
			[0.05, 38.0, 24.0, Color(0.24, 0.68, 0.36, 0.74)],
			[0.19, 48.0, 34.0, Color(0.11, 0.44, 0.40, 0.50)],
			[0.21, 38.0, 24.0, Color(0.18, 0.56, 0.32, 0.72)],
			[0.33, 52.0, 36.0, Color(0.17, 0.52, 0.30, 0.64)],
			[-0.24, 152.0, 56.0, Color(0.18, 0.58, 0.33, 0.70)],
			[-0.08, 178.0, 68.0, Color(0.22, 0.64, 0.35, 0.68)],
			[0.09, 165.0, 60.0, Color(0.17, 0.54, 0.32, 0.66)],
			[0.25, 196.0, 66.0, Color(0.15, 0.48, 0.30, 0.62)],
			[-0.15, 242.0, 52.0, Color(0.14, 0.46, 0.28, 0.55)],
			[0.16, 248.0, 54.0, Color(0.14, 0.45, 0.29, 0.52)],
		]:
			_draw_planet_blob(r, float(feat[0]), float(feat[1]), float(feat[2]), feat[3])

		# 4. Gently drifting curved cloud bands across full horizon width & under-ship expanse
		for cband in [
			[18.0, -0.34 + drift, 0.04 + drift, 6.0, 0.24],
			[44.0, -0.18 - drift * 0.8, 0.29 - drift * 0.8, 8.0, 0.20],
			[96.0, -0.36 + drift * 0.7, 0.14 + drift * 0.7, 10.0, 0.22],
			[158.0, -0.22 - drift * 0.6, 0.32 - drift * 0.6, 12.0, 0.18],
			[224.0, -0.35 + drift * 0.5, 0.22 + drift * 0.5, 13.0, 0.16],
		]:
			_orbit_planet.draw_arc(Vector2.ZERO, r - float(cband[0]), -PI * 0.5 + float(cband[1]), -PI * 0.5 + float(cband[2]), 64, Color(0.80, 1.0, 0.90, float(cband[4])), float(cband[3]))

		# 5. Pale sunlit moon above the horizon
		var m_ang := -PI * 0.5 + 0.18 + sin(_planet_t * 0.06) * 0.025
		var m_pos := Vector2(cos(m_ang) * (r + 34.0), sin(m_ang) * (r + 34.0))
		_orbit_planet.draw_circle(m_pos, 10.0, Color(0.76, 0.90, 0.84, 0.95))
		_orbit_planet.draw_circle(m_pos + Vector2(-2.2, -2.0), 7.2, Color(0.92, 1.0, 0.96, 0.72))

		# 6. Crisp sunlit Fresnel horizon rim
		_orbit_planet.draw_arc(Vector2.ZERO, r - 1.5, -PI * 0.80, -PI * 0.20, 96, Color(0.72, 1.0, 0.80, 0.62), 3.0)
	elif pid == "foozle_lab":
		# 1. Luminous 4-layer steel-cyan atmosphere
		for spec in [[22.0, 14.0, Color(0.24, 0.72, 1.0, 0.08)], [13.0, 10.0, Color(0.36, 0.84, 1.0, 0.14)], [6.0, 7.0, Color(0.52, 0.92, 1.0, 0.22)], [2.0, 4.0, Color(0.78, 0.97, 1.0, 0.30)]]:
			_orbit_planet.draw_arc(Vector2.ZERO, r + float(spec[0]), atm_start, atm_end, 96, spec[2], float(spec[1]))

		# 2. Armored slate-navy sphere cap + directional highlight
		_orbit_planet.draw_colored_polygon(_planet_cap_poly(r, a_start, a_end, 96), Color(0.06, 0.11, 0.20, 1.0))
		_orbit_planet.draw_arc(Vector2.ZERO, r - 64.0, lit_start, lit_end, 72, Color(0.14, 0.26, 0.44, 0.40), 120.0)
		_orbit_planet.draw_arc(Vector2.ZERO, r - 24.0, lit_start, lit_end, 72, Color(0.24, 0.44, 0.66, 0.24), 44.0)

		# 3. Curved orbital latitude grid arcs
		for d in [20.0, 52.0, 95.0, 145.0, 200.0, 255.0]:
			_orbit_planet.draw_arc(Vector2.ZERO, r - float(d), a_start + 0.04, a_end - 0.04, 80, Color(0.38, 0.82, 1.0, 0.18), 1.4)

		# 4. Radial meridian lines clipped strictly inside r - 2
		for mo in [-0.36, -0.27, -0.18, -0.09, 0.0, 0.09, 0.18, 0.27, 0.36]:
			var ma := -PI * 0.5 + float(mo)
			var p_in := Vector2(cos(ma) * (r - 280.0), sin(ma) * (r - 280.0))
			var p_out := Vector2(cos(ma) * (r - 2.0), sin(ma) * (r - 2.0))
			_orbit_planet.draw_line(p_in, p_out, Color(0.36, 0.78, 1.0, 0.14), 1.2)

		# 5. Glowing cyan & amber megacity clusters across windows & under-ship
		for lp in [
			[-0.31, 30.0, 2.5, true], [-0.28, 36.0, 1.8, false], [-0.24, 24.0, 2.2, true],
			[-0.14, 34.0, 2.6, true], [-0.11, 28.0, 1.9, false], [-0.03, 40.0, 2.4, true],
			[0.06, 26.0, 2.2, false], [0.12, 36.0, 2.5, true], [0.22, 32.0, 2.4, true],
			[0.30, 42.0, 2.0, false], [-0.26, 138.0, 3.2, true], [-0.18, 152.0, 2.4, false],
			[-0.08, 128.0, 3.0, true], [0.02, 168.0, 3.4, true], [0.11, 142.0, 2.8, false],
			[0.20, 184.0, 3.2, true], [0.29, 158.0, 2.6, true], [-0.15, 224.0, 2.8, false],
			[0.08, 232.0, 3.0, true],
		]:
			var la := -PI * 0.5 + float(lp[0])
			var ld := r - float(lp[1])
			var pos := Vector2(cos(la) * ld, sin(la) * ld)
			var col := Color(0.45, 0.96, 1.0, 0.82) if bool(lp[3]) else Color(1.0, 0.72, 0.28, 0.78)
			_orbit_planet.draw_circle(pos, float(lp[2]) * 2.2, Color(col.r, col.g, col.b, 0.16))
			_orbit_planet.draw_circle(pos, float(lp[2]), col)

		# 6. Massive metallic orbital research ring sweeping across all windows
		var ring_r := r + 24.0
		_orbit_planet.draw_arc(Vector2.ZERO, ring_r, -PI * 0.78, -PI * 0.22, 96, Color(0.44, 0.72, 0.94, 0.62), 6.0)
		_orbit_planet.draw_arc(Vector2.ZERO, ring_r, -PI * 0.78, -PI * 0.22, 96, Color(0.84, 0.97, 1.0, 0.85), 1.6)
		var pulse_r := 0.45 + 0.55 * sin(_planet_t * 4.5)
		var pulse_c := 0.45 + 0.55 * cos(_planet_t * 3.8)
		for bi in range(-4, 5):
			var ba := -PI * 0.5 + float(bi) * 0.085
			var bp := Vector2(cos(ba) * ring_r, sin(ba) * ring_r)
			var bcol := Color(1.0, 0.38, 0.32, pulse_r) if (bi % 2 == 0) else Color(0.42, 0.98, 1.0, pulse_c)
			_orbit_planet.draw_circle(bp, 3.0, bcol)

		# 7. Crisp Fresnel horizon rim
		_orbit_planet.draw_arc(Vector2.ZERO, r - 1.5, -PI * 0.80, -PI * 0.20, 96, Color(0.58, 0.94, 1.0, 0.62), 2.8)
	elif pid == "desert_dunes":
		# Sunscorch Dunes: golden sandstone desert world with sweeping dust bands & blazing rim
		for spec in [[22.0, 14.0, Color(1.0, 0.68, 0.24, 0.08)], [13.0, 10.0, Color(1.0, 0.78, 0.34, 0.14)], [6.0, 7.0, Color(1.0, 0.86, 0.48, 0.22)], [2.0, 4.0, Color(1.0, 0.94, 0.68, 0.30)]]:
			_orbit_planet.draw_arc(Vector2.ZERO, r + float(spec[0]), atm_start, atm_end, 96, spec[2], float(spec[1]))
		_orbit_planet.draw_colored_polygon(_planet_cap_poly(r, a_start, a_end, 96), Color(0.36, 0.20, 0.10, 1.0))
		_orbit_planet.draw_arc(Vector2.ZERO, r - 64.0, lit_start, lit_end, 72, Color(0.68, 0.42, 0.18, 0.45), 120.0)
		_orbit_planet.draw_arc(Vector2.ZERO, r - 24.0, lit_start, lit_end, 72, Color(0.90, 0.62, 0.28, 0.30), 44.0)
		for feat in [
			[-0.28, 40.0, 34.0, Color(0.76, 0.48, 0.22, 0.62)],
			[-0.12, 36.0, 30.0, Color(0.84, 0.56, 0.26, 0.58)],
			[0.06, 44.0, 36.0, Color(0.72, 0.44, 0.20, 0.60)],
			[0.22, 38.0, 28.0, Color(0.86, 0.58, 0.28, 0.56)],
			[-0.18, 155.0, 56.0, Color(0.66, 0.38, 0.16, 0.62)],
			[0.04, 172.0, 62.0, Color(0.78, 0.50, 0.22, 0.60)],
			[0.24, 168.0, 52.0, Color(0.64, 0.36, 0.16, 0.55)],
		]:
			_draw_planet_blob(r, float(feat[0]), float(feat[1]), float(feat[2]), feat[3])
		for cband in [
			[22.0, -0.34 + drift, 0.18 + drift, 6.0, 0.26],
			[68.0, -0.26 - drift * 0.7, 0.30 - drift * 0.7, 9.0, 0.20],
			[138.0, -0.32 + drift * 0.5, 0.28 + drift * 0.5, 12.0, 0.18],
		]:
			_orbit_planet.draw_arc(Vector2.ZERO, r - float(cband[0]), -PI * 0.5 + float(cband[1]), -PI * 0.5 + float(cband[2]), 64, Color(1.0, 0.88, 0.62, float(cband[4])), float(cband[3]))
		var m_ang := -PI * 0.5 - 0.16 + sin(_planet_t * 0.08) * 0.03
		var m_pos := Vector2(cos(m_ang) * (r + 36.0), sin(m_ang) * (r + 36.0))
		_orbit_planet.draw_circle(m_pos, 9.0, Color(0.92, 0.78, 0.56, 0.95))
		_orbit_planet.draw_arc(Vector2.ZERO, r - 1.5, -PI * 0.80, -PI * 0.20, 96, Color(1.0, 0.86, 0.50, 0.66), 3.0)
	elif pid == "central_city":
		# Neon Central City: deep violet-obsidian ecumenopolis with glowing magenta & cyan city webs
		for spec in [[22.0, 14.0, Color(0.76, 0.28, 1.0, 0.09)], [13.0, 10.0, Color(0.86, 0.42, 1.0, 0.15)], [6.0, 7.0, Color(0.45, 0.90, 1.0, 0.22)], [2.0, 4.0, Color(0.94, 0.72, 1.0, 0.30)]]:
			_orbit_planet.draw_arc(Vector2.ZERO, r + float(spec[0]), atm_start, atm_end, 96, spec[2], float(spec[1]))
		_orbit_planet.draw_colored_polygon(_planet_cap_poly(r, a_start, a_end, 96), Color(0.08, 0.04, 0.16, 1.0))
		_orbit_planet.draw_arc(Vector2.ZERO, r - 56.0, lit_start, lit_end, 72, Color(0.24, 0.10, 0.42, 0.44), 108.0)
		for d in [22.0, 56.0, 100.0, 152.0, 210.0]:
			_orbit_planet.draw_arc(Vector2.ZERO, r - float(d), a_start + 0.04, a_end - 0.04, 80, Color(0.84, 0.40, 1.0, 0.20), 1.4)
		for mo in [-0.34, -0.24, -0.14, -0.04, 0.06, 0.16, 0.26, 0.36]:
			var ma := -PI * 0.5 + float(mo)
			_orbit_planet.draw_line(Vector2(cos(ma) * (r - 260.0), sin(ma) * (r - 260.0)), Vector2(cos(ma) * (r - 2.0), sin(ma) * (r - 2.0)), Color(0.40, 0.92, 1.0, 0.16), 1.2)
		for lp in [
			[-0.30, 32.0, 2.8, true], [-0.22, 26.0, 2.2, false], [-0.12, 34.0, 3.0, true],
			[-0.02, 28.0, 2.5, false], [0.09, 36.0, 2.8, true], [0.19, 30.0, 2.4, false],
			[0.29, 38.0, 2.6, true], [-0.20, 146.0, 3.6, false], [-0.04, 156.0, 3.4, true],
			[0.14, 168.0, 3.8, false], [0.26, 150.0, 3.0, true],
		]:
			var la := -PI * 0.5 + float(lp[0])
			var ld := r - float(lp[1])
			var pos := Vector2(cos(la) * ld, sin(la) * ld)
			var col := Color(0.94, 0.36, 1.0, 0.88) if bool(lp[3]) else Color(0.36, 0.96, 1.0, 0.84)
			_orbit_planet.draw_circle(pos, float(lp[2]) * 2.4, Color(col.r, col.g, col.b, 0.18))
			_orbit_planet.draw_circle(pos, float(lp[2]), col)
		var ring_r := r + 20.0
		_orbit_planet.draw_arc(Vector2.ZERO, ring_r, -PI * 0.78, -PI * 0.22, 96, Color(0.86, 0.40, 1.0, 0.52), 5.0)
		_orbit_planet.draw_arc(Vector2.ZERO, ring_r, -PI * 0.78, -PI * 0.22, 96, Color(0.45, 0.96, 1.0, 0.75), 1.4)
		_orbit_planet.draw_arc(Vector2.ZERO, r - 1.5, -PI * 0.80, -PI * 0.20, 96, Color(0.88, 0.48, 1.0, 0.68), 3.0)
	elif pid == "volcanic_core":
		# Magma Forge: charred obsidian world veined with glowing molten magma rivers
		for spec in [[22.0, 14.0, Color(1.0, 0.26, 0.12, 0.09)], [13.0, 10.0, Color(1.0, 0.38, 0.16, 0.16)], [6.0, 7.0, Color(1.0, 0.56, 0.20, 0.24)], [2.0, 4.0, Color(1.0, 0.78, 0.36, 0.32)]]:
			_orbit_planet.draw_arc(Vector2.ZERO, r + float(spec[0]), atm_start, atm_end, 96, spec[2], float(spec[1]))
		_orbit_planet.draw_colored_polygon(_planet_cap_poly(r, a_start, a_end, 96), Color(0.14, 0.05, 0.05, 1.0))
		_orbit_planet.draw_arc(Vector2.ZERO, r - 56.0, lit_start, lit_end, 72, Color(0.36, 0.10, 0.06, 0.45), 110.0)
		for feat in [
			[-0.29, 36.0, 18.0, Color(1.0, 0.34, 0.12, 0.58)],
			[-0.14, 42.0, 24.0, Color(1.0, 0.48, 0.14, 0.55)],
			[0.04, 34.0, 20.0, Color(1.0, 0.28, 0.10, 0.60)],
			[0.20, 40.0, 22.0, Color(1.0, 0.44, 0.12, 0.54)],
			[-0.20, 160.0, 42.0, Color(0.95, 0.28, 0.10, 0.46)],
			[0.08, 178.0, 48.0, Color(1.0, 0.42, 0.14, 0.44)],
			[0.26, 152.0, 36.0, Color(0.92, 0.24, 0.08, 0.42)],
		]:
			_draw_planet_blob(r, float(feat[0]), float(feat[1]), float(feat[2]), feat[3])
		for cband in [
			[20.0, -0.35 + drift, 0.20 + drift, 5.5, 0.24],
			[84.0, -0.28 - drift * 0.8, 0.32 - drift * 0.8, 8.0, 0.20],
			[168.0, -0.32 + drift * 0.5, 0.24 + drift * 0.5, 11.0, 0.16],
		]:
			_orbit_planet.draw_arc(Vector2.ZERO, r - float(cband[0]), -PI * 0.5 + float(cband[1]), -PI * 0.5 + float(cband[2]), 64, Color(1.0, 0.54, 0.22, float(cband[4])), float(cband[3]))
		_orbit_planet.draw_arc(Vector2.ZERO, r - 1.5, -PI * 0.80, -PI * 0.20, 96, Color(1.0, 0.52, 0.22, 0.70), 3.0)
	elif pid == "cryo_glacier":
		# Cryo Spire: glacial sapphire ice world with frosted continents & crystalline ring
		for spec in [[22.0, 14.0, Color(0.40, 0.84, 1.0, 0.09)], [13.0, 10.0, Color(0.56, 0.92, 1.0, 0.15)], [6.0, 7.0, Color(0.74, 0.96, 1.0, 0.24)], [2.0, 4.0, Color(0.92, 0.99, 1.0, 0.34)]]:
			_orbit_planet.draw_arc(Vector2.ZERO, r + float(spec[0]), atm_start, atm_end, 96, spec[2], float(spec[1]))
		_orbit_planet.draw_colored_polygon(_planet_cap_poly(r, a_start, a_end, 96), Color(0.10, 0.26, 0.42, 1.0))
		_orbit_planet.draw_arc(Vector2.ZERO, r - 64.0, lit_start, lit_end, 72, Color(0.28, 0.56, 0.78, 0.45), 120.0)
		for feat in [
			[-0.30, 40.0, 32.0, Color(0.76, 0.94, 1.0, 0.62)],
			[-0.12, 36.0, 28.0, Color(0.84, 0.97, 1.0, 0.68)],
			[0.08, 44.0, 36.0, Color(0.70, 0.92, 1.0, 0.60)],
			[0.24, 38.0, 28.0, Color(0.86, 0.97, 1.0, 0.64)],
			[-0.18, 160.0, 56.0, Color(0.68, 0.90, 1.0, 0.58)],
			[0.10, 174.0, 62.0, Color(0.82, 0.96, 1.0, 0.60)],
		]:
			_draw_planet_blob(r, float(feat[0]), float(feat[1]), float(feat[2]), feat[3])
		_orbit_planet.draw_arc(Vector2.ZERO, r + 16.0, -PI * 0.76, -PI * 0.24, 96, Color(0.78, 0.96, 1.0, 0.34), 6.5)
		_orbit_planet.draw_arc(Vector2.ZERO, r + 16.0, -PI * 0.76, -PI * 0.24, 96, Color(0.95, 1.0, 1.0, 0.68), 1.6)
		_orbit_planet.draw_arc(Vector2.ZERO, r - 1.5, -PI * 0.80, -PI * 0.20, 96, Color(0.82, 0.98, 1.0, 0.72), 3.0)
	elif pid == "dark_citadel":
		# Shadow Citadel: gothic plum-obsidian world with cursed emerald mist & crimson moon
		for spec in [[22.0, 14.0, Color(0.56, 0.24, 0.82, 0.08)], [13.0, 10.0, Color(0.72, 0.34, 0.96, 0.14)], [6.0, 7.0, Color(0.84, 0.48, 1.0, 0.22)], [2.0, 4.0, Color(0.92, 0.72, 1.0, 0.28)]]:
			_orbit_planet.draw_arc(Vector2.ZERO, r + float(spec[0]), atm_start, atm_end, 96, spec[2], float(spec[1]))
		_orbit_planet.draw_colored_polygon(_planet_cap_poly(r, a_start, a_end, 96), Color(0.08, 0.05, 0.14, 1.0))
		_orbit_planet.draw_arc(Vector2.ZERO, r - 60.0, lit_start, lit_end, 72, Color(0.22, 0.12, 0.34, 0.42), 116.0)
		for feat in [
			[-0.28, 38.0, 26.0, Color(0.16, 0.42, 0.30, 0.48)],
			[-0.08, 42.0, 30.0, Color(0.38, 0.18, 0.52, 0.56)],
			[0.14, 36.0, 24.0, Color(0.18, 0.46, 0.34, 0.46)],
			[0.28, 44.0, 28.0, Color(0.34, 0.14, 0.46, 0.52)],
			[-0.14, 166.0, 50.0, Color(0.24, 0.12, 0.36, 0.54)],
			[0.12, 180.0, 48.0, Color(0.16, 0.40, 0.28, 0.42)],
		]:
			_draw_planet_blob(r, float(feat[0]), float(feat[1]), float(feat[2]), feat[3])
		var m_ang := -PI * 0.5 + 0.14 + sin(_planet_t * 0.10) * 0.04
		var m_pos := Vector2(cos(m_ang) * (r + 36.0), sin(m_ang) * (r + 36.0))
		_orbit_planet.draw_circle(m_pos, 10.0, Color(0.86, 0.24, 0.34, 0.95))
		_orbit_planet.draw_circle(m_pos + Vector2(-2.2, -2.0), 7.2, Color(1.0, 0.54, 0.60, 0.72))
		_orbit_planet.draw_arc(Vector2.ZERO, r - 1.5, -PI * 0.80, -PI * 0.20, 96, Color(0.76, 0.48, 0.96, 0.62), 3.0)
	else:
		# Aether Caverns (cavern_prime): deep midnight-indigo crystal world with luminous cyan-violet nebula bands & sweeping ring
		for spec in [[22.0, 14.0, Color(0.28, 0.68, 1.0, 0.08)], [13.0, 10.0, Color(0.38, 0.82, 1.0, 0.14)], [6.0, 7.0, Color(0.50, 0.90, 1.0, 0.22)], [2.0, 4.0, Color(0.76, 0.96, 1.0, 0.30)]]:
			_orbit_planet.draw_arc(Vector2.ZERO, r + float(spec[0]), atm_start, atm_end, 96, spec[2], float(spec[1]))

		# 2. High-res midnight-indigo sphere cap + sunlit sapphire upper hemisphere
		_orbit_planet.draw_colored_polygon(_planet_cap_poly(r, a_start, a_end, 96), Color(0.06, 0.08, 0.21, 1.0))
		_orbit_planet.draw_arc(Vector2.ZERO, r - 64.0, lit_start, lit_end, 72, Color(0.16, 0.24, 0.54, 0.44), 120.0)
		_orbit_planet.draw_arc(Vector2.ZERO, r - 24.0, lit_start, lit_end, 72, Color(0.28, 0.46, 0.84, 0.28), 44.0)

		# 3. Drifting curved cyan-violet nebula & crystal cloud arcs
		for cband in [
			[16.0, -0.35 + drift, 0.18 + drift, 6.0, Color(0.42, 0.90, 1.0, 0.24)],
			[48.0, -0.24 - drift * 0.8, 0.34 - drift * 0.8, 8.5, Color(0.56, 0.46, 1.0, 0.20)],
			[105.0, -0.36 + drift * 0.6, 0.24 + drift * 0.6, 11.0, Color(0.38, 0.86, 1.0, 0.18)],
			[175.0, -0.30 - drift * 0.5, 0.35 - drift * 0.5, 13.0, Color(0.52, 0.42, 0.96, 0.16)],
			[240.0, -0.34 + drift * 0.4, 0.28 + drift * 0.4, 14.0, Color(0.36, 0.78, 1.0, 0.14)],
		]:
			_orbit_planet.draw_arc(Vector2.ZERO, r - float(cband[0]), -PI * 0.5 + float(cband[1]), -PI * 0.5 + float(cband[2]), 64, cband[4], float(cband[3]))

		# 4. Glowing cyan crystal fissure clusters across windows & beneath the ship
		for cr in [
			[-0.30, 34.0, 14.0, Color(0.32, 0.86, 1.0, 0.26)],
			[-0.22, 26.0, 10.0, Color(0.58, 0.46, 1.0, 0.24)],
			[-0.12, 38.0, 18.0, Color(0.36, 0.92, 1.0, 0.28)],
			[0.04, 30.0, 14.0, Color(0.42, 0.88, 1.0, 0.25)],
			[0.16, 36.0, 16.0, Color(0.56, 0.44, 1.0, 0.22)],
			[0.29, 40.0, 16.0, Color(0.34, 0.88, 1.0, 0.24)],
			[-0.25, 150.0, 38.0, Color(0.28, 0.76, 1.0, 0.20)],
			[-0.08, 170.0, 44.0, Color(0.48, 0.40, 0.98, 0.22)],
			[0.10, 162.0, 40.0, Color(0.32, 0.86, 1.0, 0.20)],
			[0.26, 195.0, 42.0, Color(0.44, 0.36, 0.94, 0.18)],
		]:
			_draw_planet_blob(r, float(cr[0]), float(cr[1]), float(cr[2]), cr[3])
		for fpos in [[-0.29, 32.0], [-0.12, 34.0], [0.04, 28.0], [0.16, 34.0], [-0.24, 146.0], [-0.07, 166.0], [0.11, 158.0], [0.25, 190.0]]:
			var fa := -PI * 0.5 + float(fpos[0])
			var fd := r - float(fpos[1])
			_orbit_planet.draw_circle(Vector2(cos(fa) * fd, sin(fa) * fd), 2.2, Color(0.76, 0.98, 1.0, 0.78))

		# 5. Translucent sweeping crystalline planetary ring across upper horizon
		_orbit_planet.draw_arc(Vector2.ZERO, r + 18.0, -PI * 0.76, -PI * 0.24, 96, Color(0.46, 0.90, 1.0, 0.28), 7.0)
		_orbit_planet.draw_arc(Vector2.ZERO, r + 18.0, -PI * 0.76, -PI * 0.24, 96, Color(0.86, 0.98, 1.0, 0.54), 1.6)

		# 6. Slow-orbiting icy moon above the horizon
		var m_ang := -PI * 0.5 + sin(_planet_t * 0.14) * 0.22
		var m_pos := Vector2(cos(m_ang) * (r + 36.0), sin(m_ang) * (r + 36.0))
		_orbit_planet.draw_circle(m_pos, 10.0, Color(0.58, 0.76, 0.96, 0.95))
		_orbit_planet.draw_circle(m_pos + Vector2(-2.2, -2.0), 7.5, Color(0.82, 0.94, 1.0, 0.70))

		# 7. Crisp sunlit Fresnel horizon rim
		_orbit_planet.draw_arc(Vector2.ZERO, r - 1.5, -PI * 0.80, -PI * 0.20, 96, Color(0.52, 0.96, 1.0, 0.62), 3.0)


func _hide_legacy_hub_geometry() -> void:
	var hub := get_parent()
	if not hub:
		return
	for nname in ["TileMap", "TileMap2", "wall", "AnimatedSprite2D2", "AnimatedSprite2D3", "AnimatedSprite2D4"]:
		var n := hub.get_node_or_null(nname)
		if n:
			if n is CanvasItem:
				n.visible = false
			if nname == "wall":
				n.queue_free()
			elif n is TileMap:
				n.clear()


func _ensure_player_setup() -> void:
	var hub := get_parent()
	if not hub:
		return
	var plr := hub.get_node_or_null("Interact/Player") as CharacterBody2D
	if plr:
		plr.collision_mask = 12 # WorldSolid (4) + OneWayPlatforms (8)
		plr.position = Vector2(16.0, FLOOR_Y - 16.0)
		var cam := plr.get_node_or_null("Camera2D") as Camera2D
		if cam:
			cam.zoom = Vector2.ONE


func _rebuild_ship() -> void:
	var hub := get_parent()
	if not hub:
		return
	if is_instance_valid(_ship_root):
		hub.remove_child(_ship_root)
		_ship_root.queue_free()

	_thruster_plumes.clear()
	_thruster_flares.clear()

	_ship_root = Node2D.new()
	_ship_root.name = "DynamicShip"
	_ship_root.z_index = -2
	hub.add_child(_ship_root)

	var tier: int = GlobalScript.ship_tier
	var half_w: float = 245.0 if tier == 1 else (310.0 if tier == 2 else 380.0)
	var top_y: float = 24.0 if tier == 1 else (-4.0 if tier == 2 else -32.0)
	var nose_tip_x: float = 320.0 if tier == 1 else (400.0 if tier == 2 else 490.0)
	var stern_x: float = -half_w - 22.0
	_ship_center = Vector2((stern_x + nose_tip_x) * 0.5, (top_y + FLOOR_Y) * 0.5)
	if is_instance_valid(_orbit_planet):
		_orbit_planet.position = get_orbit_planet_home()
		_orbit_planet.queue_redraw()

	var accent := Color(1.0, 0.56, 0.24) if tier == 1 else (Color(0.28, 0.92, 1.0) if tier == 2 else Color(1.0, 0.85, 0.34))
	_ship_accent = accent
	var wall_base := Color(0.085, 0.115, 0.175, 1.0)
	var wall_seam := Color(0.055, 0.075, 0.125, 1.0)
	var armor_dark := Color(0.11, 0.14, 0.21, 1.0)
	var armor_mid := Color(0.18, 0.22, 0.31, 1.0)

	# 1. Outer Wing Fins / Nacelles
	_add_poly(_ship_root, PackedVector2Array([
		Vector2(-half_w + 35.0, top_y + 18.0),
		Vector2(-half_w - 44.0, top_y - 26.0),
		Vector2(-half_w - 68.0, top_y - 26.0),
		Vector2(-half_w - 18.0, top_y + 38.0),
	]), armor_dark, -6)
	_add_poly(_ship_root, PackedVector2Array([
		Vector2(-half_w + 45.0, FLOOR_Y - 4.0),
		Vector2(-half_w - 38.0, FLOOR_Y + 36.0),
		Vector2(-half_w - 62.0, FLOOR_Y + 36.0),
		Vector2(-half_w - 12.0, FLOOR_Y + 8.0),
	]), armor_dark, -6)

	# 2. 100% Opaque Layered Metallic Bulkhead Interior + Panoramic Viewport Windows
	var win_top: float = top_y + 18.0
	var win_bot: float = 102.0
	var left_in: float = -half_w + 34.0
	var right_in: float = half_w - 36.0

	_add_poly(_ship_root, PackedVector2Array([
		Vector2(stern_x + 12.0, top_y + 24.0),
		Vector2(left_in, top_y),
		Vector2(left_in, FLOOR_Y),
		Vector2(stern_x + 12.0, FLOOR_Y),
	]), wall_base, -5)
	_add_rect(_ship_root, Rect2(left_in, top_y, right_in - left_in, win_top - top_y), wall_base, -5)
	_add_rect(_ship_root, Rect2(left_in, win_bot, right_in - left_in, FLOOR_Y - win_bot), wall_base, -5)
	_add_rect(_ship_root, Rect2(stern_x + 12.0, FLOOR_Y - 10.0, right_in - (stern_x + 12.0), 10.0), wall_seam, -4)
	_add_rect(_ship_root, Rect2(left_in, top_y, right_in - left_in, 8.0), wall_seam, -4)

	# Framed panoramic viewport windows (let starfield & orbiting planet shine through every bay!)
	var win_count: int = 3 if tier == 1 else (4 if tier == 2 else 5)
	var span_w: float = right_in - left_in
	var win_w: float = 76.0 if tier == 1 else (84.0 if tier == 2 else 88.0)
	var slot_w: float = span_w / float(win_count)
	var cur_x: float = left_in
	for i in range(win_count):
		var wx0: float = left_in + float(i) * slot_w + (slot_w - win_w) * 0.5
		var wx1: float = wx0 + win_w
		if wx0 > cur_x:
			_add_rect(_ship_root, Rect2(cur_x, win_top, wx0 - cur_x, win_bot - win_top), wall_base, -5)
		_add_rect(_ship_root, Rect2(wx0, win_top, win_w, win_bot - win_top), Color(0.03, 0.08, 0.16, 0.22), -4)
		_add_window_frame(Rect2(wx0, win_top, win_w, win_bot - win_top), armor_mid, armor_dark)
		cur_x = wx1
	if cur_x < right_in:
		_add_rect(_ship_root, Rect2(cur_x, win_top, right_in - cur_x, win_bot - win_top), wall_base, -5)

	# Structural vertical bulkhead ribs & recessed overhead ceiling lamps
	var rib_x := left_in + 46.0
	while rib_x < right_in - 20.0:
		_add_rect(_ship_root, Rect2(rib_x, win_bot, 4.0, FLOOR_Y - win_bot), wall_seam, -4)
		_add_rect(_ship_root, Rect2(rib_x + 1.0, win_bot + 2.0, 1.0, FLOOR_Y - win_bot - 14.0), Color(0.20, 0.27, 0.38, 0.55), -3)
		# Recessed overhead lamp + subtle downward light pool
		_add_rect(_ship_root, Rect2(rib_x - 8.0, top_y + 9.0, 20.0, 2.5), Color(accent.r, accent.g, accent.b, 0.65), -3)
		var lpool := Sprite2D.new()
		lpool.texture = Juice.get_glow_tex()
		lpool.material = Juice.get_add_mat()
		lpool.position = Vector2(rib_x + 2.0, top_y + 24.0)
		lpool.scale = Vector2(0.55, 0.32)
		lpool.modulate = Color(accent.r, accent.g, accent.b, 0.12)
		lpool.z_index = -3
		_ship_root.add_child(lpool)
		rib_x += 78.0

	# Floor deck grating ticks
	var tick_x := stern_x + 18.0
	while tick_x < nose_tip_x - 32.0:
		_add_rect(_ship_root, Rect2(tick_x, FLOOR_Y + 3.0, 8.0, 2.0), Color(0.08, 0.11, 0.17, 0.9), 0)
		tick_x += 18.0

	# Sloped Cockpit Nose Windshield & Flight Deck Interior
	var cockpit_poly := PackedVector2Array([
		Vector2(right_in, top_y),
		Vector2(nose_tip_x - 14.0, FLOOR_Y - 18.0),
		Vector2(nose_tip_x - 16.0, FLOOR_Y),
		Vector2(right_in, FLOOR_Y),
	])
	_add_poly(_ship_root, cockpit_poly, Color(0.03, 0.08, 0.16, 0.24), -4)
	_build_cockpit_flight_deck(right_in + 10.0, nose_tip_x - 24.0, accent)

	# 3. Sleek Outer Armor Hull Shell
	_add_poly(_ship_root, PackedVector2Array([
		Vector2(stern_x, FLOOR_Y),
		Vector2(nose_tip_x - 16.0, FLOOR_Y),
		Vector2(nose_tip_x, FLOOR_Y - 12.0),
		Vector2(nose_tip_x - 36.0, FLOOR_Y + 18.0),
		Vector2(-half_w + 20.0, FLOOR_Y + 20.0),
		Vector2(stern_x - 8.0, FLOOR_Y + 10.0),
	]), armor_mid, -1)

	# Floor deck trim strip
	_add_rect(_ship_root, Rect2(stern_x + 6.0, FLOOR_Y, (nose_tip_x - 20.0) - (stern_x + 6.0), 2.5), accent, 0)

	# Dorsal Spine / Roof Armor + Windshield Frame
	_add_poly(_ship_root, PackedVector2Array([
		Vector2(stern_x, top_y + 24.0),
		Vector2(-half_w + 34.0, top_y - 12.0),
		Vector2(half_w - 30.0, top_y - 12.0),
		Vector2(nose_tip_x, FLOOR_Y - 12.0),
		Vector2(nose_tip_x - 14.0, FLOOR_Y - 18.0),
		Vector2(half_w - 36.0, top_y),
		Vector2(-half_w + 34.0, top_y),
		Vector2(stern_x + 12.0, top_y + 24.0),
	]), armor_mid, -1)

	# Stern Engine Housing
	_add_poly(_ship_root, PackedVector2Array([
		Vector2(stern_x - 14.0, top_y + 28.0),
		Vector2(stern_x + 12.0, top_y + 22.0),
		Vector2(stern_x + 12.0, FLOOR_Y + 8.0),
		Vector2(stern_x - 14.0, FLOOR_Y + 2.0),
	]), armor_dark, -1)

	var hull_line := Line2D.new()
	hull_line.width = 2.0
	hull_line.default_color = Color(accent.r, accent.g, accent.b, 0.78)
	hull_line.points = PackedVector2Array([
		Vector2(stern_x + 4.0, top_y + 24.0),
		Vector2(-half_w + 34.0, top_y - 6.0),
		Vector2(half_w - 34.0, top_y - 6.0),
		Vector2(nose_tip_x - 4.0, FLOOR_Y - 12.0),
	])
	hull_line.z_index = 0
	_ship_root.add_child(hull_line)

	if tier >= 2:
		var mast := Line2D.new()
		mast.width = 2.5
		mast.default_color = armor_mid
		mast.points = PackedVector2Array([Vector2(-20.0, top_y - 12.0), Vector2(-34.0, top_y - 32.0)])
		_ship_root.add_child(mast)
		var beacon := Sprite2D.new()
		beacon.texture = Juice.get_glow_tex()
		beacon.material = Juice.get_add_mat()
		beacon.modulate = accent
		beacon.position = Vector2(-34.0, top_y - 32.0)
		beacon.scale = Vector2(0.24, 0.24)
		_ship_root.add_child(beacon)

	# 4. 100% Sealed Invisible Physics Hull (Layer 4 = WorldSolid)
	var hull_body := StaticBody2D.new()
	hull_body.name = "SealedHull"
	hull_body.collision_layer = 4
	_ship_root.add_child(hull_body)

	_add_invisible_box(hull_body, Rect2(-half_w - COLLIDER_THICK, FLOOR_Y, half_w * 2.0 + COLLIDER_THICK * 2.0, COLLIDER_THICK))
	_add_invisible_box(hull_body, Rect2(-half_w - COLLIDER_THICK, top_y - COLLIDER_THICK, half_w * 2.0 + COLLIDER_THICK * 2.0, COLLIDER_THICK))
	_add_invisible_box(hull_body, Rect2(-half_w - COLLIDER_THICK, top_y - COLLIDER_THICK, COLLIDER_THICK, (FLOOR_Y - top_y) + COLLIDER_THICK * 2.0))
	_add_invisible_box(hull_body, Rect2(half_w, top_y - COLLIDER_THICK, COLLIDER_THICK, (FLOOR_Y - top_y) + COLLIDER_THICK * 2.0))

	# 5. Expandable One-Way Catwalks + Support Struts
	if tier == 1:
		_add_catwalk(-65.0, 65.0, 108.0, accent)
	elif tier == 2:
		_add_catwalk(-260.0, -120.0, 108.0, accent)
		_add_catwalk(120.0, 260.0, 108.0, accent)
		_add_catwalk(-90.0, 90.0, 68.0, accent)
	else:
		_add_catwalk(-335.0, -165.0, 108.0, accent)
		_add_catwalk(165.0, 335.0, 108.0, accent)
		_add_catwalk(-135.0, 135.0, 66.0, accent)
		_add_catwalk(-70.0, 70.0, 24.0, accent)

	# 6. Animated CPUParticles2D Stern Thruster Plumes & Nozzle Flares
	var thrusters := 1 if tier == 1 else (2 if tier == 2 else 3)
	for t in range(thrusters):
		var ty := lerpf(top_y + 42.0, FLOOR_Y - 22.0, float(t + 1) / float(thrusters + 1))
		_add_rect(_ship_root, Rect2(stern_x - 24.0, ty - 7.0, 12.0, 14.0), Color(0.24, 0.28, 0.36), 0)

		var flare := Sprite2D.new()
		flare.texture = Juice.get_glow_tex()
		flare.material = Juice.get_add_mat()
		flare.position = Vector2(stern_x - 28.0, ty)
		flare.scale = Vector2(0.53, 0.27)
		flare.modulate = Color(accent.r, accent.g, accent.b, 0.45)
		flare.z_index = 1
		_ship_root.add_child(flare)
		_thruster_flares.append(flare)

		var plume := CPUParticles2D.new()
		plume.texture = Juice.get_orb_tex()
		plume.material = Juice.get_add_mat()
		plume.position = Vector2(stern_x - 25.0, ty)
		plume.amount = 24
		plume.lifetime = 0.38
		plume.direction = Vector2(-1.0, 0.0)
		plume.spread = 14.0
		plume.initial_velocity_min = 65.0
		plume.initial_velocity_max = 115.0
		plume.gravity = Vector2.ZERO
		plume.scale_amount_min = 1.2
		plume.scale_amount_max = 2.0
		plume.scale_amount_curve = Juice.get_shrink_curve()
		var grad := Gradient.new()
		grad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
		grad.colors = PackedColorArray([Color.WHITE, accent, Color(accent.r, accent.g, accent.b, 0.0)])
		plume.color_ramp = grad
		_ship_root.add_child(plume)
		_thruster_plumes.append(plume)

	set_hyperdrive_intensity(_hyperdrive_intensity)

	# 7. Physical Stations Spaced Cleanly Left-to-Right (zero prompt overlap across tiers!)
	var suit_x: float = -162.0 if tier == 1 else (-214.0 if tier == 2 else -268.0)
	var locker_x: float = -68.0 if tier == 1 else (-102.0 if tier == 2 else -136.0)
	var term_x: float = -14.0 if tier == 1 else (-26.0 if tier == 2 else -36.0)
	var nav_x: float = 50.0 if tier == 1 else (62.0 if tier == 2 else 76.0)
	var console_x: float = 118.0 if tier == 1 else (158.0 if tier == 2 else 206.0)
	var warp_x: float = 186.0 if tier == 1 else (236.0 if tier == 2 else 294.0)

	if not is_instance_valid(_suit_bay):
		_suit_bay = Area2D.new()
		_suit_bay.name = "SuitVaultBay"
		_suit_bay.set_script(SCR_SUIT_BAY)
		hub.add_child(_suit_bay)
	_suit_bay.position = Vector2(suit_x, FLOOR_Y)

	if not is_instance_valid(_weapon_locker):
		_weapon_locker = Area2D.new()
		_weapon_locker.name = "WeaponLocker"
		_weapon_locker.set_script(SCR_WEAPON_LOCKER)
		hub.add_child(_weapon_locker)
	_weapon_locker.position = Vector2(locker_x, FLOOR_Y)

	var term := hub.get_node_or_null("ShipTerminal") as Node2D
	if term:
		term.position = Vector2(term_x, FLOOR_Y)

	if not is_instance_valid(_nav_console):
		_nav_console = Area2D.new()
		_nav_console.name = "AstrogationHolotable"
		_nav_console.set_script(SCR_NAV_CONSOLE)
		hub.add_child(_nav_console)
	_nav_console.position = Vector2(nav_x, FLOOR_Y)

	var interact := hub.get_node_or_null("Interact")
	var is_warp_open: bool = interact != null and bool(interact.get("_portal_opened"))
	_build_warp_station(console_x, warp_x, Color(0.28, 1.0, 0.48) if is_warp_open else accent)

	var pad := hub.get_node_or_null("AnimatedSprite2D") as Node2D
	if pad:
		pad.position = Vector2(warp_x, FLOOR_Y - 18.0)

	var interact_col := hub.get_node_or_null("Interact/CollisionShape2D") as Node2D
	if interact_col:
		interact_col.position = Vector2(console_x, FLOOR_Y - 12.0)

	var interact_lbl := hub.get_node_or_null("Interact/Label") as Control
	if interact_lbl:
		interact_lbl.position = Vector2(console_x - 44.0, FLOOR_Y - 40.0)
		interact_lbl.text = "Warp Active ->" if is_warp_open else "[E] Activate Warp Rift"

	var plr := hub.get_node_or_null("Interact/Player") as CharacterBody2D
	if plr:
		plr.velocity = Vector2.ZERO
		if not _initial_spawn_done:
			_initial_spawn_done = true
			plr.position = Vector2(16.0, FLOOR_Y - 16.0)
		else:
			plr.position.x = clampf(plr.position.x, -half_w + 24.0, half_w - 24.0)
			plr.position.y = clampf(minf(plr.position.y, FLOOR_Y - 14.0), top_y + 20.0, FLOOR_Y - 14.0)
		var cam := plr.get_node_or_null("Camera2D") as Camera2D
		if cam:
			cam.limit_left = int(stern_x - 90.0)
			cam.limit_right = int(nose_tip_x + 70.0)
			cam.limit_top = int(top_y - 48.0)
			cam.limit_bottom = int(FLOOR_Y + 96.0)
			cam.reset_smoothing()

	for lname in ["PointLight2D", "PointLight2D2", "PointLight2D3"]:
		var pl := hub.get_node_or_null(lname) as PointLight2D
		if pl:
			pl.color = accent
			pl.energy = 0.55 if tier == 1 else (0.85 if tier == 2 else 1.0)


func _build_cockpit_flight_deck(x0: float, x1: float, accent: Color) -> void:
	var chair_x := x0 + 6.0
	var dash_x := minf(x1 - 12.0, x0 + 24.0)
	# Pilot seat pedestal + backrest
	_add_rect(_ship_root, Rect2(chair_x, FLOOR_Y - 12.0, 9.0, 12.0), Color(0.14, 0.18, 0.25), -2)
	_add_rect(_ship_root, Rect2(chair_x - 2.0, FLOOR_Y - 22.0, 4.0, 16.0), Color(0.18, 0.23, 0.32), -2)
	_add_rect(_ship_root, Rect2(chair_x, FLOOR_Y - 10.0, 10.0, 3.0), Color(0.24, 0.30, 0.40), -2)
	# Angled flight console & tiny radar pips
	_add_poly(_ship_root, PackedVector2Array([
		Vector2(dash_x, FLOOR_Y),
		Vector2(dash_x + 2.0, FLOOR_Y - 15.0),
		Vector2(dash_x + 14.0, FLOOR_Y - 12.0),
		Vector2(dash_x + 16.0, FLOOR_Y),
	]), Color(0.12, 0.17, 0.26), -2)
	_add_rect(_ship_root, Rect2(dash_x + 4.0, FLOOR_Y - 13.0, 5.0, 2.5), Color(0.28, 0.94, 1.0, 0.9), -1)
	_add_rect(_ship_root, Rect2(dash_x + 10.0, FLOOR_Y - 11.5, 2.5, 2.0), accent, -1)
	_add_rect(_ship_root, Rect2(dash_x + 5.0, FLOOR_Y - 8.0, 2.0, 1.5), Color(0.32, 1.0, 0.58, 0.85), -1)


func _build_warp_station(console_x: float, warp_x: float, accent: Color) -> void:
	# Power conduit cable along the floor from console_x to warp_x
	_add_rect(_ship_root, Rect2(console_x, FLOOR_Y - 2.0, warp_x - console_x, 2.0), Color(0.18, 0.25, 0.34), -1)
	_add_rect(_ship_root, Rect2(console_x, FLOOR_Y - 1.5, warp_x - console_x, 1.0), Color(0.28, 0.90, 1.0, 0.65), 0)

	# Amber-black hazard stripes beside the Warp Pad
	for sx in [-28.0, -24.0, 22.0, 26.0]:
		_add_rect(_ship_root, Rect2(warp_x + sx, FLOOR_Y - 2.5, 2.5, 2.5), Color(0.96, 0.72, 0.18, 0.85), 0)

	# Metallic Warp Pad at warp_x flush on FLOOR_Y
	_add_rect(_ship_root, Rect2(warp_x - 20.0, FLOOR_Y - 4.0, 40.0, 4.0), Color(0.18, 0.24, 0.34), 0)
	_add_rect(_ship_root, Rect2(warp_x - 16.0, FLOOR_Y - 4.0, 32.0, 1.5), Color(0.32, 0.94, 1.0, 0.9), 0)

	# Dedicated Warp Control Computer at console_x flush on FLOOR_Y
	var console := Node2D.new()
	console.name = "WarpControlComputer"
	console.position = Vector2(console_x, FLOOR_Y)
	_ship_root.add_child(console)

	_add_rect(console, Rect2(-8.0, -14.0, 16.0, 14.0), Color(0.14, 0.20, 0.29), 0)
	_add_rect(console, Rect2(-6.0, -18.0, 12.0, 7.0), Color(0.20, 0.27, 0.38), 0)
	_add_rect(console, Rect2(-4.0, -16.0, 8.0, 4.0), Color(0.25, 0.92, 1.0), 0)
	var led := ColorRect.new()
	led.name = "WarpStatusLED"
	led.position = Vector2(3.0, -10.0)
	led.size = Vector2(3.0, 3.0)
	led.color = accent
	console.add_child(led)


func _add_window_frame(r: Rect2, col_outer: Color, col_inner: Color) -> void:
	var frame := Line2D.new()
	frame.width = 2.5
	frame.default_color = col_outer
	frame.closed = true
	frame.points = PackedVector2Array([
		r.position,
		Vector2(r.end.x, r.position.y),
		r.end,
		Vector2(r.position.x, r.end.y),
	])
	frame.z_index = -3
	_ship_root.add_child(frame)

	var bevel := Line2D.new()
	bevel.width = 1.0
	bevel.default_color = col_inner
	bevel.closed = true
	bevel.points = PackedVector2Array([
		r.position + Vector2(2, 2),
		Vector2(r.end.x - 2, r.position.y + 2),
		r.end - Vector2(2, 2),
		Vector2(r.position.x + 2, r.end.y - 2),
	])
	bevel.z_index = -3
	_ship_root.add_child(bevel)

	var glare := Line2D.new()
	glare.width = 1.0
	glare.default_color = Color(0.75, 0.92, 1.0, 0.22)
	glare.points = PackedVector2Array([
		r.position + Vector2(6, r.size.y - 5),
		r.position + Vector2(18, 5),
	])
	glare.z_index = -3
	_ship_root.add_child(glare)

	if r.size.y > 70.0:
		var mullions: Array[float] = [58.0]
		if r.size.y > 100.0:
			mullions.append(22.0)
		for my in mullions:
			if my > r.position.y + 8.0 and my < r.end.y - 8.0:
				var mul := Line2D.new()
				mul.width = 2.0
				mul.default_color = col_outer
				mul.points = PackedVector2Array([
					Vector2(r.position.x, my),
					Vector2(r.end.x, my),
				])
				mul.z_index = -3
				_ship_root.add_child(mul)


func _add_rect(parent: Node, r: Rect2, col: Color, z: int) -> void:
	var cr := ColorRect.new()
	cr.position = r.position
	cr.size = r.size
	cr.color = col
	cr.z_index = z
	parent.add_child(cr)


func _add_poly(parent: Node, pts: PackedVector2Array, col: Color, z: int) -> void:
	var p := Polygon2D.new()
	p.polygon = pts
	p.color = col
	p.z_index = z
	parent.add_child(p)


func _add_invisible_box(body: StaticBody2D, rect: Rect2) -> void:
	var cs := CollisionShape2D.new()
	var shp := RectangleShape2D.new()
	shp.size = rect.size
	cs.shape = shp
	cs.position = rect.position + rect.size * 0.5
	body.add_child(cs)


func _add_catwalk(x0: float, x1: float, y: float, accent: Color) -> void:
	var sb := StaticBody2D.new()
	sb.collision_layer = 8 # OneWayPlatforms
	var cs := CollisionShape2D.new()
	var shp := RectangleShape2D.new()
	shp.size = Vector2(x1 - x0, 5.0)
	cs.shape = shp
	cs.one_way_collision = true
	cs.one_way_collision_margin = 4.0
	cs.position = Vector2((x0 + x1) * 0.5, y + 2.5)
	sb.add_child(cs)
	_ship_root.add_child(sb)

	_add_rect(_ship_root, Rect2(x0, y, x1 - x0, 5.0), Color(0.18, 0.22, 0.30), 0)
	_add_rect(_ship_root, Rect2(x0, y, x1 - x0, 1.5), Color(accent.r, accent.g, accent.b, 0.75), 0)

	for sx in [x0 + 6.0, x1 - 6.0]:
		var strut := Line2D.new()
		strut.width = 1.5
		strut.default_color = Color(0.14, 0.18, 0.26, 0.85)
		strut.points = PackedVector2Array([Vector2(sx, y + 5.0), Vector2(sx, FLOOR_Y)])
		strut.z_index = -3
		_ship_root.add_child(strut)
