extends CanvasLayer
## Signal-driven sci-fi HUD designed natively for 480x270 (16:9).
## Automatically hides on menus/end screens and shows during active gameplay.

const TEX_HEART_FULL := preload("res://Assets/UI/hearts/heart_full.png")
const TEX_HEART_CRACKED := preload("res://Assets/UI/hearts/heart_cracked.png")
const TEX_HEART_EMPTY := preload("res://Assets/UI/hearts/heart_empty.png")
const TEX_HEART_BONUS_FULL := preload("res://Assets/UI/hearts/heart_bonus_full.png")
const TEX_HEART_BONUS_CRACKED := preload("res://Assets/UI/hearts/heart_bonus_cracked.png")

@onready var root_ctrl: Control = $Root
@onready var portrait_rect: TextureRect = $Root/TopLeftStack/TopLeftCard/Row/PortraitFrame/Portrait
@onready var hearts_grid: GridContainer = $Root/TopLeftStack/TopLeftCard/Row/BarsCol/HeartsGrid
@onready var dash_bar: ProgressBar = $Root/TopLeftStack/TopLeftCard/Row/BarsCol/AbilityBars/DashBar
@onready var parry_bar: ProgressBar = $Root/TopLeftStack/TopLeftCard/Row/BarsCol/AbilityBars/ParryBar
@onready var relic_row: HFlowContainer = $Root/TopLeftStack/RelicRow
@onready var sector_label: Label = $Root/TopRightCard/Row/SectorLabel
@onready var mineral_label: Label = $Root/TopRightCard/Row/MineralLabel
@onready var toast_panel: PanelContainer = $Root/ToastPanel
@onready var toast_label: Label = $Root/ToastPanel/ToastLabel
@onready var boss_panel: PanelContainer = $Root/BossPanel
@onready var boss_title: Label = $Root/BossPanel/Col/Header/BossTitle
@onready var boss_bar: ProgressBar = $Root/BossPanel/Col/BossBar
@onready var boss_hp_label: Label = $Root/BossPanel/Col/Header/BossHpText
@onready var hit_reticle: Control = $Root/HitReticle

var _toast_tween: Tween
var _toast_queue: Array[Dictionary] = []
var _toast_active: bool = false
var _hit_flash_alpha: float = 0.0
var _last_hp: int = GlobalScript.BASE_HEALTH
var _last_dash_full: bool = true
var _last_scene_id: int = -1
var _last_combo_count: int = 0
var _heart_nodes: Array[TextureRect] = []
var _prev_heart_states: Array[int] = []

var _xp_lvl_lbl: Label
var _xp_bar: ProgressBar
var _combo_card: PanelContainer
var _combo_rank_lbl: Label
var _combo_cnt_lbl: Label
var _combo_perk_lbl: Label
var _combo_bar: ProgressBar


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	toast_panel.modulate.a = 0.0
	boss_panel.visible = false

	_build_retention_hud()

	GlobalScript.health_changed.connect(_on_health_changed)
	GlobalScript.minerals_changed.connect(_on_minerals_changed)
	GlobalScript.bank_changed.connect(_on_bank_changed)
	GlobalScript.relics_changed.connect(_on_relics_changed)
	GlobalScript.relic_claimed.connect(_on_relic_claimed)
	GlobalScript.dash_ratio_changed.connect(_on_dash_ratio_changed)
	GlobalScript.parry_ratio_changed.connect(_on_parry_ratio_changed)
	GlobalScript.boss_health_changed.connect(_on_boss_health_changed)
	GlobalScript.portal_unlocked.connect(_on_portal_unlocked)
	GlobalScript.enemy_hit.connect(_on_enemy_hit)
	GlobalScript.cosmetic_changed.connect(_on_cosmetic_changed)
	GlobalScript.xp_changed.connect(_on_xp_changed)
	GlobalScript.level_up.connect(_on_level_up)
	GlobalScript.combo_changed.connect(_on_combo_changed)
	GlobalScript.bounty_completed.connect(_on_bounty_completed)
	GlobalScript.synergy_unlocked.connect(_on_synergy_unlocked)

	_sync_all()
	_refresh_scene_context()


func _build_retention_hud() -> void:
	# 1. Pilot Rank XP Strip directly under TopRightCard (zero overlap)
	var xp_strip := PanelContainer.new()
	xp_strip.name = "PilotXPStrip"
	xp_strip.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	xp_strip.anchor_left = 1.0
	xp_strip.anchor_right = 1.0
	xp_strip.offset_left = -168.0
	xp_strip.offset_top = 33.0
	xp_strip.offset_right = -8.0
	xp_strip.offset_bottom = 46.0
	xp_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var xpsb := StyleBoxFlat.new()
	xpsb.bg_color = Color(0.04, 0.06, 0.12, 0.78)
	xpsb.border_color = Color(0.45, 0.35, 0.78, 0.55)
	xpsb.set_border_width_all(1)
	xpsb.set_corner_radius_all(3)
	xpsb.content_margin_left = 5
	xpsb.content_margin_right = 5
	xpsb.content_margin_top = 1
	xpsb.content_margin_bottom = 1
	xp_strip.add_theme_stylebox_override("panel", xpsb)
	root_ctrl.add_child(xp_strip)

	var xprow := HBoxContainer.new()
	xprow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	xprow.add_theme_constant_override("separation", 5)
	xp_strip.add_child(xprow)

	_xp_lvl_lbl = Label.new()
	_xp_lvl_lbl.add_theme_font_size_override("font_size", 6)
	_xp_lvl_lbl.add_theme_color_override("font_color", Color(0.84, 0.68, 1.0))
	_xp_lvl_lbl.text = "LV.%d" % GlobalScript.pilot_level
	xprow.add_child(_xp_lvl_lbl)

	_xp_bar = ProgressBar.new()
	_xp_bar.custom_minimum_size = Vector2(0, 4)
	_xp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_xp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_xp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_xp_bar.show_percentage = false
	var xp_fill := StyleBoxFlat.new()
	xp_fill.bg_color = Color(0.75, 0.45, 1.0)
	xp_fill.set_corner_radius_all(2)
	_xp_bar.add_theme_stylebox_override("fill", xp_fill)
	xprow.add_child(_xp_bar)

	# 2. Combo Streak Badge below Pilot XP Strip
	_combo_card = PanelContainer.new()
	_combo_card.name = "ComboStreakBadge"
	_combo_card.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_combo_card.anchor_left = 1.0
	_combo_card.anchor_right = 1.0
	_combo_card.offset_left = -134.0
	_combo_card.offset_top = 50.0
	_combo_card.offset_right = -8.0
	_combo_card.offset_bottom = 80.0
	_combo_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_combo_card.visible = false
	var csb := StyleBoxFlat.new()
	csb.bg_color = Color(0.05, 0.07, 0.14, 0.85)
	csb.border_color = Color(1.0, 0.78, 0.25, 0.85)
	csb.set_border_width_all(1)
	csb.set_corner_radius_all(4)
	csb.content_margin_left = 6
	csb.content_margin_right = 6
	csb.content_margin_top = 3
	csb.content_margin_bottom = 3
	_combo_card.add_theme_stylebox_override("panel", csb)
	root_ctrl.add_child(_combo_card)

	var ccol := VBoxContainer.new()
	ccol.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ccol.add_theme_constant_override("separation", 2)
	_combo_card.add_child(ccol)

	var crow := HBoxContainer.new()
	crow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crow.add_theme_constant_override("separation", 5)
	ccol.add_child(crow)

	_combo_rank_lbl = Label.new()
	_combo_rank_lbl.add_theme_font_size_override("font_size", 11)
	_combo_rank_lbl.text = "A"
	crow.add_child(_combo_rank_lbl)

	var right_info := VBoxContainer.new()
	right_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_info.add_theme_constant_override("separation", 0)
	crow.add_child(right_info)

	_combo_cnt_lbl = Label.new()
	_combo_cnt_lbl.add_theme_font_size_override("font_size", 7)
	_combo_cnt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right_info.add_child(_combo_cnt_lbl)

	_combo_perk_lbl = Label.new()
	_combo_perk_lbl.add_theme_font_size_override("font_size", 6)
	_combo_perk_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_combo_perk_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.35))
	right_info.add_child(_combo_perk_lbl)

	_combo_bar = ProgressBar.new()
	_combo_bar.custom_minimum_size = Vector2(0, 3)
	_combo_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_combo_bar.max_value = 1.0
	_combo_bar.value = 1.0
	_combo_bar.show_percentage = false
	var cfill := StyleBoxFlat.new()
	cfill.bg_color = Color(1.0, 0.82, 0.28)
	cfill.set_corner_radius_all(1)
	_combo_bar.add_theme_stylebox_override("fill", cfill)
	ccol.add_child(_combo_bar)


func _process(delta: float) -> void:
	var cs := get_tree().current_scene
	var sid := cs.get_instance_id() if cs else -1
	if sid != _last_scene_id:
		_last_scene_id = sid
		_refresh_scene_context()

	if _hit_flash_alpha > 0.0:
		_hit_flash_alpha = maxf(0.0, _hit_flash_alpha - delta * 5.5)
		hit_reticle.queue_redraw()


func _refresh_scene_context() -> void:
	var cs := get_tree().current_scene
	if not is_instance_valid(cs):
		visible = false
		return
	var sname := cs.name
	var is_gameplay := sname == "Hub" or sname == "ProceduralLevel" or sname.begins_with("Level")
	visible = is_gameplay
	if not is_gameplay:
		boss_panel.visible = false
		return

	_sync_all()

	if sname == "Hub":
		sector_label.text = "STARSHIP HUB"
		mineral_label.text = "BANK: %dG" % GlobalScript.bank_gold
		boss_panel.visible = false
		AudioManager.play_main_music()
		if Randomizer.last_extracted_gold > 0:
			var ex := Randomizer.last_extracted_gold
			Randomizer.last_extracted_gold = 0
			_show_toast("EXTRACTED! +%d GOLD BANKED" % ex, Color(1.0, 0.88, 0.3))
	elif sname == "Level 4" or sname == "Level4":
		sector_label.text = "SECTOR %02d // TREASURY" % (Randomizer.rooms_cleared + 1)
		boss_panel.visible = false
	elif sname == "Level 8" or sname == "Level8":
		sector_label.text = "SECTOR %02d // ARMORY" % (Randomizer.rooms_cleared + 1)
		boss_panel.visible = false
	elif sname == "Level 10" or sname == "Level10" or cs.find_child("boss", true, false) != null:
		sector_label.text = "SECTOR %02d // BOSS" % (Randomizer.rooms_cleared + 1)
		boss_panel.visible = true
		_on_boss_health_changed(GlobalScript.boss_health, GlobalScript.boss_max_health)
	else:
		sector_label.text = "SECTOR %02d" % (Randomizer.rooms_cleared + 1)
		boss_panel.visible = false
		AudioManager.play_main_music()


func _sync_all() -> void:
	var hp := GlobalScript.get_player_health()
	var max_hp := GlobalScript.get_max_health()
	_last_hp = hp
	_sync_hearts(hp, max_hp, false)
	var cs := get_tree().current_scene
	if cs and cs.name == "Hub":
		mineral_label.text = "BANK: %dG" % GlobalScript.bank_gold
	elif Randomizer.get_loop_gold_mult() > 1.01:
		mineral_label.text = "%dG (x%.1f)" % [GlobalScript.minerals, Randomizer.get_loop_gold_mult()]
	else:
		mineral_label.text = "%d GOLD" % GlobalScript.minerals
	dash_bar.value = GlobalScript.dash_ratio
	parry_bar.value = GlobalScript.parry_ratio
	_on_cosmetic_changed(GlobalScript.equipped_cosmetic)
	_on_relics_changed(GlobalScript.relics)
	_on_xp_changed(GlobalScript.pilot_level, GlobalScript.pilot_xp, GlobalScript.get_xp_for_next_level())
	_on_combo_changed(GlobalScript.combo_count, GlobalScript.get_combo_rank(), GlobalScript.combo_timer / GlobalScript.COMBO_DURATION if GlobalScript.combo_count > 0 else 0.0)


func _on_xp_changed(lvl: int, xp: int, needed: int) -> void:
	if is_instance_valid(_xp_lvl_lbl):
		_xp_lvl_lbl.text = "LV.%d" % lvl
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
		_combo_cnt_lbl.text = "x%d COMBO" % count
	if _combo_perk_lbl:
		var g_pct := int(round(GlobalScript.get_combo_gold_bonus() * 100.0))
		var c_pct := int(round(GlobalScript.get_combo_crit_bonus() * 100.0))
		if g_pct > 0 or c_pct > 0:
			_combo_perk_lbl.text = "+%d%%G  +%d%%CRIT" % [g_pct, c_pct]
		else:
			_combo_perk_lbl.text = "KEEP STREAK!"
	if _combo_bar:
		_combo_bar.value = clampf(ratio, 0.0, 1.0)
	if count > _last_combo_count:
		_combo_card.pivot_offset = _combo_card.size * 0.5
		Juice.pop(_combo_card, 1.12, 0.14)
	_last_combo_count = count


func _on_level_up(new_level: int, bonus_gold: int) -> void:
	AudioManager.play_sfx("relic_claim", 0.02)
	_show_toast("PILOT LEVEL %d! +%dG BANKED" % [new_level, bonus_gold], Color(1.0, 0.88, 0.28))


func _on_bounty_completed(title: String, gold_reward: int, xp_reward: int) -> void:
	_show_toast("BOUNTY DONE: %s (+%dG, +%d XP)" % [title.to_upper(), gold_reward, xp_reward], Color(0.42, 1.0, 0.68))


func _on_synergy_unlocked(synergy_name: String, desc: String) -> void:
	AudioManager.play_sfx("relic_claim", 0.01)
	_show_toast("SYNERGY: %s — %s" % [synergy_name, desc], Color(1.0, 0.45, 0.92))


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
		mineral_label.text = "BANK: %dG" % GlobalScript.bank_gold
	elif Randomizer.get_loop_gold_mult() > 1.01:
		mineral_label.text = "%dG (x%.1f)" % [amount, Randomizer.get_loop_gold_mult()]
	else:
		mineral_label.text = "%d GOLD" % amount
	Juice.pop(mineral_label, 1.25, 0.14)


func _on_bank_changed(amount: int) -> void:
	var cs := get_tree().current_scene
	if cs and cs.name == "Hub":
		mineral_label.text = "BANK: %dG" % amount
		Juice.pop(mineral_label, 1.25, 0.14)


func _on_dash_ratio_changed(ratio: float) -> void:
	dash_bar.value = ratio
	var is_full := ratio >= 0.999
	if is_full and not _last_dash_full:
		dash_bar.modulate = Color(1.6, 1.8, 2.0)
		var dtw := dash_bar.create_tween()
		dtw.tween_property(dash_bar, "modulate", Color.WHITE, 0.22)
	_last_dash_full = is_full


func _on_parry_ratio_changed(ratio: float) -> void:
	if is_instance_valid(parry_bar):
		parry_bar.value = ratio
		parry_bar.modulate = Color(1.4, 1.35, 1.0) if ratio >= 0.999 else Color(0.65, 0.65, 0.72)


func _on_relics_changed(relics: Dictionary) -> void:
	for c in relic_row.get_children():
		relic_row.remove_child(c)
		c.queue_free()
	for k in relics.keys():
		var count: int = int(relics[k])
		if count <= 0:
			continue
		var def: Dictionary = GlobalScript.RELIC_DEFS.get(k, {})
		var rname: String = def.get("name", k)
		var rcol: Color = def.get("color", Color(0.5, 0.9, 1.0))

		var chip := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.04, 0.07, 0.14, 0.85)
		sb.border_color = Color(rcol.r, rcol.g, rcol.b, 0.85)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(3)
		sb.content_margin_left = 4
		sb.content_margin_right = 4
		sb.content_margin_top = 1
		sb.content_margin_bottom = 1
		chip.add_theme_stylebox_override("panel", sb)

		var lbl := Label.new()
		lbl.text = "%s x%d" % [rname, count]
		lbl.add_theme_font_size_override("font_size", 7)
		lbl.add_theme_color_override("font_color", rcol)
		chip.add_child(lbl)
		relic_row.add_child(chip)


func _on_relic_claimed(relic_id: String, _count: int) -> void:
	var def: Dictionary = GlobalScript.RELIC_DEFS.get(relic_id, {})
	var rname: String = def.get("name", relic_id)
	var rdesc: String = def.get("desc", "Relic Claimed")
	var rar: String = str(def.get("rarity", "common")).to_upper()
	var rcol: Color = GlobalScript.RARITY_COLORS.get(str(def.get("rarity", "common")), def.get("color", Color(0.45, 0.95, 1.0)))
	_show_toast("[%s] %s — %s" % [rar, rname.to_upper(), rdesc], rcol)


func _on_portal_unlocked() -> void:
	if not visible:
		return
	var cs := get_tree().current_scene
	if cs and cs.name == "Hub":
		return
	var msg := "BOSS DEFEATED — EXTRACT OR DESCEND" if Randomizer.is_boss_room else "SECTOR CLEAR — EXIT PORTAL UNLOCKED"
	_show_toast(msg, Color(0.32, 1.0, 0.68))


func _show_toast(msg: String, accent: Color) -> void:
	if _toast_active:
		_toast_queue.append({"msg": msg, "accent": accent})
		return
	_toast_active = true
	_display_toast(msg, accent)


func _display_toast(msg: String, accent: Color) -> void:
	toast_label.text = msg
	toast_label.add_theme_color_override("font_color", accent)
	if _toast_tween and _toast_tween.is_valid():
		_toast_tween.kill()
	toast_panel.modulate.a = 0.0
	_toast_tween = create_tween()
	_toast_tween.tween_property(toast_panel, "modulate:a", 1.0, 0.16)
	_toast_tween.tween_interval(1.8)
	_toast_tween.tween_property(toast_panel, "modulate:a", 0.0, 0.30)
	_toast_tween.tween_callback(func() -> void:
		if not _toast_queue.is_empty():
			var next: Dictionary = _toast_queue.pop_front()
			_display_toast(str(next["msg"]), next["accent"])
		else:
			_toast_active = false
	)


func _on_boss_health_changed(current: float, maximum: float) -> void:
	if boss_title:
		boss_title.text = GlobalScript.boss_name
	boss_bar.max_value = maxf(1.0, maximum)
	boss_bar.value = clampf(current, 0.0, maximum)
	boss_hp_label.text = "%d / %d" % [maxi(0, int(ceil(current))), int(maximum)]
	if current <= 0.0 and boss_panel.visible:
		var btw := boss_panel.create_tween()
		btw.tween_property(boss_panel, "modulate:a", 0.0, 0.5)
		btw.tween_callback(func():
			boss_panel.visible = false
			boss_panel.modulate.a = 1.0
		)


func _on_enemy_hit() -> void:
	_hit_flash_alpha = 1.0
	hit_reticle.queue_redraw()
