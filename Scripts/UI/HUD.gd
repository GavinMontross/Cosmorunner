extends CanvasLayer
## Signal-driven icon-first sci-fi HUD designed natively for 480x270 (16:9).
## Dash/Parry cooldowns live above the player; relics render as compact icon sockets.

const TEX_HEART_FULL := preload("res://Assets/UI/hearts/heart_full.png")
const TEX_HEART_CRACKED := preload("res://Assets/UI/hearts/heart_cracked.png")
const TEX_HEART_EMPTY := preload("res://Assets/UI/hearts/heart_empty.png")
const TEX_HEART_BONUS_FULL := preload("res://Assets/UI/hearts/heart_bonus_full.png")
const TEX_HEART_BONUS_CRACKED := preload("res://Assets/UI/hearts/heart_bonus_cracked.png")

const TEX_GOLD_COIN := preload("res://Assets/UI/gold_coin_hud.png")
const TEX_VAULT_BANK := preload("res://Assets/UI/icons/vault_bank.png")
const TEX_SECTOR_PLANET := preload("res://Assets/UI/icons/sector_planet.png")
const TEX_SECTOR_HUB := preload("res://Assets/UI/icons/sector_hub.png")
const TEX_SECTOR_CHEST := preload("res://Assets/UI/icons/sector_chest.png")
const TEX_SECTOR_BOSS := preload("res://Assets/UI/icons/sector_boss.png")
const TEX_PILOT_STAR := preload("res://Assets/UI/icons/pilot_star.png")
const TEX_SYNERGY_SPARK := preload("res://Assets/UI/icons/synergy_spark.png")
const TEX_BOUNTY_TARGET := preload("res://Assets/UI/icons/bounty_target.png")
const TEX_PORTAL_GATE := preload("res://Assets/UI/icons/portal_gate.png")
const TEX_COMBO_FLAME := preload("res://Assets/UI/icons/combo_flame.png")
const DISPLAY_FONT: Font = preload("res://Assets/UI/Fonts/SciFiDisplay.tres")

@onready var root_ctrl: Control = $Root
@onready var portrait_rect: TextureRect = $Root/TopLeftStack/TopLeftCard/Row/PortraitFrame/Portrait
@onready var hearts_grid: GridContainer = $Root/TopLeftStack/TopLeftCard/Row/BarsCol/HeartsGrid
@onready var weapon_icon: TextureRect = $Root/TopLeftStack/TopLeftCard/Row/BarsCol/WeaponRow/WeaponIcon
@onready var relic_row: HFlowContainer = $Root/TopLeftStack/RelicRow
@onready var sector_icon: TextureRect = $Root/TopRightCard/Col/Row/SectorIcon
@onready var sector_label: Label = $Root/TopRightCard/Col/Row/SectorLabel
@onready var gem_icon: TextureRect = $Root/TopRightCard/Col/Row/GemIcon
@onready var mineral_label: Label = $Root/TopRightCard/Col/Row/MineralLabel
@onready var room_pip_row: HBoxContainer = $Root/TopRightCard/Col/RoomPipRow
@onready var toast_anchor: HBoxContainer = $Root/ToastAnchor
@onready var toast_panel: PanelContainer = $Root/ToastAnchor/ToastPanel
@onready var toast_icon: TextureRect = $Root/ToastAnchor/ToastPanel/Row/ToastIcon
@onready var toast_label: Label = $Root/ToastAnchor/ToastPanel/Row/ToastLabel
@onready var boss_panel: PanelContainer = $Root/BossPanel
@onready var boss_title: Label = $Root/BossPanel/Col/Header/BossTitle
@onready var boss_bar: ProgressBar = $Root/BossPanel/Col/BossBar
@onready var boss_hp_label: Label = $Root/BossPanel/Col/Header/BossHpText
@onready var hit_reticle: Control = $Root/HitReticle

var _toast_tween: Tween
var _toast_queue: Array[Dictionary] = []
var _toast_active: bool = false
var _toast_style: StyleBoxFlat
var _hit_flash_alpha: float = 0.0
var _last_hp: int = GlobalScript.BASE_HEALTH
var _last_scene_id: int = -1
var _last_combo_count: int = 0
var _heart_nodes: Array[TextureRect] = []
var _prev_heart_states: Array[int] = []
var _icon_cache: Dictionary = {}

var _xp_strip: PanelContainer
var _xp_lvl_lbl: Label
var _xp_bar: ProgressBar
var _combo_card: PanelContainer
var _combo_rank_lbl: Label
var _combo_cnt_lbl: Label
var _combo_bar: ProgressBar
var _room_pips: Array[ColorRect] = []
var _tex_sector_hotspring: Texture2D
var _boss_fading_out: bool = false
var _boss_fade_tween: Tween


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	toast_panel.modulate.a = 0.0
	var base_sb := toast_panel.get_theme_stylebox("panel")
	if base_sb is StyleBoxFlat:
		_toast_style = (base_sb as StyleBoxFlat).duplicate()
		toast_panel.add_theme_stylebox_override("panel", _toast_style)
	_set_boss_panel_visible(false)
	_tex_sector_hotspring = _build_hotspring_icon_tex()

	_build_retention_hud()

	GlobalScript.health_changed.connect(_on_health_changed)
	GlobalScript.minerals_changed.connect(_on_minerals_changed)
	GlobalScript.bank_changed.connect(_on_bank_changed)
	GlobalScript.relics_changed.connect(_on_relics_changed)
	GlobalScript.relic_claimed.connect(_on_relic_claimed)
	GlobalScript.boss_health_changed.connect(_on_boss_health_changed)
	GlobalScript.portal_unlocked.connect(_on_portal_unlocked)
	GlobalScript.enemy_hit.connect(_on_enemy_hit)
	GlobalScript.cosmetic_changed.connect(_on_cosmetic_changed)
	GlobalScript.weapon_changed.connect(_on_weapon_changed)
	GlobalScript.xp_changed.connect(_on_xp_changed)
	GlobalScript.level_up.connect(_on_level_up)
	GlobalScript.combo_changed.connect(_on_combo_changed)
	GlobalScript.bounty_completed.connect(_on_bounty_completed)
	GlobalScript.synergy_unlocked.connect(_on_synergy_unlocked)
	GlobalScript.planet_unlocked.connect(_on_planet_unlocked)

	_sync_all()
	_refresh_scene_context()


func _build_hotspring_icon_tex() -> ImageTexture:
	var img := Image.create(10, 10, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var steam := Color(0.78, 1.0, 0.96, 0.95)
	var water_hi := Color(0.45, 1.0, 0.92, 1.0)
	var water := Color(0.14, 0.78, 0.80, 1.0)
	var stone := Color(0.32, 0.42, 0.50, 1.0)
	# 3 wavy steam wisps in rows 0..4
	var steam_px: Array[Vector2i] = [
		Vector2i(2, 1), Vector2i(3, 2), Vector2i(2, 3), Vector2i(3, 4),
		Vector2i(5, 0), Vector2i(4, 1), Vector2i(5, 2), Vector2i(4, 3), Vector2i(5, 4),
		Vector2i(7, 1), Vector2i(8, 2), Vector2i(7, 3), Vector2i(7, 4),
	]
	for p in steam_px:
		img.set_pixel(p.x, p.y, steam)
	# Glowing turquoise basin rim and pool in rows 5..9
	for x in range(1, 9):
		img.set_pixel(x, 6, water_hi if (x >= 2 and x <= 7) else stone)
		img.set_pixel(x, 7, water if (x >= 2 and x <= 7) else stone)
		img.set_pixel(x, 8, water if (x >= 2 and x <= 7) else stone)
	for x in range(0, 10):
		img.set_pixel(x, 9, stone)
	img.set_pixel(0, 6, stone)
	img.set_pixel(0, 7, stone)
	img.set_pixel(0, 8, stone)
	img.set_pixel(9, 6, stone)
	img.set_pixel(9, 7, stone)
	img.set_pixel(9, 8, stone)
	img.set_pixel(2, 5, water_hi)
	img.set_pixel(7, 5, water_hi)
	return ImageTexture.create_from_image(img)


func _get_cached_tex(path: String) -> Texture2D:
	if _icon_cache.has(path):
		return _icon_cache[path] as Texture2D
	if ResourceLoader.exists(path):
		var tex := load(path) as Texture2D
		_icon_cache[path] = tex
		return tex
	return null


func _get_relic_icon(relic_id: String) -> Texture2D:
	return _get_cached_tex("res://Assets/UI/icons/relics/%s.png" % relic_id)


func _get_weapon_icon(weapon_id: String) -> Texture2D:
	var t := _get_cached_tex("res://Assets/UI/icons/weapons/%s.png" % weapon_id)
	return t if t else _get_cached_tex("res://Assets/UI/icons/weapons/pulse_rifle.png")


func _build_retention_hud() -> void:
	# 1. Compact Pilot Rank XP Strip directly under TopRightCard (icon + number + bar)
	var xp_strip := PanelContainer.new()
	xp_strip.name = "PilotXPStrip"
	xp_strip.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	xp_strip.anchor_left = 1.0
	xp_strip.anchor_right = 1.0
	xp_strip.offset_left = -104.0
	xp_strip.offset_top = 29.0
	xp_strip.offset_right = -6.0
	xp_strip.offset_bottom = 41.0
	xp_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var xpsb := StyleBoxFlat.new()
	xpsb.bg_color = Color(0.03, 0.05, 0.11, 0.84)
	xpsb.border_color = Color(0.55, 0.38, 0.92, 0.62)
	xpsb.set_border_width_all(1)
	xpsb.set_corner_radius_all(2)
	xpsb.content_margin_left = 4
	xpsb.content_margin_right = 4
	xpsb.content_margin_top = 1
	xpsb.content_margin_bottom = 1
	xp_strip.add_theme_stylebox_override("panel", xpsb)
	root_ctrl.add_child(xp_strip)
	_xp_strip = xp_strip

	var xprow := HBoxContainer.new()
	xprow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	xprow.add_theme_constant_override("separation", 3)
	xp_strip.add_child(xprow)

	var star_ic := TextureRect.new()
	star_ic.custom_minimum_size = Vector2(9, 9)
	star_ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	star_ic.texture = TEX_PILOT_STAR
	star_ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	star_ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	xprow.add_child(star_ic)

	_xp_lvl_lbl = Label.new()
	_xp_lvl_lbl.add_theme_font_size_override("font_size", 6)
	_xp_lvl_lbl.add_theme_color_override("font_color", Color(0.88, 0.72, 1.0))
	_xp_lvl_lbl.text = "%d" % GlobalScript.pilot_level
	xprow.add_child(_xp_lvl_lbl)

	_xp_bar = ProgressBar.new()
	_xp_bar.custom_minimum_size = Vector2(0, 3)
	_xp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_xp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_xp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_xp_bar.show_percentage = false
	var xp_fill := StyleBoxFlat.new()
	xp_fill.bg_color = Color(0.75, 0.45, 1.0)
	xp_fill.set_corner_radius_all(1)
	_xp_bar.add_theme_stylebox_override("fill", xp_fill)
	xprow.add_child(_xp_bar)

	# 2. Compact Combo Streak Badge (Rank + Flame + ×Count + Timer bar)
	_combo_card = PanelContainer.new()
	_combo_card.name = "ComboStreakBadge"
	_combo_card.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_combo_card.anchor_left = 1.0
	_combo_card.anchor_right = 1.0
	_combo_card.offset_left = -74.0
	_combo_card.offset_top = 44.0
	_combo_card.offset_right = -6.0
	_combo_card.offset_bottom = 68.0
	_combo_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_combo_card.visible = false
	var csb := StyleBoxFlat.new()
	csb.bg_color = Color(0.04, 0.06, 0.13, 0.88)
	csb.border_color = Color(1.0, 0.78, 0.25, 0.85)
	csb.set_border_width_all(1)
	csb.set_corner_radius_all(2)
	csb.content_margin_left = 5
	csb.content_margin_right = 5
	csb.content_margin_top = 2
	csb.content_margin_bottom = 2
	_combo_card.add_theme_stylebox_override("panel", csb)
	root_ctrl.add_child(_combo_card)

	var ccol := VBoxContainer.new()
	ccol.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ccol.add_theme_constant_override("separation", 2)
	_combo_card.add_child(ccol)

	var crow := HBoxContainer.new()
	crow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crow.add_theme_constant_override("separation", 3)
	ccol.add_child(crow)

	_combo_rank_lbl = Label.new()
	_combo_rank_lbl.add_theme_font_override("font", DISPLAY_FONT)
	_combo_rank_lbl.add_theme_font_size_override("font_size", 11)
	_combo_rank_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_combo_rank_lbl.text = "A"
	crow.add_child(_combo_rank_lbl)

	var flame_ic := TextureRect.new()
	flame_ic.custom_minimum_size = Vector2(9, 9)
	flame_ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	flame_ic.texture = TEX_COMBO_FLAME
	flame_ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	flame_ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crow.add_child(flame_ic)

	_combo_cnt_lbl = Label.new()
	_combo_cnt_lbl.add_theme_font_size_override("font_size", 7)
	_combo_cnt_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_combo_cnt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	crow.add_child(_combo_cnt_lbl)

	_combo_bar = ProgressBar.new()
	_combo_bar.custom_minimum_size = Vector2(0, 2)
	_combo_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_combo_bar.max_value = 1.0
	_combo_bar.value = 1.0
	_combo_bar.show_percentage = false
	var cfill := StyleBoxFlat.new()
	cfill.bg_color = Color(1.0, 0.82, 0.28)
	cfill.set_corner_radius_all(1)
	_combo_bar.add_theme_stylebox_override("fill", cfill)
	ccol.add_child(_combo_bar)

	# 3. 10-pip Room Progress Strip inside TopRightCard
	_room_pips.clear()
	if is_instance_valid(room_pip_row):
		for c in room_pip_row.get_children():
			room_pip_row.remove_child(c)
			c.queue_free()
		for _i in range(10):
			var pip := ColorRect.new()
			pip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			pip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			pip.custom_minimum_size = Vector2(6, 3)
			pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
			pip.color = Color(0.20, 0.26, 0.36, 0.85)
			room_pip_row.add_child(pip)
			_room_pips.append(pip)


func _process(delta: float) -> void:
	var cs := get_tree().current_scene
	var sid := cs.get_instance_id() if cs else -1
	if sid != _last_scene_id:
		_last_scene_id = sid
		_refresh_scene_context()

	if _hit_flash_alpha > 0.0:
		_hit_flash_alpha = maxf(0.0, _hit_flash_alpha - delta * 5.5)
		hit_reticle.queue_redraw()

	_update_boss_panel_occlusion(delta)


func _set_boss_panel_visible(show: bool) -> void:
	if _boss_fade_tween and _boss_fade_tween.is_valid():
		_boss_fade_tween.kill()
	_boss_fading_out = false
	boss_panel.visible = show
	boss_panel.modulate.a = 1.0
	_sync_toast_anchor()


func _sync_toast_anchor() -> void:
	if not is_instance_valid(toast_anchor):
		return
	if boss_panel.visible:
		toast_anchor.offset_top = 26.0
		toast_anchor.offset_bottom = 44.0
	else:
		toast_anchor.offset_top = 6.0
		toast_anchor.offset_bottom = 24.0


func _update_boss_panel_occlusion(delta: float) -> void:
	if not is_instance_valid(boss_panel) or not boss_panel.visible or _boss_fading_out:
		return
	var check_rect := boss_panel.get_global_rect().grow(22.0)
	var occluded := false
	for node in get_tree().get_nodes_in_group("boss"):
		if is_instance_valid(node) and node is Node2D:
			if check_rect.has_point((node as Node2D).get_global_transform_with_canvas().origin):
				occluded = true
				break
	if not occluded:
		var cs := get_tree().current_scene
		if is_instance_valid(cs):
			var boss_node := cs.find_child("boss", true, false)
			if is_instance_valid(boss_node) and boss_node is Node2D:
				if check_rect.has_point((boss_node as Node2D).get_global_transform_with_canvas().origin):
					occluded = true
	if not occluded:
		var player_node := get_tree().get_first_node_in_group("player")
		if not is_instance_valid(player_node):
			var cs := get_tree().current_scene
			if is_instance_valid(cs):
				player_node = cs.find_child("Player", true, false)
		if is_instance_valid(player_node) and player_node is Node2D:
			if check_rect.has_point((player_node as Node2D).get_global_transform_with_canvas().origin):
				occluded = true
	var target_alpha := 0.28 if occluded else 1.0
	boss_panel.modulate.a = move_toward(boss_panel.modulate.a, target_alpha, delta * 5.0)


func _format_sector_code() -> String:
	var loop := Randomizer.get_loop()
	var room_num := Randomizer.get_room_in_loop()
	var total := Randomizer.get_loop_length()
	if loop > 0:
		return "D%d · %d/%d" % [loop + 1, room_num, total]
	if Randomizer.is_boss_room:
		return "BOSS %d/%d" % [room_num, total]
	if Randomizer.is_hot_spring_room:
		return "SPRING %d/%d" % [room_num, total]
	if Randomizer.is_treasure_room:
		return "CHEST %d/%d" % [room_num, total]
	return "ROOM %d/%d" % [room_num, total]


func _rebuild_room_pips(count: int) -> void:
	_room_pips.clear()
	if not is_instance_valid(room_pip_row):
		return
	for c in room_pip_row.get_children():
		room_pip_row.remove_child(c)
		c.queue_free()
	for _i in range(count):
		var pip := ColorRect.new()
		pip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pip.custom_minimum_size = Vector2(5, 3)
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pip.color = Color(0.20, 0.26, 0.36, 0.85)
		room_pip_row.add_child(pip)
		_room_pips.append(pip)


func _sync_room_pips(in_run: bool) -> void:
	if is_instance_valid(room_pip_row):
		room_pip_row.visible = in_run
	if is_instance_valid(_xp_strip):
		_xp_strip.offset_top = 35.0 if in_run else 29.0
		_xp_strip.offset_bottom = 47.0 if in_run else 41.0
	if is_instance_valid(_combo_card):
		_combo_card.offset_top = 50.0 if in_run else 44.0
		_combo_card.offset_bottom = 74.0 if in_run else 68.0
	if not in_run:
		return
	var total := Randomizer.get_loop_length()
	if _room_pips.size() != total:
		_rebuild_room_pips(total)
	if _room_pips.size() < total:
		return
	var cur_idx := clampi(Randomizer.get_room_in_loop() - 1, 0, total - 1)
	for idx in range(total):
		var pip := _room_pips[idx]
		if not is_instance_valid(pip):
			continue
		var rtype := Randomizer.get_room_type_at(idx)
		if idx < cur_idx:
			pip.color = Color(0.28, 0.92, 0.72, 0.95)
			pip.custom_minimum_size = Vector2(5, 3)
		elif idx == cur_idx:
			if rtype == "boss":
				pip.color = Color(1.0, 0.35, 0.42, 1.0)
			elif rtype == "hot_spring":
				pip.color = Color(0.32, 0.98, 0.90, 1.0)
			elif rtype == "treasure":
				pip.color = Color(1.0, 0.88, 0.30, 1.0)
			else:
				pip.color = Color(0.55, 0.96, 1.0, 1.0)
			pip.custom_minimum_size = Vector2(5, 4)
		else:
			if rtype == "boss":
				pip.color = Color(0.52, 0.18, 0.24, 0.82)
			elif rtype == "treasure":
				pip.color = Color(0.52, 0.44, 0.18, 0.82)
			elif rtype == "hot_spring":
				pip.color = Color(0.18, 0.48, 0.46, 0.82)
			else:
				pip.color = Color(0.20, 0.26, 0.36, 0.72)
			pip.custom_minimum_size = Vector2(5, 3)


func _refresh_scene_context() -> void:
	var cs := get_tree().current_scene
	if not is_instance_valid(cs):
		visible = false
		return
	var sname := cs.name
	var is_gameplay := sname == "Hub" or sname == "ProceduralLevel" or sname.begins_with("Level")
	visible = is_gameplay
	if not is_gameplay:
		_set_boss_panel_visible(false)
		return

	_sync_all()

	if sname == "Hub":
		sector_icon.texture = TEX_SECTOR_HUB
		sector_label.text = "HUB"
		sector_label.add_theme_color_override("font_color", Color(0.55, 0.94, 1.0))
		gem_icon.texture = TEX_VAULT_BANK
		mineral_label.text = "%d" % GlobalScript.bank_gold
		_set_boss_panel_visible(false)
		_sync_room_pips(false)
		AudioManager.play_main_music()
		if Randomizer.last_extracted_gold > 0:
			var ex := Randomizer.last_extracted_gold
			Randomizer.last_extracted_gold = 0
			_show_toast("+%dG" % ex, Color(1.0, 0.88, 0.3), TEX_VAULT_BANK)
	elif Randomizer.is_hot_spring_room:
		sector_icon.texture = _tex_sector_hotspring
		sector_label.text = _format_sector_code()
		sector_label.add_theme_color_override("font_color", Color(0.32, 0.98, 0.90))
		gem_icon.texture = TEX_GOLD_COIN
		_set_boss_panel_visible(false)
		_sync_room_pips(true)
		AudioManager.play_main_music()
		_show_toast("HOT SPRING", Color(0.32, 0.98, 0.90), _tex_sector_hotspring)
	elif Randomizer.is_treasure_room or sname == "Level 4" or sname == "Level4" or sname == "Level 8" or sname == "Level8":
		sector_icon.texture = TEX_SECTOR_CHEST
		sector_label.text = _format_sector_code()
		sector_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.30))
		gem_icon.texture = TEX_GOLD_COIN
		_set_boss_panel_visible(false)
		_sync_room_pips(true)
	elif Randomizer.is_boss_room or sname == "Level 10" or sname == "Level10" or cs.find_child("boss", true, false) != null:
		sector_icon.texture = TEX_SECTOR_BOSS
		sector_label.text = _format_sector_code()
		sector_label.add_theme_color_override("font_color", Color(1.0, 0.35, 0.42))
		gem_icon.texture = TEX_GOLD_COIN
		_set_boss_panel_visible(true)
		_sync_room_pips(true)
		_on_boss_health_changed(GlobalScript.boss_health, GlobalScript.boss_max_health)
	else:
		sector_icon.texture = TEX_SECTOR_PLANET
		sector_label.text = _format_sector_code()
		sector_label.add_theme_color_override("font_color", Color(0.55, 0.94, 1.0))
		gem_icon.texture = TEX_GOLD_COIN
		_set_boss_panel_visible(false)
		_sync_room_pips(true)
		AudioManager.play_main_music()


func _sync_all() -> void:
	var hp := GlobalScript.get_player_health()
	var max_hp := GlobalScript.get_max_health()
	_last_hp = hp
	_sync_hearts(hp, max_hp, false)
	var cs := get_tree().current_scene
	if cs and cs.name == "Hub":
		gem_icon.texture = TEX_VAULT_BANK
		mineral_label.text = "%d" % GlobalScript.bank_gold
	else:
		gem_icon.texture = TEX_GOLD_COIN
		if Randomizer.get_loop_gold_mult() > 1.01:
			mineral_label.text = "%d ×%.1f" % [GlobalScript.minerals, Randomizer.get_loop_gold_mult()]
		else:
			mineral_label.text = "%d" % GlobalScript.minerals
	_on_cosmetic_changed(GlobalScript.equipped_cosmetic)
	_on_weapon_changed(GlobalScript.equipped_weapon)
	_on_relics_changed(GlobalScript.relics)
	_on_xp_changed(GlobalScript.pilot_level, GlobalScript.pilot_xp, GlobalScript.get_xp_for_next_level())
	_on_combo_changed(GlobalScript.combo_count, GlobalScript.get_combo_rank(), GlobalScript.combo_timer / GlobalScript.COMBO_DURATION if GlobalScript.combo_count > 0 else 0.0)


func _on_weapon_changed(weapon_id: String) -> void:
	if is_instance_valid(weapon_icon):
		weapon_icon.texture = _get_weapon_icon(weapon_id)


func _on_xp_changed(lvl: int, xp: int, needed: int) -> void:
	if is_instance_valid(_xp_lvl_lbl):
		_xp_lvl_lbl.text = "%d" % lvl
	if is_instance_valid(_xp_bar):
		_xp_bar.max_value = float(maxi(1, needed))
		_xp_bar.value = float(xp)


func _on_combo_changed(count: int, rank: String, ratio: float) -> void:
	if not is_instance_valid(_combo_card):
		return
	var cs := get_tree().current_scene
	if count < 2 or (cs and cs.name == "Hub"):
		_combo_card.visible = false
		_last_combo_count = count
		return
	_combo_card.visible = true
	if _combo_rank_lbl:
		_combo_rank_lbl.text = rank
		var rcol := Color(0.68, 0.88, 1.0)
		if rank == "SS":
			rcol = Color(1.0, 0.32, 0.82)
		elif rank == "S":
			rcol = Color(1.0, 0.84, 0.22)
		elif rank == "A":
			rcol = Color(1.0, 0.56, 0.24)
		elif rank == "B":
			rcol = Color(0.38, 1.0, 0.62)
		_combo_rank_lbl.add_theme_color_override("font_color", rcol)
	if _combo_cnt_lbl:
		_combo_cnt_lbl.text = "×%d" % count
	if _combo_bar:
		_combo_bar.value = clampf(ratio, 0.0, 1.0)
	if count > _last_combo_count:
		_combo_card.pivot_offset = _combo_card.size * 0.5
		Juice.pop(_combo_card, 1.12, 0.14)
	_last_combo_count = count


func _on_level_up(new_level: int, bonus_gold: int) -> void:
	AudioManager.play_sfx("relic_claim", 0.02)
	_show_toast("RANK %d  +%dG" % [new_level, bonus_gold], Color(1.0, 0.88, 0.28), TEX_PILOT_STAR)


func _on_bounty_completed(_title: String, gold_reward: int, xp_reward: int) -> void:
	_show_toast("+%dG  +%dXP" % [gold_reward, xp_reward], Color(0.42, 1.0, 0.68), TEX_BOUNTY_TARGET)


func _on_synergy_unlocked(synergy_name: String, _desc: String) -> void:
	AudioManager.play_sfx("relic_claim", 0.01)
	_show_toast(synergy_name, Color(1.0, 0.45, 0.92), TEX_SYNERGY_SPARK)


func _on_planet_unlocked(_pid: String, planet_name: String) -> void:
	AudioManager.play_sfx("relic_claim", 0.02)
	_show_toast("UNLOCKED: %s" % planet_name.to_upper(), Color(1.0, 0.88, 0.28), TEX_SECTOR_PLANET)


func _on_cosmetic_changed(_id: String) -> void:
	var cdef: Dictionary = GlobalScript.COSMETIC_DEFS.get(GlobalScript.equipped_cosmetic, GlobalScript.COSMETIC_DEFS["eva_standard"])
	var ppath: String = str(cdef.get("portrait", ""))
	if ppath != "" and ResourceLoader.exists(ppath) and is_instance_valid(portrait_rect):
		portrait_rect.texture = load(ppath)


func _on_health_changed(current: int, maximum: int) -> void:
	_sync_hearts(current, maximum, true)
	if current < _last_hp:
		portrait_rect.modulate = Color(1.4, 0.45, 0.45)
		var ptw := portrait_rect.create_tween()
		ptw.tween_property(portrait_rect, "modulate", Color.WHITE, 0.25)
	_last_hp = current


func _sync_hearts(current: int, maximum: int, animate: bool) -> void:
	if not is_instance_valid(hearts_grid):
		return
	var total_hearts := maxi(1, int(ceil(float(maximum) / 2.0)))
	var base_hearts := int(ceil(float(GlobalScript.BASE_HEALTH) / 2.0))
	if _heart_nodes.size() != total_hearts:
		for c in hearts_grid.get_children():
			hearts_grid.remove_child(c)
			c.queue_free()
		_heart_nodes.clear()
		_prev_heart_states.clear()
		for i in total_hearts:
			var tr := TextureRect.new()
			tr.custom_minimum_size = Vector2(12, 11)
			tr.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
			tr.pivot_offset = Vector2(6, 5.5)
			tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			hearts_grid.add_child(tr)
			_heart_nodes.append(tr)
			_prev_heart_states.append(-1)

	for i in total_hearts:
		var heart_hp := clampi(current - i * 2, 0, 2)
		var is_bonus := i >= base_hearts
		var tr := _heart_nodes[i]
		var prev := _prev_heart_states[i]
		_prev_heart_states[i] = heart_hp

		if heart_hp == 2:
			tr.texture = TEX_HEART_BONUS_FULL if is_bonus else TEX_HEART_FULL
		elif heart_hp == 1:
			tr.texture = TEX_HEART_BONUS_CRACKED if is_bonus else TEX_HEART_CRACKED
		else:
			tr.texture = TEX_HEART_EMPTY

		if not animate or prev == -1 or prev == heart_hp:
			continue

		if heart_hp < prev:
			var shard_col := Color(0.28, 0.85, 1.0) if is_bonus else Color(0.92, 0.18, 0.32)
			if heart_hp == 0:
				shard_col = Color(0.55, 0.16, 0.24) if not is_bonus else Color(0.22, 0.55, 0.72)
			_animate_heart_crack(tr, shard_col, 5 if heart_hp == 0 else 3)
		elif heart_hp > prev:
			tr.modulate = Color(1.4, 2.0, 1.4)
			tr.scale = Vector2(1.32, 1.32)
			var htw := tr.create_tween().set_parallel(true)
			htw.tween_property(tr, "modulate", Color.WHITE, 0.24)
			htw.tween_property(tr, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _animate_heart_crack(tr: TextureRect, shard_col: Color, shard_count: int) -> void:
	tr.scale = Vector2(1.3, 0.78)
	var tw := tr.create_tween()
	tw.tween_property(tr, "rotation_degrees", -12.0, 0.04)
	tw.tween_property(tr, "rotation_degrees", 12.0, 0.04)
	tw.tween_property(tr, "rotation_degrees", 0.0, 0.04)
	var stw := tr.create_tween()
	stw.tween_property(tr, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	var origin := tr.global_position + Vector2(6, 5)
	for _s in range(shard_count):
		var sh := ColorRect.new()
		sh.size = Vector2(2, 2)
		sh.color = shard_col
		sh.position = origin + Vector2(randf_range(-4.0, 4.0), randf_range(-3.0, 3.0))
		sh.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root_ctrl.add_child(sh)
		var dx := randf_range(-14.0, 14.0)
		var dy := randf_range(10.0, 24.0)
		var ptw := sh.create_tween().set_parallel(true)
		ptw.tween_property(sh, "position", sh.position + Vector2(dx, dy), 0.38).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		ptw.tween_property(sh, "modulate:a", 0.0, 0.38)
		ptw.chain().tween_callback(sh.queue_free)


func _on_minerals_changed(amount: int) -> void:
	var cs := get_tree().current_scene
	if cs and cs.name == "Hub":
		mineral_label.text = "%d" % GlobalScript.bank_gold
	elif Randomizer.get_loop_gold_mult() > 1.01:
		mineral_label.text = "%d ×%.1f" % [amount, Randomizer.get_loop_gold_mult()]
	else:
		mineral_label.text = "%d" % amount
	Juice.pop(mineral_label, 1.25, 0.14)


func _on_bank_changed(amount: int) -> void:
	var cs := get_tree().current_scene
	if cs and cs.name == "Hub":
		mineral_label.text = "%d" % amount
		Juice.pop(mineral_label, 1.25, 0.14)


func _on_relics_changed(relics: Dictionary) -> void:
	for c in relic_row.get_children():
		relic_row.remove_child(c)
		c.queue_free()
	for k in relics.keys():
		var count: int = int(relics[k])
		if count <= 0:
			continue
		var def: Dictionary = GlobalScript.RELIC_DEFS.get(k, {})
		var rname: String = str(def.get("name", k))
		var rdesc: String = str(def.get("desc", ""))
		var rar: String = str(def.get("rarity", "common"))
		var rcol: Color = GlobalScript.RARITY_COLORS.get(rar, def.get("color", Color(0.5, 0.9, 1.0)))

		var chip := PanelContainer.new()
		chip.custom_minimum_size = Vector2(16, 16)
		chip.tooltip_text = "%s (%s) — %s" % [rname, rar.to_upper(), rdesc]
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.03, 0.05, 0.11, 0.88)
		sb.border_color = Color(rcol.r, rcol.g, rcol.b, 0.88)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(2)
		sb.content_margin_left = 1
		sb.content_margin_right = 1
		sb.content_margin_top = 1
		sb.content_margin_bottom = 1
		chip.add_theme_stylebox_override("panel", sb)

		var holder := Control.new()
		holder.custom_minimum_size = Vector2(14, 14)
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.add_child(holder)

		var ic := TextureRect.new()
		ic.texture = _get_relic_icon(str(k))
		ic.position = Vector2(1, 1)
		ic.size = Vector2(12, 12)
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(ic)

		if count >= 2:
			var badge := Label.new()
			badge.text = "%d" % count
			badge.add_theme_font_size_override("font_size", 6)
			badge.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0))
			badge.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.95))
			badge.add_theme_constant_override("outline_size", 2)
			badge.position = Vector2(7, 5)
			badge.size = Vector2(7, 9)
			badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			badge.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
			badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
			holder.add_child(badge)

		relic_row.add_child(chip)


func _on_relic_claimed(relic_id: String, _count: int) -> void:
	var def: Dictionary = GlobalScript.RELIC_DEFS.get(relic_id, {})
	var rname: String = str(def.get("name", relic_id)).to_upper()
	var rar: String = str(def.get("rarity", "common"))
	var rcol: Color = GlobalScript.RARITY_COLORS.get(rar, def.get("color", Color(0.45, 0.95, 1.0)))
	_show_toast(rname, rcol, _get_relic_icon(relic_id))


func _on_portal_unlocked() -> void:
	if not visible:
		return
	var cs := get_tree().current_scene
	if cs and cs.name == "Hub":
		return
	var msg := "BOSS CLEAR" if Randomizer.is_boss_room else "EXIT OPEN"
	_show_toast(msg, Color(0.32, 1.0, 0.68), TEX_PORTAL_GATE)


func _show_toast(msg: String, accent: Color, icon_tex: Texture2D = null) -> void:
	if _toast_active:
		_toast_queue.append({"msg": msg, "accent": accent, "icon": icon_tex})
		return
	_toast_active = true
	_display_toast(msg, accent, icon_tex)


func _display_toast(msg: String, accent: Color, icon_tex: Texture2D = null) -> void:
	toast_label.text = msg
	toast_label.add_theme_color_override("font_color", accent)
	if is_instance_valid(toast_icon):
		toast_icon.texture = icon_tex
		toast_icon.visible = icon_tex != null
	if _toast_style:
		_toast_style.border_color = Color(accent.r, accent.g, accent.b, 0.88)
	if _toast_tween and _toast_tween.is_valid():
		_toast_tween.kill()
	toast_panel.modulate.a = 0.0
	_toast_tween = create_tween()
	_toast_tween.tween_property(toast_panel, "modulate:a", 1.0, 0.12)
	_toast_tween.tween_interval(1.25)
	_toast_tween.tween_property(toast_panel, "modulate:a", 0.0, 0.22)
	_toast_tween.tween_callback(func() -> void:
		if not _toast_queue.is_empty():
			var next: Dictionary = _toast_queue.pop_front()
			_display_toast(str(next["msg"]), next["accent"], next.get("icon", null) as Texture2D)
		else:
			_toast_active = false
	)


func _on_boss_health_changed(current: float, maximum: float) -> void:
	if boss_title:
		boss_title.text = GlobalScript.boss_name
	boss_bar.max_value = maxf(1.0, maximum)
	boss_bar.value = clampf(current, 0.0, maximum)
	boss_hp_label.text = "%d / %d" % [maxi(0, int(ceil(current))), int(maximum)]
	if current > 0.0 and _boss_fading_out:
		if _boss_fade_tween and _boss_fade_tween.is_valid():
			_boss_fade_tween.kill()
		_boss_fading_out = false
		boss_panel.modulate.a = 1.0
	elif current <= 0.0 and boss_panel.visible and not _boss_fading_out:
		_boss_fading_out = true
		if _boss_fade_tween and _boss_fade_tween.is_valid():
			_boss_fade_tween.kill()
		_boss_fade_tween = boss_panel.create_tween()
		_boss_fade_tween.tween_property(boss_panel, "modulate:a", 0.0, 0.5)
		_boss_fade_tween.tween_callback(func(): _set_boss_panel_visible(false))


func _on_enemy_hit() -> void:
	_hit_flash_alpha = 1.0
	hit_reticle.queue_redraw()
