extends Area2D
## Jedi-Survivor-style Astrogation Holotable:
## Renders a live rotating planet hologram above the ship deck and opens a
## tactical Navigation Center UI. Selecting a new planet triggers a Star Wars
## hyperspace super-speed flight sequence across the Hub & parallax starfield.

const THEME_RES := preload("res://Assets/UI/SciFiTheme.tres")

var _in_range: bool = false
var _ui_open: bool = false
var _jumping: bool = false
var _holo_t: float = 0.0
var _preview_planet: String = "cavern_prime"

var _holo_root: Node2D
var _holo_core: Polygon2D
var _holo_ring1: Line2D
var _holo_ring2: Line2D
var _holo_scan: ColorRect

var _ui_layer: CanvasLayer
var _planet_list: VBoxContainer
var _preview_title: Label
var _preview_desc: Label
var _preview_holo: Control
var _engage_btn: Button
var _prompt: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	collision_layer = 0
	collision_mask = 1
	monitoring = true
	_preview_planet = GlobalScript.selected_planet

	var col := CollisionShape2D.new()
	var shp := RectangleShape2D.new()
	shp.size = Vector2(44, 34)
	col.shape = shp
	col.position = Vector2(0, -16)
	add_child(col)

	_build_holotable_visuals()
	_build_nav_ui()

	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	if not GlobalScript.planet_changed.is_connected(_on_planet_changed):
		GlobalScript.planet_changed.connect(_on_planet_changed)
	_refresh_holo_colors()


func _exit_tree() -> void:
	if GlobalScript.planet_changed.is_connected(_on_planet_changed):
		GlobalScript.planet_changed.disconnect(_on_planet_changed)
	if _jumping:
		AtmosphereManager._scroll_speed = 18.0
		Juice.camera_override = false
		GlobalScript.modal_ui_open = false
		var hub := get_parent()
		if hub:
			var sb := hub.get_node_or_null("HubShipBuilder")
			if sb and sb.has_method("set_hyperdrive_intensity"):
				sb.set_hyperdrive_intensity(0.0)
			if sb and sb.has_method("get_orbit_planet"):
				var op: Node2D = sb.get_orbit_planet()
				if is_instance_valid(op) and sb.has_method("get_orbit_planet_home"):
					op.position = sb.get_orbit_planet_home()
					op.modulate.a = 1.0
	if _ui_open:
		GlobalScript.modal_ui_open = false


func _on_planet_changed(_pid: String) -> void:
	_preview_planet = GlobalScript.selected_planet
	_refresh_holo_colors()


func _build_holotable_visuals() -> void:
	# Sleek metallic holotable pedestal flush on y = 0 (FLOOR_Y)
	var base := ColorRect.new()
	base.position = Vector2(-14, -10)
	base.size = Vector2(28, 10)
	base.color = Color(0.14, 0.20, 0.29)
	add_child(base)

	var top_rim := ColorRect.new()
	top_rim.position = Vector2(-16, -12)
	top_rim.size = Vector2(32, 3)
	top_rim.color = Color(0.24, 0.34, 0.46)
	add_child(top_rim)

	var emitter := ColorRect.new()
	emitter.position = Vector2(-10, -13)
	emitter.size = Vector2(20, 2)
	emitter.color = Color(0.35, 0.96, 1.0)
	add_child(emitter)

	# Hologram projection cone
	var cone := Polygon2D.new()
	cone.color = Color(0.25, 0.88, 1.0, 0.14)
	cone.material = Juice.get_add_mat()
	cone.polygon = PackedVector2Array([Vector2(-9, -13), Vector2(9, -13), Vector2(18, -38), Vector2(-18, -38)])
	add_child(cone)

	# Floating 3D-illusion planet hologram
	_holo_root = Node2D.new()
	_holo_root.position = Vector2(0, -32)
	add_child(_holo_root)

	_holo_core = Polygon2D.new()
	_holo_core.material = Juice.get_add_mat()
	var pts := PackedVector2Array()
	for i in range(16):
		var a := float(i) * (TAU / 16.0)
		pts.append(Vector2(cos(a) * 9.0, sin(a) * 9.0))
	_holo_core.polygon = pts
	_holo_root.add_child(_holo_core)

	_holo_ring1 = Line2D.new()
	_holo_ring1.width = 1.2
	_holo_ring1.closed = true
	_holo_ring1.material = Juice.get_add_mat()
	var rpts := PackedVector2Array()
	for i in range(20):
		var a := float(i) * (TAU / 20.0)
		rpts.append(Vector2(cos(a) * 14.0, sin(a) * 4.5))
	_holo_ring1.points = rpts
	_holo_ring1.rotation = -0.25
	_holo_root.add_child(_holo_ring1)

	_holo_ring2 = Line2D.new()
	_holo_ring2.width = 1.0
	_holo_ring2.closed = true
	_holo_ring2.material = Juice.get_add_mat()
	var rpts2 := PackedVector2Array()
	for i in range(16):
		var a := float(i) * (TAU / 16.0)
		rpts2.append(Vector2(cos(a) * 9.5, sin(a) * 9.5))
	_holo_ring2.points = rpts2
	_holo_root.add_child(_holo_ring2)

	_holo_scan = ColorRect.new()
	_holo_scan.position = Vector2(-10, -2)
	_holo_scan.size = Vector2(20, 1.5)
	_holo_scan.color = Color(0.8, 1.0, 1.0, 0.55)
	_holo_root.add_child(_holo_scan)

	_prompt = Label.new()
	_prompt.text = "[E] ASTROGATION"
	_prompt.position = Vector2(-46, -56)
	_prompt.size = Vector2(92, 14)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.add_theme_font_size_override("font_size", 7)
	_prompt.add_theme_color_override("font_color", Color(0.45, 0.96, 1.0))
	_prompt.visible = false
	add_child(_prompt)


func _refresh_holo_colors() -> void:
	var pdef: Dictionary = GlobalScript.PLANET_DEFS.get(GlobalScript.selected_planet, {})
	var col: Color = pdef.get("color", Color(0.35, 0.92, 1.0))
	if _holo_core:
		_holo_core.color = Color(col.r, col.g, col.b, 0.55)
	if _holo_ring1:
		_holo_ring1.default_color = Color(col.r, col.g, col.b, 0.85)
	if _holo_ring2:
		_holo_ring2.default_color = Color(col.r, col.g, col.b, 0.45)


func _process(delta: float) -> void:
	_holo_t += delta
	if not get_tree().paused and _holo_root:
		_holo_root.position.y = -32.0 + sin(_holo_t * 2.4) * 1.8
		if _holo_ring1:
			_holo_ring1.rotation = -0.25 + sin(_holo_t * 1.2) * 0.12
		if _holo_ring2:
			_holo_ring2.scale.x = 0.35 + 0.65 * absf(cos(_holo_t * 1.6))
		if _holo_scan:
			_holo_scan.position.y = fmod(_holo_t * 14.0, 18.0) - 9.0
	if _ui_open and _preview_holo:
		_preview_holo.queue_redraw()


func _build_nav_ui() -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.layer = 85
	_ui_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	_ui_layer.visible = false
	add_child(_ui_layer)

	var root_ctrl := Control.new()
	root_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_ctrl.theme = THEME_RES
	_ui_layer.add_child(root_ctrl)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.01, 0.03, 0.07, 0.72)
	root_ctrl.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_ctrl.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(384, 214)
	center.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	panel.add_child(margin)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	margin.add_child(col)

	# Header
	var hdr := HBoxContainer.new()
	col.add_child(hdr)
	var title := Label.new()
	title.text = "ASTROGATION HOLOTABLE // GALAXY NAV"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_override("font", load("res://Assets/UI/Fonts/SciFiDisplay.tres"))
	title.add_theme_font_size_override("font_size", 9)
	title.add_theme_color_override("font_color", Color(0.45, 0.96, 1.0))
	hdr.add_child(title)

	var close_btn := Button.new()
	close_btn.text = "CLOSE [ESC]"
	close_btn.add_theme_font_size_override("font_size", 7)
	close_btn.pressed.connect(close_nav)
	hdr.add_child(close_btn)

	# Split: Left Scrollable Planet List | Right Live Hologram Preview
	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 10)
	col.add_child(split)

	var list_scroll := ScrollContainer.new()
	list_scroll.custom_minimum_size = Vector2(162, 152)
	list_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	split.add_child(list_scroll)

	_planet_list = VBoxContainer.new()
	_planet_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_planet_list.add_theme_constant_override("separation", 3)
	list_scroll.add_child(_planet_list)

	var right_box := VBoxContainer.new()
	right_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_box.add_theme_constant_override("separation", 4)
	split.add_child(right_box)

	_preview_holo = Control.new()
	_preview_holo.custom_minimum_size = Vector2(170, 92)
	_preview_holo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_preview_holo.draw.connect(_draw_preview_hologram)
	right_box.add_child(_preview_holo)

	_preview_title = Label.new()
	_preview_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_preview_title.add_theme_font_override("font", load("res://Assets/UI/Fonts/SciFiDisplay.tres"))
	_preview_title.add_theme_font_size_override("font_size", 8)
	right_box.add_child(_preview_title)

	_preview_desc = Label.new()
	_preview_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_preview_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_preview_desc.add_theme_font_size_override("font_size", 7)
	_preview_desc.add_theme_color_override("font_color", Color(0.75, 0.84, 0.94))
	right_box.add_child(_preview_desc)

	_engage_btn = Button.new()
	_engage_btn.add_theme_font_size_override("font_size", 8)
	_engage_btn.pressed.connect(_on_engage_pressed)
	right_box.add_child(_engage_btn)


func _draw_preview_hologram() -> void:
	if not _preview_holo:
		return
	var sz := _preview_holo.size
	var c := sz * 0.5 + Vector2(0, 2)
	var pdef: Dictionary = GlobalScript.PLANET_DEFS.get(_preview_planet, {})
	var col: Color = pdef.get("color", Color(0.35, 0.92, 1.0))
	var unlocked: bool = GlobalScript.is_planet_unlocked(_preview_planet)
	if not unlocked:
		col = col.lerp(Color(0.5, 0.52, 0.6), 0.65)

	# Emitter base & projection beam
	_preview_holo.draw_line(Vector2(c.x - 24, sz.y - 4), Vector2(c.x + 24, sz.y - 4), Color(col.r, col.g, col.b, 0.8), 2.0)
	_preview_holo.draw_colored_polygon(PackedVector2Array([
		Vector2(c.x - 16, sz.y - 4), Vector2(c.x + 16, sz.y - 4),
		Vector2(c.x + 36, c.y - 26), Vector2(c.x - 36, c.y - 26)
	]), Color(col.r, col.g, col.b, 0.08))

	# Planet sphere + rotating latitude/longitude hologram rings
	var r := 24.0
	_preview_holo.draw_circle(c, r, Color(col.r, col.g, col.b, 0.22))
	_preview_holo.draw_arc(c, r, 0.0, TAU, 32, Color(col.r, col.g, col.b, 0.92), 1.6)

	var spin := _holo_t * 1.4
	for offset_m in [-0.55, 0.0, 0.55]:
		var m_pts := PackedVector2Array()
		for i in range(25):
			var a := float(i) * (TAU / 24.0)
			var rx := cos(a) * r * cos(spin + offset_m)
			var ry := sin(a) * r
			m_pts.append(c + Vector2(rx, ry))
		_preview_holo.draw_polyline(m_pts, Color(col.r, col.g, col.b, 0.45), 1.0)

	# Equatorial orbital ring
	var orbit_pts := PackedVector2Array()
	for i in range(33):
		var a := float(i) * (TAU / 32.0)
		var pt := Vector2(cos(a) * 36.0, sin(a) * 9.0).rotated(-0.22)
		orbit_pts.append(c + pt)
	_preview_holo.draw_polyline(orbit_pts, Color(0.85, 0.98, 1.0, 0.72), 1.2)

	# Scanline sweep
	var sy := c.y - r + fmod(_holo_t * 28.0, r * 2.0)
	_preview_holo.draw_line(Vector2(c.x - r, sy), Vector2(c.x + r, sy), Color(1.0, 1.0, 1.0, 0.42), 1.2)

	if not unlocked:
		var lock_col := Color(1.0, 0.36, 0.38, 0.72)
		_preview_holo.draw_arc(c, r + 3.0, 0.0, TAU, 32, lock_col, 1.6)
		_preview_holo.draw_line(c + Vector2(-12, -12), c + Vector2(12, 12), lock_col, 2.2)
		_preview_holo.draw_line(c + Vector2(12, -12), c + Vector2(-12, 12), lock_col, 2.2)


func _rebuild_nav_ui() -> void:
	for ch in _planet_list.get_children():
		_planet_list.remove_child(ch)
		ch.queue_free()

	if GlobalScript.is_planet_wip(_preview_planet):
		_preview_planet = GlobalScript.selected_planet

	for pid in GlobalScript.PLANET_DEFS.keys():
		var pdef: Dictionary = GlobalScript.PLANET_DEFS[pid]
		var btn := Button.new()
		btn.add_theme_font_size_override("font_size", 7)
		var is_wip: bool = GlobalScript.is_planet_wip(pid)
		var is_unlocked: bool = GlobalScript.is_planet_unlocked(pid)
		var is_cleared: bool = pid in GlobalScript.defeated_planets
		var is_cur: bool = GlobalScript.selected_planet == pid
		var is_sel: bool = _preview_planet == pid
		if is_wip:
			btn.text = "%s — LOCKED" % String(pdef["name"])
			btn.disabled = true
			btn.focus_mode = Control.FOCUS_NONE
			btn.add_theme_color_override("font_color", Color(0.45, 0.48, 0.54, 0.65))
			btn.add_theme_color_override("font_disabled_color", Color(0.45, 0.48, 0.54, 0.65))
		elif not is_unlocked:
			btn.text = "[LOCKED] %s" % String(pdef["name"])
			btn.add_theme_color_override("font_color", Color(0.56, 0.58, 0.66, 0.85))
			if is_sel:
				btn.text = "> " + btn.text
			btn.pressed.connect(func():
				_preview_planet = pid
				_rebuild_nav_ui()
			)
		else:
			var label_txt: String = ("%s *" % String(pdef["name"])) if is_cur else String(pdef["name"])
			if is_cleared:
				label_txt += " [CLEAR]"
			btn.text = ("> " + label_txt) if is_sel else label_txt
			btn.add_theme_color_override("font_color", pdef["color"])
			btn.pressed.connect(func():
				_preview_planet = pid
				_rebuild_nav_ui()
			)
		_planet_list.add_child(btn)

	var cur_def: Dictionary = GlobalScript.PLANET_DEFS.get(_preview_planet, {})
	var tier: int = int(cur_def.get("tier", 1))
	var gmult: float = float(cur_def.get("gold_mult", 1.0))
	if not GlobalScript.is_planet_unlocked(_preview_planet):
		var prereq_id := GlobalScript.get_planet_prerequisite(_preview_planet)
		var prereq_def: Dictionary = GlobalScript.PLANET_DEFS.get(prereq_id, {})
		var prev_name: String = String(prereq_def.get("name", "PREVIOUS SECTOR"))
		_preview_title.text = "[LOCKED] " + String(cur_def.get("name", "")).to_upper()
		_preview_title.add_theme_color_override("font_color", Color(0.68, 0.70, 0.78))
		_preview_desc.text = "Defeat the Boss of %s to unlock this sector.\nTier %d · x%.2f Gold" % [prev_name, tier, gmult]
		_engage_btn.text = "BEAT %s BOSS" % prev_name.to_upper()
		_engage_btn.disabled = true
	else:
		var cleared_tag := " [BOSS DEFEATED]" if (_preview_planet in GlobalScript.defeated_planets) else ""
		_preview_title.text = String(cur_def.get("name", "")).to_upper()
		_preview_title.add_theme_color_override("font_color", cur_def.get("color", Color.WHITE))
		_preview_desc.text = "%s\nTier %d · x%.2f Gold%s" % [String(cur_def.get("desc", "")), tier, gmult, cleared_tag]
		if _preview_planet == GlobalScript.selected_planet:
			_engage_btn.text = "CURRENTLY IN ORBIT"
			_engage_btn.disabled = true
		else:
			_engage_btn.text = "ENGAGE HYPERDRIVE ->"
			_engage_btn.disabled = false


func _on_engage_pressed() -> void:
	var target := _preview_planet
	if GlobalScript.is_planet_wip(target) or not GlobalScript.is_planet_unlocked(target):
		AudioManager.play_sfx("ui_error", 0.02)
		return
	if target == GlobalScript.selected_planet:
		return
	close_nav()
	_play_hyperspace_jump(target)


func _play_hyperspace_jump(target_planet: String) -> void:
	if _jumping:
		return
	var hub := get_parent()
	if not hub or not is_inside_tree():
		return
	_jumping = true
	GlobalScript.modal_ui_open = true
	Juice.camera_override = true

	var sb := hub.get_node_or_null("HubShipBuilder")
	var ship_root: Node2D = sb.get_ship_root() if sb and sb.has_method("get_ship_root") else null
	var orbit_planet: Node2D = sb.get_orbit_planet() if sb and sb.has_method("get_orbit_planet") else null
	var ship_center: Vector2 = sb.get_ship_center() if sb and sb.has_method("get_ship_center") else Vector2(0.0, 96.0)
	var planet_home: Vector2 = sb.get_orbit_planet_home() if sb and sb.has_method("get_orbit_planet_home") else Vector2(ship_center.x, 1178.0)

	var plr := get_tree().get_first_node_in_group("player") as CharacterBody2D
	var cam: Camera2D = plr.get_node_or_null("Camera2D") as Camera2D if plr else null
	var prev_zoom: Vector2 = cam.zoom if cam else Vector2.ONE
	var prev_offset: Vector2 = cam.offset if cam else Vector2.ZERO
	var prev_limits := Rect2i(0, 0, 0, 0)
	if cam:
		prev_limits = Rect2i(cam.limit_left, cam.limit_top, cam.limit_right, cam.limit_bottom)
		# Widen limits during exterior pull-back so the entire starship frames cleanly
		cam.limit_left = -2000
		cam.limit_right = 2000
		cam.limit_top = -1200
		cam.limit_bottom = 1200
	if plr:
		plr.set_physics_process(false)
		plr.velocity = Vector2.ZERO

	var prev_scroll_speed := AtmosphereManager._scroll_speed

	# Phase 1: Exterior camera pull-back & stern engine spool (0.55s)
	AudioManager.play_sfx("portal_unlock", 0.04)
	Juice.shake(0.14)
	var tier: int = GlobalScript.ship_tier
	var z_val: float = 0.56 if tier == 1 else (0.50 if tier == 2 else 0.44)
	var jump_zoom := Vector2(z_val, z_val)
	var focus_pos: Vector2 = ship_center + Vector2(0.0, 22.0)
	var target_offset: Vector2 = (focus_pos - cam.global_position) if cam else Vector2.ZERO
	var spool_t := 0.0
	var spool_dur := 0.55
	while spool_t < spool_dur and is_inside_tree():
		spool_t += get_process_delta_time()
		var k := clampf(spool_t / spool_dur, 0.0, 1.0)
		var ease_k := k * k * (3.0 - 2.0 * k)
		if cam:
			cam.zoom = prev_zoom.lerp(jump_zoom, ease_k)
			cam.offset = prev_offset.lerp(target_offset, ease_k) + Juice.get_shake_offset()
		if sb and sb.has_method("set_hyperdrive_intensity"):
			sb.set_hyperdrive_intensity(ease_k * 0.55)
		await get_tree().process_frame

	# Build horizontal 2D side-view star-streak layers (RIGHT -> LEFT)
	var bg_streaks_root := Node2D.new()
	bg_streaks_root.name = "HyperspaceBGStreaks"
	bg_streaks_root.z_index = -12 # Behind ship hull, visible through all windows & cockpit
	hub.add_child(bg_streaks_root)

	var fg_streaks_root := Node2D.new()
	fg_streaks_root.name = "HyperspaceFGStreaks"
	fg_streaks_root.z_index = 8 # Faint outer slipstream passing top/bottom of hull
	hub.add_child(fg_streaks_root)

	var streaks: Array[Dictionary] = []
	for _i in range(65):
		var l := Line2D.new()
		l.width = randf_range(0.9, 2.0)
		var sc := randf()
		l.default_color = Color(0.96, 0.99, 1.0, 0.85) if sc < 0.45 else (Color(0.52, 0.90, 1.0, 0.78) if sc < 0.82 else Color(0.76, 0.82, 1.0, 0.65))
		bg_streaks_root.add_child(l)
		streaks.append({
			"node": l,
			"x": randf_range(focus_pos.x - 760.0, focus_pos.x + 760.0),
			"y": randf_range(focus_pos.y - 360.0, focus_pos.y + 360.0),
			"spd": randf_range(900.0, 1800.0),
			"len_mult": randf_range(0.75, 1.25),
		})
	for _j in range(16):
		var l2 := Line2D.new()
		l2.width = randf_range(1.0, 1.8)
		l2.default_color = Color(0.65, 0.94, 1.0, 0.24)
		fg_streaks_root.add_child(l2)
		var is_top := randf() < 0.5
		var sy := randf_range(focus_pos.y - 320.0, focus_pos.y - 120.0) if is_top else randf_range(focus_pos.y + 110.0, focus_pos.y + 320.0)
		streaks.append({
			"node": l2,
			"x": randf_range(focus_pos.x - 760.0, focus_pos.x + 760.0),
			"y": sy,
			"spd": randf_range(1200.0, 1950.0),
			"len_mult": randf_range(0.9, 1.35),
		})

	var flash_layer := CanvasLayer.new()
	flash_layer.layer = 92
	hub.add_child(flash_layer)
	var flash := ColorRect.new()
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.color = Color(0.62, 0.94, 1.0, 0.0)
	flash_layer.add_child(flash)

	# Phase 2: Horizontal side-view hyperspace burn (1.25s)
	AudioManager.play_sfx("jetpack_dash")
	Juice.shake(0.28)
	var exit_x: float = planet_home.x - 1650.0
	var enter_x: float = planet_home.x + 1650.0
	var drop_y: float = planet_home.y + 140.0
	var swapped := false
	var jump_t := 0.0
	var jump_dur := 1.25
	var orig_ship_x := ship_root.position.x if is_instance_valid(ship_root) else 0.0
	while jump_t < jump_dur and is_inside_tree():
		var dt := get_process_delta_time()
		jump_t += dt
		var k := clampf(jump_t / jump_dur, 0.0, 1.0)
		var thrust := 1.0 if k < 0.85 else lerpf(1.0, 0.65, (k - 0.85) / 0.15)
		if sb and sb.has_method("set_hyperdrive_intensity"):
			sb.set_hyperdrive_intensity(lerpf(0.55, 1.0, minf(k * 3.0, 1.0)) * thrust)
		AtmosphereManager._scroll_speed = lerpf(prev_scroll_speed, 1450.0, sin(minf(k, 1.0) * PI * 0.65))
		var slen := lerpf(8.0, 160.0, sin(k * PI * 0.72))
		for s in streaks:
			var l: Line2D = s["node"]
			var nx: float = float(s["x"]) - float(s["spd"]) * dt * (0.45 + 0.85 * sin(k * PI * 0.65))
			if nx < focus_pos.x - 800.0:
				nx = focus_pos.x + 720.0 + randf_range(0.0, 180.0)
			s["x"] = nx
			var cur_len := slen * float(s["len_mult"])
			l.points = PackedVector2Array([Vector2(nx, float(s["y"])), Vector2(nx + cur_len, float(s["y"]))])
		# Forward horizontal lunge on the hull
		if is_instance_valid(ship_root):
			ship_root.position.x = orig_ship_x + sin(k * PI) * 16.0
		if cam:
			cam.offset = target_offset + Juice.get_shake_offset()
		# Slide old massive planet rapidly left and down, fading out before swap at t = 0.60
		if not swapped:
			if is_instance_valid(orbit_planet):
				var t_out := clampf(k / 0.58, 0.0, 1.0)
				var ease_in := t_out * t_out
				orbit_planet.position = planet_home.lerp(Vector2(exit_x, drop_y), ease_in)
				orbit_planet.modulate.a = 1.0 - smoothstep(0.75, 1.0, t_out)
			if k >= 0.60:
				swapped = true
				GlobalScript.select_planet(target_planet)
				if sb and sb.has_method("set_displayed_planet"):
					sb.set_displayed_planet(target_planet)
				if is_instance_valid(orbit_planet):
					orbit_planet.position = Vector2(enter_x, drop_y)
					orbit_planet.modulate.a = 0.0
		await get_tree().process_frame

	# Ensure planet swapped even if frame skipped past 0.60
	if not swapped:
		GlobalScript.select_planet(target_planet)
		if sb and sb.has_method("set_displayed_planet"):
			sb.set_displayed_planet(target_planet)
		if is_instance_valid(orbit_planet):
			orbit_planet.position = Vector2(enter_x, drop_y)
			orbit_planet.modulate.a = 0.0

	# Phase 3: Deceleration, orbital arrival & smooth camera return (0.65s)
	flash.color.a = 0.38
	var decel_t := 0.0
	var decel_dur := 0.65
	while decel_t < decel_dur and is_inside_tree():
		var dt := get_process_delta_time()
		decel_t += dt
		var k := clampf(decel_t / decel_dur, 0.0, 1.0)
		var ease_out := 1.0 - pow(1.0 - k, 3.0)
		flash.color.a = 0.38 * (1.0 - ease_out)
		AtmosphereManager._scroll_speed = lerpf(1450.0, prev_scroll_speed, ease_out)
		if sb and sb.has_method("set_hyperdrive_intensity"):
			sb.set_hyperdrive_intensity(1.0 - ease_out)
		if is_instance_valid(orbit_planet):
			orbit_planet.position = Vector2(enter_x, drop_y).lerp(planet_home, ease_out)
			orbit_planet.modulate.a = smoothstep(0.0, 0.28, ease_out)
		if is_instance_valid(ship_root):
			ship_root.position.x = orig_ship_x
		var slen_out := lerpf(110.0, 3.0, ease_out)
		for s in streaks:
			var l: Line2D = s["node"]
			var nx: float = float(s["x"]) - float(s["spd"]) * dt * (1.0 - ease_out * 0.9)
			s["x"] = nx
			l.default_color.a = maxf(0.0, (1.0 - ease_out) * 0.85)
			l.points = PackedVector2Array([Vector2(nx, float(s["y"])), Vector2(nx + slen_out * float(s["len_mult"]), float(s["y"]))])
		if cam:
			cam.zoom = jump_zoom.lerp(prev_zoom, ease_out)
			cam.offset = target_offset.lerp(prev_offset, ease_out) + Juice.get_shake_offset()
		await get_tree().process_frame

	if is_instance_valid(bg_streaks_root):
		bg_streaks_root.queue_free()
	if is_instance_valid(fg_streaks_root):
		fg_streaks_root.queue_free()
	if is_instance_valid(flash_layer):
		flash_layer.queue_free()
	if is_instance_valid(orbit_planet):
		orbit_planet.position = planet_home
		orbit_planet.modulate.a = 1.0
	if is_instance_valid(ship_root):
		ship_root.position.x = orig_ship_x
	if sb and sb.has_method("set_hyperdrive_intensity"):
		sb.set_hyperdrive_intensity(0.0)
	AtmosphereManager._scroll_speed = prev_scroll_speed
	if cam:
		cam.zoom = prev_zoom
		cam.offset = prev_offset
		cam.limit_left = prev_limits.position.x
		cam.limit_top = prev_limits.position.y
		cam.limit_right = prev_limits.size.x
		cam.limit_bottom = prev_limits.size.y
	if is_instance_valid(plr):
		plr.set_physics_process(true)
	Juice.camera_override = false
	GlobalScript.modal_ui_open = false
	_jumping = false

	# Sleek arrival HUD toast
	var hud := get_node_or_null("/root/HUD")
	var pdef: Dictionary = GlobalScript.PLANET_DEFS.get(target_planet, {})
	if hud and hud.has_method("_show_toast"):
		var pname: String = str(pdef.get("name", target_planet)).to_upper()
		var pcol: Color = pdef.get("color", Color(0.45, 0.96, 1.0))
		var ptex: Texture2D = load("res://Assets/UI/icons/sector_planet.png") as Texture2D
		hud._show_toast(pname, pcol, ptex)


func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player"):
		_in_range = true
		if _prompt and not _ui_open:
			_prompt.visible = true


func _on_body_exited(body: Node) -> void:
	if body.is_in_group("player"):
		_in_range = false
		if _prompt:
			_prompt.visible = false


func _input(event: InputEvent) -> void:
	if _jumping:
		return
	if _ui_open:
		if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			close_nav()
		return
	if GlobalScript.modal_ui_open or get_tree().paused or SceneTransition.is_transitioning:
		return
	if _in_range and event.is_action_pressed("interact") and not event.is_echo():
		get_viewport().set_input_as_handled()
		open_nav()


func open_nav() -> void:
	_ui_open = true
	GlobalScript.modal_ui_open = true
	_preview_planet = GlobalScript.selected_planet
	if _prompt:
		_prompt.visible = false
	_rebuild_nav_ui()
	_ui_layer.visible = true
	get_tree().paused = true


func close_nav() -> void:
	_ui_open = false
	GlobalScript.modal_ui_open = false
	_ui_layer.visible = false
	get_tree().paused = false
	if _in_range and _prompt:
		_prompt.visible = true
