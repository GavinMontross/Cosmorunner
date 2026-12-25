extends Area2D
## Physical Armored Weapon Locker / Gun Wall flush on FLOOR_Y (y = 0).
## Displays all 4 weapons on a 2x2 magnetic rack; pressing [E] opens a dedicated
## Weapon Locker modal with crisp icons and DMG/RATE/CRIT stat bars.

const THEME_RES := preload("res://Assets/UI/SciFiTheme.tres")
const DISPLAY_FONT: Font = preload("res://Assets/UI/Fonts/SciFiDisplay.tres")
const TEX_VAULT := preload("res://Assets/UI/icons/vault_bank.png")

var _in_range: bool = false
var _ui_open: bool = false
var _prompt: Label
var _mounts: Array[Dictionary] = []

var _ui_layer: CanvasLayer
var _bank_lbl: Label
var _list_col: VBoxContainer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	collision_layer = 0
	collision_mask = 1
	monitoring = true

	var col := CollisionShape2D.new()
	var shp := RectangleShape2D.new()
	shp.size = Vector2(36, 32)
	col.shape = shp
	col.position = Vector2(0, -16)
	add_child(col)

	_build_locker_visuals()
	_build_modal_ui()
	_refresh_rack()

	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	if not GlobalScript.weapon_changed.is_connected(_on_weapon_or_tier_changed):
		GlobalScript.weapon_changed.connect(_on_weapon_or_tier_changed)
	if not GlobalScript.ship_upgraded.is_connected(_on_ship_upgraded):
		GlobalScript.ship_upgraded.connect(_on_ship_upgraded)
	if not GlobalScript.bank_changed.is_connected(_on_bank_changed):
		GlobalScript.bank_changed.connect(_on_bank_changed)


func _exit_tree() -> void:
	if GlobalScript.weapon_changed.is_connected(_on_weapon_or_tier_changed):
		GlobalScript.weapon_changed.disconnect(_on_weapon_or_tier_changed)
	if GlobalScript.ship_upgraded.is_connected(_on_ship_upgraded):
		GlobalScript.ship_upgraded.disconnect(_on_ship_upgraded)
	if GlobalScript.bank_changed.is_connected(_on_bank_changed):
		GlobalScript.bank_changed.disconnect(_on_bank_changed)
	if _ui_open:
		GlobalScript.modal_ui_open = false


func _on_weapon_or_tier_changed(_wid: String) -> void:
	_refresh_rack()


func _on_ship_upgraded(_tier: int) -> void:
	_refresh_rack()
	if _ui_open:
		_rebuild_modal()


func _on_bank_changed(_amt: int) -> void:
	if _ui_open:
		_rebuild_modal()


func _get_weapon_tex(wid: String) -> Texture2D:
	var p := "res://Assets/UI/icons/weapons/%s.png" % wid
	return load(p) as Texture2D if ResourceLoader.exists(p) else null


func _build_locker_visuals() -> void:
	# Steel cabinet 44x34 flush on y = 0
	_add_rect(self, Rect2(-22, -34, 44, 34), Color(0.11, 0.15, 0.22), -2)
	_add_rect(self, Rect2(-22, -34, 44, 3), Color(0.22, 0.30, 0.42), -1)
	_add_rect(self, Rect2(-22, -3, 44, 3), Color(0.18, 0.25, 0.36), -1)
	# Hazard stripe trim on pedestal
	for sx in [-18, -10, -2, 6, 14]:
		_add_rect(self, Rect2(sx, -2.5, 4, 2), Color(0.95, 0.72, 0.18, 0.8), 0)
	# Dark pegboard recess
	_add_rect(self, Rect2(-19, -30, 38, 25), Color(0.04, 0.06, 0.11), -1)
	# Cyan overhead rack lamp
	_add_rect(self, Rect2(-17, -31, 34, 1.5), Color(0.32, 0.94, 1.0, 0.85), 0)
	var glow := Sprite2D.new()
	glow.texture = Juice.get_glow_tex()
	glow.material = Juice.get_add_mat()
	glow.position = Vector2(0, -18)
	glow.scale = Vector2(0.55, 0.42)
	glow.modulate = Color(0.32, 0.90, 1.0, 0.22)
	glow.z_index = -1
	add_child(glow)

	# 2x2 magnetic weapon mounts
	var wids: Array = GlobalScript.WEAPON_DEFS.keys()
	var slots := [Vector2(-9.5, -22.5), Vector2(9.5, -22.5), Vector2(-9.5, -11.5), Vector2(9.5, -11.5)]
	for i in range(mini(wids.size(), slots.size())):
		var wid: String = str(wids[i])
		var pos: Vector2 = slots[i]

		var back := ColorRect.new()
		back.position = pos + Vector2(-8, -5)
		back.size = Vector2(16, 10)
		back.color = Color(0.07, 0.10, 0.16)
		back.z_index = 0
		add_child(back)

		var spr := Sprite2D.new()
		spr.texture = _get_weapon_tex(wid)
		spr.position = pos
		spr.scale = Vector2(0.95, 0.95)
		spr.z_index = 1
		add_child(spr)

		var outline := Line2D.new()
		outline.width = 1.0
		outline.closed = true
		outline.points = PackedVector2Array([
			pos + Vector2(-7.5, -4.5), pos + Vector2(7.5, -4.5),
			pos + Vector2(7.5, 4.5), pos + Vector2(-7.5, 4.5),
		])
		outline.default_color = Color(0.28, 1.0, 0.56, 0.78)
		outline.visible = false
		outline.z_index = 1
		add_child(outline)

		var led := ColorRect.new()
		led.position = pos + Vector2(5.5, -4.5)
		led.size = Vector2(2, 2)
		led.color = Color(0.32, 0.94, 1.0)
		led.z_index = 2
		add_child(led)

		_mounts.append({"id": wid, "spr": spr, "led": led, "outline": outline, "back": back})

	_prompt = Label.new()
	_prompt.text = "[E] WEAPON LOCKER"
	_prompt.position = Vector2(-50, -49)
	_prompt.size = Vector2(100, 14)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.add_theme_font_size_override("font_size", 6)
	_prompt.add_theme_color_override("font_color", Color(0.45, 0.96, 1.0))
	_prompt.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.95))
	_prompt.add_theme_constant_override("outline_size", 2)
	_prompt.visible = false
	_prompt.z_index = 10
	add_child(_prompt)


func _refresh_rack() -> void:
	for m in _mounts:
		var wid: String = str(m["id"])
		var owned: bool = wid in GlobalScript.unlocked_weapons
		var equipped: bool = GlobalScript.equipped_weapon == wid
		var spr: Sprite2D = m["spr"]
		var led: ColorRect = m["led"]
		var outline: Line2D = m["outline"]
		var back: ColorRect = m["back"]

		if equipped:
			spr.modulate = Color(0.28, 1.0, 0.56, 0.25)
			led.color = Color(0.28, 1.0, 0.56)
			outline.visible = true
			back.color = Color(0.04, 0.12, 0.08)
		elif owned:
			spr.modulate = Color.WHITE
			led.color = Color(0.35, 0.94, 1.0)
			outline.visible = false
			back.color = Color(0.07, 0.12, 0.20)
		else:
			spr.modulate = Color(0.18, 0.20, 0.26, 0.8)
			led.color = Color(1.0, 0.62, 0.18)
			outline.visible = false
			back.color = Color(0.06, 0.06, 0.09)


func _build_modal_ui() -> void:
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
	dim.color = Color(0.01, 0.025, 0.065, 0.74)
	root_ctrl.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_ctrl.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(396, 0)
	center.add_child(panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	panel.add_child(col)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 6)
	col.add_child(hdr)

	var title := Label.new()
	title.text = "ARMORY // WEAPON LOCKER"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_override("font", DISPLAY_FONT)
	title.add_theme_font_size_override("font_size", 10)
	title.add_theme_color_override("font_color", Color(0.45, 0.96, 1.0))
	hdr.add_child(title)

	var vic := TextureRect.new()
	vic.custom_minimum_size = Vector2(10, 10)
	vic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	vic.texture = TEX_VAULT
	vic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hdr.add_child(vic)

	_bank_lbl = Label.new()
	_bank_lbl.add_theme_font_size_override("font_size", 8)
	_bank_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.30))
	hdr.add_child(_bank_lbl)

	_list_col = VBoxContainer.new()
	_list_col.add_theme_constant_override("separation", 3)
	col.add_child(_list_col)

	var close_btn := Button.new()
	close_btn.text = "CLOSE [ESC]"
	close_btn.add_theme_font_size_override("font_size", 7)
	close_btn.pressed.connect(close_locker)
	col.add_child(close_btn)


func _rebuild_modal() -> void:
	if _bank_lbl:
		_bank_lbl.text = "%d" % GlobalScript.bank_gold
	for c in _list_col.get_children():
		_list_col.remove_child(c)
		c.queue_free()

	for wid in GlobalScript.WEAPON_DEFS.keys():
		var wd: Dictionary = GlobalScript.WEAPON_DEFS[wid]
		var owned: bool = wid in GlobalScript.unlocked_weapons
		var equipped: bool = GlobalScript.equipped_weapon == wid
		var tier_req: int = int(wd.get("tier_req", 1))
		var cost: int = int(wd.get("cost", 0))
		var wcol: Color = wd.get("color", Color.WHITE)

		var card := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.04, 0.07, 0.14, 0.9)
		sb.border_color = Color(wcol.r, wcol.g, wcol.b, 0.85 if equipped else 0.42)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(2)
		sb.content_margin_left = 6
		sb.content_margin_right = 6
		sb.content_margin_top = 3
		sb.content_margin_bottom = 3
		card.add_theme_stylebox_override("panel", sb)
		_list_col.add_child(card)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 7)
		card.add_child(row)

		var icon_frame := PanelContainer.new()
		icon_frame.custom_minimum_size = Vector2(40, 24)
		icon_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var ic := TextureRect.new()
		ic.texture = _get_weapon_tex(str(wid))
		ic.custom_minimum_size = Vector2(32, 16)
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		if not owned:
			ic.modulate = Color(0.45, 0.48, 0.56, 0.9)
		icon_frame.add_child(ic)
		row.add_child(icon_frame)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 0)
		row.add_child(info)

		var nl := Label.new()
		nl.text = str(wd["name"]).to_upper()
		nl.add_theme_font_size_override("font_size", 7)
		nl.add_theme_color_override("font_color", wcol)
		info.add_child(nl)

		var pro_l := Label.new()
		pro_l.text = str(wd.get("pro", wd.get("desc", "")))
		pro_l.add_theme_font_size_override("font_size", 5)
		pro_l.add_theme_color_override("font_color", Color(0.45, 1.0, 0.65))
		info.add_child(pro_l)

		var con_l := Label.new()
		con_l.text = str(wd.get("con", ""))
		con_l.add_theme_font_size_override("font_size", 5)
		con_l.add_theme_color_override("font_color", Color(1.0, 0.56, 0.46))
		info.add_child(con_l)

		var stats_row := HBoxContainer.new()
		stats_row.add_theme_constant_override("separation", 5)
		info.add_child(stats_row)
		var dmg_val: float = clampf((float(wd["dmg_mult"]) * float(wd["pellets"])) / 3.0, 0.15, 1.0)
		var rate_val: float = clampf((1.0 / maxf(0.2, float(wd["rate_mult"]))) / 2.0, 0.15, 1.0)
		var crit_val: float = clampf((0.08 + float(wd["crit_bonus"])) / 0.32, 0.15, 1.0)
		var rng_val: float = clampf(float(wd.get("range_time", 1.5)) / 2.2, 0.15, 1.0)
		stats_row.add_child(_make_stat_bar("DMG", dmg_val, Color(1.0, 0.42, 0.36)))
		stats_row.add_child(_make_stat_bar("ROF", rate_val, Color(0.35, 0.94, 1.0)))
		stats_row.add_child(_make_stat_bar("CRT", crit_val, Color(1.0, 0.86, 0.26)))
		stats_row.add_child(_make_stat_bar("RNG", rng_val, Color(0.68, 0.55, 1.0)))

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(82, 22)
		btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		btn.add_theme_font_size_override("font_size", 7)
		if equipped:
			btn.text = "EQUIPPED"
			btn.disabled = true
		elif owned:
			btn.text = "EQUIP"
			btn.pressed.connect(func():
				GlobalScript.buy_or_equip_weapon(str(wid))
				AudioManager.play_sfx("relic_claim", 0.02)
				_refresh_rack()
				_rebuild_modal()
			)
		elif GlobalScript.ship_tier < tier_req:
			btn.text = "MK-II (%dG)" % cost
			btn.disabled = true
		else:
			btn.text = "BUY %dG" % cost
			btn.disabled = GlobalScript.bank_gold < cost
			btn.pressed.connect(func():
				if GlobalScript.buy_or_equip_weapon(str(wid)):
					AudioManager.play_sfx("relic_claim", 0.02)
					_refresh_rack()
					_rebuild_modal()
				else:
					AudioManager.play_sfx("ui_error", 0.02)
			)
		row.add_child(btn)


func _make_stat_bar(lbl_txt: String, ratio: float, col: Color) -> HBoxContainer:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 2)
	var l := Label.new()
	l.text = lbl_txt
	l.add_theme_font_size_override("font_size", 5)
	l.add_theme_color_override("font_color", Color(0.68, 0.78, 0.90))
	hb.add_child(l)
	var pb := ProgressBar.new()
	pb.custom_minimum_size = Vector2(28, 3)
	pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pb.max_value = 1.0
	pb.value = ratio
	pb.show_percentage = false
	var f := StyleBoxFlat.new()
	f.bg_color = col
	f.set_corner_radius_all(1)
	pb.add_theme_stylebox_override("fill", f)
	hb.add_child(pb)
	return hb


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
	if _ui_open:
		if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			close_locker()
		return
	if GlobalScript.modal_ui_open or get_tree().paused or SceneTransition.is_transitioning:
		return
	if _in_range and event.is_action_pressed("interact") and not event.is_echo():
		get_viewport().set_input_as_handled()
		open_locker()


func open_locker() -> void:
	_ui_open = true
	GlobalScript.modal_ui_open = true
	if _prompt:
		_prompt.visible = false
	_rebuild_modal()
	_ui_layer.visible = true
	get_tree().paused = true


func close_locker() -> void:
	_ui_open = false
	GlobalScript.modal_ui_open = false
	_ui_layer.visible = false
	get_tree().paused = false
	if _in_range and _prompt:
		_prompt.visible = true


func _add_rect(parent: Node, r: Rect2, col: Color, z: int) -> void:
	var cr := ColorRect.new()
	cr.position = r.position
	cr.size = r.size
	cr.color = col
	cr.z_index = z
	parent.add_child(cr)
