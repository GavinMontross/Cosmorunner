extends Area2D
## Hub Hangar & Armory Command Terminal:
## 5-tab progression center for Unlockable Weapons, Meaningful Permanent Upgrades,
## Bespoke Suit Cosmetics, Hyperion MK-I/II/III Ship Tiers, and Active Bounties.

const THEME_RES := preload("res://Assets/UI/SciFiTheme.tres")

var _in_range: bool = false
var _ui_open: bool = false
var _active_tab: String = "WEAPONS"

@onready var _prompt: Label = $Prompt
@onready var _glow: Sprite2D = $Glow
@onready var _ui_layer: CanvasLayer = $ShopLayer
@onready var _bank_lbl: Label = $ShopLayer/Root/Center/Panel/Col/Header/BankLbl
@onready var _body_col: VBoxContainer = $ShopLayer/Root/Center/Panel/Col/Body


func _ready() -> void:
	if _glow:
		_glow.texture = Juice.get_glow_tex()
		_glow.material = Juice.get_add_mat()
		_glow.modulate = Color(0.32, 0.92, 1.0, 0.45)
	if _prompt:
		_prompt.visible = false
	if _ui_layer:
		_ui_layer.visible = false
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	GlobalScript.ship_upgraded.connect(_on_ship_upgraded)
	GlobalScript.bounties_changed.connect(_on_bounties_changed)
	_apply_hub_ship_visuals()


func _exit_tree() -> void:
	if GlobalScript.ship_upgraded.is_connected(_on_ship_upgraded):
		GlobalScript.ship_upgraded.disconnect(_on_ship_upgraded)
	if GlobalScript.bounties_changed.is_connected(_on_bounties_changed):
		GlobalScript.bounties_changed.disconnect(_on_bounties_changed)
	if _ui_open:
		GlobalScript.modal_ui_open = false


func _on_bounties_changed() -> void:
	if _ui_open and _active_tab == "BOUNTIES":
		_rebuild_shop()


func _apply_hub_ship_visuals() -> void:
	var hub := get_tree().current_scene
	if not hub or hub.name != "Hub":
		return
	var upgraded := GlobalScript.ship_tier >= 2
	for lname in ["PointLight2D", "PointLight2D2", "PointLight2D3"]:
		var pl := hub.get_node_or_null(lname) as PointLight2D
		if pl and upgraded:
			pl.color = Color(0.28, 0.92, 1.0, 1.0)
			pl.energy = maxf(pl.energy, 0.9)


func _on_ship_upgraded(_tier: int) -> void:
	_apply_hub_ship_visuals()
	var hub := get_tree().current_scene
	if hub:
		Juice.ring(hub, global_position + Vector2(0, -14), Color(0.28, 0.94, 1.0), 40.0, 0.35, 2.0)
		Juice.energy_burst(hub, global_position + Vector2(0, -14), Color(0.28, 0.94, 1.0), Vector2.UP, 14)
		Juice.play_fx(hub, "fire_sparks", global_position + Vector2(0, -14), {"scale": 0.55, "color": Color(0.5, 0.95, 1.0)})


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
			close_shop()
		return
	if GlobalScript.modal_ui_open or get_tree().paused or SceneTransition.is_transitioning:
		return
	if _in_range and event.is_action_pressed("interact") and not event.is_echo():
		get_viewport().set_input_as_handled()
		open_shop()


func open_shop() -> void:
	_ui_open = true
	GlobalScript.modal_ui_open = true
	if _prompt:
		_prompt.visible = false
	_rebuild_shop()
	_ui_layer.visible = true
	get_tree().paused = true


func close_shop() -> void:
	_ui_open = false
	GlobalScript.modal_ui_open = false
	_ui_layer.visible = false
	get_tree().paused = false
	if _in_range and _prompt:
		_prompt.visible = true


func _can_afford_tab(tab_name: String) -> bool:
	var bg := GlobalScript.bank_gold
	match tab_name:
		"WEAPONS":
			for wid in GlobalScript.WEAPON_DEFS.keys():
				if not (wid in GlobalScript.unlocked_weapons):
					var wd: Dictionary = GlobalScript.WEAPON_DEFS[wid]
					if GlobalScript.ship_tier >= int(wd.get("tier_req", 1)) and bg >= int(wd.get("cost", 0)):
						return true
		"UPGRADES":
			for uid in GlobalScript.PERM_UPGRADE_DEFS.keys():
				var ud: Dictionary = GlobalScript.PERM_UPGRADE_DEFS[uid]
				var r: int = int(GlobalScript.perm_upgrades.get(uid, 0))
				if r < int(ud["max_rank"]):
					var reqs: Array = ud.get("tier_reqs", [])
					var rt: int = int(reqs[r]) if r < reqs.size() else 1
					if GlobalScript.ship_tier >= rt and bg >= int(ud["costs"][r]):
						return true
		"SUITS":
			for cid in GlobalScript.COSMETIC_DEFS.keys():
				if not (cid in GlobalScript.unlocked_cosmetics) and bg >= int(GlobalScript.COSMETIC_DEFS[cid]["cost"]):
					return true
		"SHIP":
			if GlobalScript.ship_tier < 2 and bg >= GlobalScript.SHIP_UPGRADE_COST:
				return true
			if GlobalScript.ship_tier == 2 and GlobalScript.has_unlocked_all_ship_items() and bg >= GlobalScript.SHIP_MK3_COST:
				return true
	return false


func _rebuild_shop() -> void:
	if _bank_lbl:
		_bank_lbl.text = "LV.%d  |  BANK: %dG" % [GlobalScript.pilot_level, GlobalScript.bank_gold]
	for c in _body_col.get_children():
		_body_col.remove_child(c)
		c.queue_free()

	# Tab Navigation Bar
	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 4)
	_body_col.add_child(tab_row)

	for tname in ["WEAPONS", "UPGRADES", "SUITS", "SHIP", "BOUNTIES"]:
		var tb := Button.new()
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.add_theme_font_size_override("font_size", 7)
		var afford := _can_afford_tab(tname)
		tb.text = (tname + " *") if afford else tname
		var is_cur: bool = _active_tab == tname
		tb.add_theme_color_override("font_color", Color(0.45, 0.96, 1.0) if is_cur else (Color(1.0, 0.88, 0.30) if afford else Color(0.75, 0.82, 0.92)))
		tb.disabled = is_cur
		tb.pressed.connect(func():
			_active_tab = tname
			_rebuild_shop()
		)
		tab_row.add_child(tb)

	# Compact Pilot Rank XP Bar inside Hangar
	var xp_row := HBoxContainer.new()
	xp_row.add_theme_constant_override("separation", 6)
	_body_col.add_child(xp_row)

	var xl := Label.new()
	xl.text = "PILOT RANK %d  (+%d%% GOLD, +%d%% CRIT)" % [GlobalScript.pilot_level, mini(45, (GlobalScript.pilot_level - 1) * 3), mini(20, GlobalScript.pilot_level - 1)]
	xl.add_theme_font_size_override("font_size", 6)
	xl.add_theme_color_override("font_color", Color(0.84, 0.65, 1.0))
	xp_row.add_child(xl)

	var xbar := ProgressBar.new()
	xbar.custom_minimum_size = Vector2(0, 5)
	xbar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	xbar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	xbar.max_value = float(GlobalScript.get_xp_for_next_level())
	xbar.value = float(GlobalScript.pilot_xp)
	xbar.show_percentage = false
	var xfill := StyleBoxFlat.new()
	xfill.bg_color = Color(0.75, 0.45, 1.0)
	xfill.set_corner_radius_all(2)
	xbar.add_theme_stylebox_override("fill", xfill)
	xp_row.add_child(xbar)

	var xnum := Label.new()
	xnum.text = "%d/%d" % [GlobalScript.pilot_xp, GlobalScript.get_xp_for_next_level()]
	xnum.add_theme_font_size_override("font_size", 6)
	xnum.add_theme_color_override("font_color", Color(0.74, 0.82, 0.94))
	xp_row.add_child(xnum)

	match _active_tab:
		"WEAPONS":
			_build_weapons_tab()
		"UPGRADES":
			_build_upgrades_tab()
		"SUITS":
			_build_suits_tab()
		"SHIP":
			_build_ship_tab()
		"BOUNTIES":
			_build_bounties_tab()


func _build_weapons_tab() -> void:
	for wid in GlobalScript.WEAPON_DEFS.keys():
		var wd: Dictionary = GlobalScript.WEAPON_DEFS[wid]
		var owned: bool = wid in GlobalScript.unlocked_weapons
		var equipped: bool = GlobalScript.equipped_weapon == wid
		var tier_req: int = int(wd.get("tier_req", 1))
		var cost: int = int(wd.get("cost", 0))

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		_body_col.add_child(row)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 0)
		row.add_child(info)

		var nl := Label.new()
		nl.text = str(wd["name"])
		nl.add_theme_font_size_override("font_size", 8)
		nl.add_theme_color_override("font_color", wd["color"])
		info.add_child(nl)

		var dl := Label.new()
		dl.text = str(wd["desc"])
		dl.add_theme_font_size_override("font_size", 6)
		dl.add_theme_color_override("font_color", Color(0.75, 0.82, 0.92))
		info.add_child(dl)

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(96, 20)
		btn.add_theme_font_size_override("font_size", 7)
		if equipped:
			btn.text = "EQUIPPED"
			btn.disabled = true
		elif owned:
			btn.text = "EQUIP"
			btn.pressed.connect(func():
				GlobalScript.buy_or_equip_weapon(wid)
				AudioManager.play_sfx("relic_claim", 0.02)
				_rebuild_shop()
			)
		elif GlobalScript.ship_tier < tier_req:
			btn.text = "REQ MK-II (%dG)" % cost
			btn.disabled = true
		else:
			btn.text = "BUY (%dG)" % cost
			btn.disabled = GlobalScript.bank_gold < cost
			btn.pressed.connect(func():
				if GlobalScript.buy_or_equip_weapon(wid):
					AudioManager.play_sfx("relic_claim", 0.02)
					_rebuild_shop()
				else:
					AudioManager.play_sfx("ui_error", 0.02)
			)
		row.add_child(btn)


func _build_upgrades_tab() -> void:
	for uid in GlobalScript.PERM_UPGRADE_DEFS.keys():
		var def: Dictionary = GlobalScript.PERM_UPGRADE_DEFS[uid]
		var rank: int = int(GlobalScript.perm_upgrades.get(uid, 0))
		var max_r: int = int(def["max_rank"])
		var reqs: Array = def.get("tier_reqs", [])
		var req_tier: int = int(reqs[rank]) if rank < reqs.size() else 1

		var pips := ""
		for i in max_r:
			pips += "[*] " if i < rank else "[ ] "

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		_body_col.add_child(row)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 0)
		row.add_child(info)

		var nl := Label.new()
		nl.text = "%s  %s" % [def["name"], pips.strip_edges()]
		nl.add_theme_font_size_override("font_size", 7)
		nl.add_theme_color_override("font_color", Color(0.45, 0.94, 1.0))
		info.add_child(nl)

		var dl := Label.new()
		dl.text = str(def["desc"])
		dl.add_theme_font_size_override("font_size", 6)
		dl.add_theme_color_override("font_color", Color(0.75, 0.82, 0.92))
		info.add_child(dl)

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(92, 18)
		btn.add_theme_font_size_override("font_size", 7)
		if rank >= max_r:
			btn.text = "MAXED"
			btn.disabled = true
		elif GlobalScript.ship_tier < req_tier:
			btn.text = "REQ MK-II (%dG)" % int(def["costs"][rank])
			btn.disabled = true
		else:
			var cost: int = int(def["costs"][rank])
			btn.text = "UPGRADE (%dG)" % cost
			btn.disabled = GlobalScript.bank_gold < cost
			btn.pressed.connect(func():
				if GlobalScript.buy_perm_upgrade(uid):
					AudioManager.play_sfx("relic_claim", 0.02)
					_rebuild_shop()
				else:
					AudioManager.play_sfx("ui_error", 0.02)
			)
		row.add_child(btn)


func _build_suits_tab() -> void:
	for cid in GlobalScript.COSMETIC_DEFS.keys():
		var cdef: Dictionary = GlobalScript.COSMETIC_DEFS[cid]
		var owned: bool = cid in GlobalScript.unlocked_cosmetics
		var equipped: bool = GlobalScript.equipped_cosmetic == cid

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		_body_col.add_child(row)

		var swatch := ColorRect.new()
		swatch.custom_minimum_size = Vector2(12, 12)
		swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		swatch.color = cdef["suit"]
		row.add_child(swatch)

		var nl := Label.new()
		nl.text = str(cdef["name"])
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nl.add_theme_font_size_override("font_size", 8)
		nl.add_theme_color_override("font_color", cdef["suit"])
		row.add_child(nl)

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(96, 18)
		btn.add_theme_font_size_override("font_size", 7)
		if equipped:
			btn.text = "EQUIPPED"
			btn.disabled = true
		elif owned:
			btn.text = "EQUIP"
			btn.pressed.connect(func():
				GlobalScript.buy_or_equip_cosmetic(cid)
				AudioManager.play_sfx("relic_claim", 0.02)
				_rebuild_shop()
			)
		else:
			var ccost: int = int(cdef["cost"])
			btn.text = "BUY (%dG)" % ccost
			btn.disabled = GlobalScript.bank_gold < ccost
			btn.pressed.connect(func():
				if GlobalScript.buy_or_equip_cosmetic(cid):
					AudioManager.play_sfx("relic_claim", 0.02)
					_rebuild_shop()
				else:
					AudioManager.play_sfx("ui_error", 0.02)
			)
		row.add_child(btn)


func _build_ship_tab() -> void:
	var tier := GlobalScript.ship_tier
	var info := Label.new()
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_theme_font_size_override("font_size", 7)
	info.add_theme_color_override("font_color", Color(0.84, 0.90, 0.98))
	info.text = "ACTIVE CLASS: HYPERION MK-%s\nExpanding your starship enlarges the Hub deck and unlocks upper Armory Tiers + Flagship Weapons." % ("I" if tier == 1 else ("II" if tier == 2 else "III"))
	_body_col.add_child(info)

	if tier < 2:
		var btn2 := Button.new()
		btn2.add_theme_font_size_override("font_size", 8)
		btn2.text = "UPGRADE TO HYPERION MK-II (%d GOLD) — Unlocks SMG & Rank 2-3 Upgrades" % GlobalScript.SHIP_UPGRADE_COST
		btn2.disabled = GlobalScript.bank_gold < GlobalScript.SHIP_UPGRADE_COST
		btn2.pressed.connect(func():
			if GlobalScript.unlock_ship_upgrade():
				AudioManager.play_sfx("relic_claim", 0.02)
				_rebuild_shop()
			else:
				AudioManager.play_sfx("ui_error", 0.02)
		)
		_body_col.add_child(btn2)
	elif tier == 2:
		var ranks := GlobalScript.get_total_upgrade_ranks()
		var btn3 := Button.new()
		btn3.add_theme_font_size_override("font_size", 8)
		if ranks < 6:
			btn3.text = "HYPERION MK-III (%dG) — Own %d / 6 Permanent Upgrade Ranks first" % [GlobalScript.SHIP_MK3_COST, ranks]
			btn3.disabled = true
		else:
			btn3.text = "UPGRADE TO HYPERION MK-III FLAGSHIP (%d GOLD)" % GlobalScript.SHIP_MK3_COST
			btn3.disabled = GlobalScript.bank_gold < GlobalScript.SHIP_MK3_COST
			btn3.pressed.connect(func():
				if GlobalScript.unlock_mk3_upgrade():
					AudioManager.play_sfx("relic_claim", 0.02)
					_rebuild_shop()
				else:
					AudioManager.play_sfx("ui_error", 0.02)
			)
		_body_col.add_child(btn3)
	else:
		var max_lbl := Label.new()
		max_lbl.text = "HYPERION MK-III FLAGSHIP MAXED — ALL SYSTEMS ONLINE"
		max_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		max_lbl.add_theme_font_size_override("font_size", 8)
		max_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.30))
		_body_col.add_child(max_lbl)


func _build_bounties_tab() -> void:
	var hdr := Label.new()
	hdr.text = "ACTIVE BOUNTY CONTRACTS (AUTO-REFILL ON COMPLETION)  |  TOTAL DONE: %d" % GlobalScript.total_bounties_completed
	hdr.add_theme_font_size_override("font_size", 6)
	hdr.add_theme_color_override("font_color", Color(0.45, 1.0, 0.72))
	_body_col.add_child(hdr)

	for b in GlobalScript.active_bounties:
		var panel := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.05, 0.08, 0.16, 0.85)
		sb.border_color = Color(0.32, 0.72, 0.92, 0.55)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(3)
		sb.content_margin_left = 6
		sb.content_margin_right = 6
		sb.content_margin_top = 4
		sb.content_margin_bottom = 4
		panel.add_theme_stylebox_override("panel", sb)
		_body_col.add_child(panel)

		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 2)
		panel.add_child(col)

		var top := HBoxContainer.new()
		col.add_child(top)
		var tl := Label.new()
		tl.text = "%s — %s" % [str(b["title"]).to_upper(), str(b["desc"])]
		tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tl.add_theme_font_size_override("font_size", 7)
		tl.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0))
		top.add_child(tl)

		var rl := Label.new()
		rl.text = "+%dG  +%d XP" % [int(b["gold"]), int(b["xp"])]
		rl.add_theme_font_size_override("font_size", 7)
		rl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.28))
		top.add_child(rl)

		var prog_row := HBoxContainer.new()
		prog_row.add_theme_constant_override("separation", 6)
		col.add_child(prog_row)

		var pb := ProgressBar.new()
		pb.custom_minimum_size = Vector2(0, 5)
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pb.max_value = float(b["target"])
		pb.value = float(b["progress"])
		pb.show_percentage = false
		var pfill := StyleBoxFlat.new()
		pfill.bg_color = Color(0.32, 0.96, 0.65)
		pfill.set_corner_radius_all(2)
		pb.add_theme_stylebox_override("fill", pfill)
		prog_row.add_child(pb)

		var pl := Label.new()
		pl.text = "%d / %d" % [int(b["progress"]), int(b["target"])]
		pl.add_theme_font_size_override("font_size", 6)
		pl.add_theme_color_override("font_color", Color(0.75, 0.84, 0.94))
		prog_row.add_child(pl)
