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
		GlobalScript.modal_ui_open = false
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
	if _holo_root:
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
	panel.custom_minimum_size = Vector2(360, 195)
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

	# Split: Left Planet List | Right Live Hologram Preview
	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 10)
	col.add_child(split)

	_planet_list = VBoxContainer.new()
	_planet_list.custom_minimum_size = Vector2(145, 0)
	_planet_list.add_theme_constant_override("separation", 5)
	split.add_child(_planet_list)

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


func _rebuild_nav_ui() -> void:
	for ch in _planet_list.get_children():
		_planet_list.remove_child(ch)
		ch.queue_free()

	for pid in GlobalScript.PLANET_DEFS.keys():
		var pdef: Dictionary = GlobalScript.PLANET_DEFS[pid]
		var btn := Button.new()
		btn.add_theme_font_size_override("font_size", 8)
		var is_cur: bool = GlobalScript.selected_planet == pid
		var is_sel: bool = _preview_planet == pid
		btn.text = ("%s *" % pdef["name"]) if is_cur else str(pdef["name"])
		btn.add_theme_color_override("font_color", pdef["color"])
		if is_sel:
			btn.text = "> " + btn.text
		btn.pressed.connect(func():
			_preview_planet = pid
			_rebuild_nav_ui()
		)
		_planet_list.add_child(btn)

	var cur_def: Dictionary = GlobalScript.PLANET_DEFS.get(_preview_planet, {})
	_preview_title.text = str(cur_def.get("name", "")).to_upper()
	_preview_title.add_theme_color_override("font_color", cur_def.get("color", Color.WHITE))
	_preview_desc.text = str(cur_def.get("desc", ""))

	if _preview_planet == GlobalScript.selected_planet:
		_engage_btn.text = "CURRENTLY IN ORBIT"
		_engage_btn.disabled = true
	else:
		_engage_btn.text = "ENGAGE HYPERDRIVE ->"
		_engage_btn.disabled = false


func _on_engage_pressed() -> void:
	var target := _preview_planet
	if target == GlobalScript.selected_planet:
		return
	close_nav()
	_play_hyperspace_jump(target)


func _play_hyperspace_jump(target_planet: String) -> void:
	if _jumping:
		return
	_jumping = true
	GlobalScript.modal_ui_open = true

	var plr := get_tree().get_first_node_in_group("player") as CharacterBody2D
	if plr:
		plr.set_physics_process(false)

	AudioManager.play_sfx("jetpack_dash")
	Juice.shake(0.28)

	# Boost Hub space parallax speed for super-speed rush
	var prev_speed := AtmosphereManager._scroll_speed
	AtmosphereManager._scroll_speed = 920.0

	# Build Star Wars Hyperspace star-streak overlay
	var fx_layer := CanvasLayer.new()
	fx_layer.layer = 95
	get_tree().current_scene.add_child(fx_layer)

	var fx_root := Control.new()
	fx_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	fx_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx_layer.add_child(fx_root)

	var lines: Array[Dictionary] = []
	var vp := Vector2(480, 270)
	var center := vp * 0.5
	for _i in range(56):
		var ang := randf() * TAU
		var dist := randf_range(12.0, 140.0)
		var l := Line2D.new()
		l.width = randf_range(1.0, 2.2)
		l.default_color = Color(0.65, 0.94, 1.0, 0.85) if randf() < 0.7 else Color.WHITE
		fx_root.add_child(l)
		lines.append({"node": l, "ang": ang, "dist": dist, "spd": randf_range(380.0, 760.0)})

	var flash := ColorRect.new()
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.color = Color(0.75, 0.96, 1.0, 0.0)
	fx_root.add_child(flash)

	# Animate star streaks stretching outward over 1.35s
	var elapsed := 0.0
	var dur := 1.35
	while elapsed < dur and is_inside_tree():
		var dt := get_process_delta_time()
		elapsed += dt
		var t := clampf(elapsed / dur, 0.0, 1.0)
		var streak_len := lerpf(4.0, 95.0, t * t)
		for item in lines:
			var l: Line2D = item["node"]
			var ang: float = item["ang"]
			var d: float = item["dist"] + float(item["spd"]) * elapsed * (0.4 + 1.4 * t)
			d = fmod(d, 260.0) + 10.0
			var dir := Vector2(cos(ang), sin(ang))
			l.points = PackedVector2Array([center + dir * d, center + dir * (d + streak_len)])
		if t > 0.78:
			flash.color.a = ((t - 0.78) / 0.22) * 0.88
		await get_tree().process_frame

	# Switch planet at peak hyperspace flash
	GlobalScript.select_planet(target_planet)
	AtmosphereManager._scroll_speed = prev_speed

	# Fade flash out cleanly on arrival
	if is_instance_valid(flash):
		var tw := flash.create_tween()
		tw.tween_property(flash, "color:a", 0.0, 0.35)
		await tw.finished
	if is_instance_valid(fx_layer):
		fx_layer.queue_free()

	if is_instance_valid(plr):
		plr.set_physics_process(true)
	GlobalScript.modal_ui_open = false
	_jumping = false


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
