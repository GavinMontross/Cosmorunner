extends Area2D
## Illuminated 5-pod Batcave-style Suit Vault flush on FLOOR_Y (y = 0).
## Equipped suit stands empty ("WORN"); unlocked suits glow in cyan glass;
## locked suits wait as dark silhouettes behind amber security bars.
## Walk up to any pod and press [E] directly to equip or unlock.

const SUIT_ORDER: Array[String] = [
	"eva_standard",
	"crimson_vanguard",
	"obsidian_stealth",
	"emerald_void",
	"solar_prestige",
]
const POD_SPACING: float = 24.0
const POD_W: float = 20.0
const POD_H: float = 34.0

var _in_range: bool = false
var _focused_idx: int = -1
var _player_ref: Node2D
var _pods: Array[Dictionary] = []
var _prompt: Label
var _anim_t: float = 0.0


func _ready() -> void:
	collision_layer = 0
	collision_mask = 1
	monitoring = true

	var col := CollisionShape2D.new()
	var shp := RectangleShape2D.new()
	shp.size = Vector2(126, 36)
	col.shape = shp
	col.position = Vector2(0, -18)
	add_child(col)

	_build_vault_visuals()
	_refresh_all_pods()

	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	if not GlobalScript.cosmetic_changed.is_connected(_on_cosmetic_or_bank_changed):
		GlobalScript.cosmetic_changed.connect(_on_cosmetic_or_bank_changed)
	if not GlobalScript.bank_changed.is_connected(_on_bank_changed):
		GlobalScript.bank_changed.connect(_on_bank_changed)


func _exit_tree() -> void:
	if GlobalScript.cosmetic_changed.is_connected(_on_cosmetic_or_bank_changed):
		GlobalScript.cosmetic_changed.disconnect(_on_cosmetic_or_bank_changed)
	if GlobalScript.bank_changed.is_connected(_on_bank_changed):
		GlobalScript.bank_changed.disconnect(_on_bank_changed)


func _on_cosmetic_or_bank_changed(_id: String) -> void:
	_refresh_all_pods()


func _on_bank_changed(_amt: int) -> void:
	_refresh_all_pods()
	_update_prompt()


func _build_vault_visuals() -> void:
	# Outer armored bulkhead frame (126x42 flush on y=0)
	_add_rect(self, Rect2(-63, -42, 126, 42), Color(0.06, 0.09, 0.14, 1.0), -3)
	_add_rect(self, Rect2(-63, -42, 126, 3), Color(0.20, 0.28, 0.40, 1.0), -2)
	_add_rect(self, Rect2(-63, -3, 126, 3), Color(0.18, 0.25, 0.36, 1.0), -1)
	# Overhead rail light strip
	_add_rect(self, Rect2(-59, -39, 118, 1.5), Color(0.32, 0.90, 1.0, 0.72), -2)
	# Side bevel pillars
	_add_rect(self, Rect2(-63, -42, 3, 42), Color(0.16, 0.22, 0.32, 1.0), -1)
	_add_rect(self, Rect2(60, -42, 3, 42), Color(0.16, 0.22, 0.32, 1.0), -1)

	for i in range(SUIT_ORDER.size()):
		var cid: String = SUIT_ORDER[i]
		var cdef: Dictionary = GlobalScript.COSMETIC_DEFS.get(cid, {})
		var px: float = (float(i) - 2.0) * POD_SPACING

		var pod := Node2D.new()
		pod.name = "Pod_%s" % cid
		pod.position = Vector2(px, 0)
		add_child(pod)

		# Dark recessed alcove backing
		_add_rect(pod, Rect2(-POD_W * 0.5, -POD_H - 3.0, POD_W, POD_H), Color(0.03, 0.045, 0.08, 1.0), -2)
		# Heavy pedestal base
		_add_rect(pod, Rect2(-POD_W * 0.5, -4.0, POD_W, 4.0), Color(0.15, 0.21, 0.31, 1.0), 0)
		var ring_glow := ColorRect.new()
		ring_glow.position = Vector2(-7.0, -4.5)
		ring_glow.size = Vector2(14.0, 1.5)
		ring_glow.color = Color(0.28, 0.92, 1.0, 0.85)
		ring_glow.z_index = 1
		pod.add_child(ring_glow)

		# Overhead emitter cap & LED
		_add_rect(pod, Rect2(-POD_W * 0.5, -POD_H - 6.0, POD_W, 4.0), Color(0.16, 0.23, 0.34, 1.0), 0)
		var led := ColorRect.new()
		led.position = Vector2(-2.0, -POD_H - 4.5)
		led.size = Vector2(4.0, 1.5)
		led.color = Color(0.28, 0.92, 1.0)
		led.z_index = 1
		pod.add_child(led)

		# Subtle interior spotlight glow
		var glow := Sprite2D.new()
		glow.texture = Juice.get_glow_tex()
		glow.material = Juice.get_add_mat()
		glow.position = Vector2(0, -19.0)
		glow.scale = Vector2(0.32, 0.48)
		glow.modulate = Color(0.3, 0.85, 1.0, 0.25)
		glow.z_index = -1
		pod.add_child(glow)

		# Real suit variant Sprite2D preview
		var spr := Sprite2D.new()
		var spath: String = str(cdef.get("sheet", ""))
		if spath != "" and ResourceLoader.exists(spath):
			spr.texture = load(spath)
		spr.hframes = 8
		spr.vframes = 9
		spr.frame = 0
		spr.scale = Vector2(0.75, 0.75)
		spr.position = Vector2(0, -16.5)
		spr.z_index = 0
		pod.add_child(spr)

		# Glass containment door
		var glass := ColorRect.new()
		glass.position = Vector2(-POD_W * 0.5 + 1.5, -POD_H - 2.0)
		glass.size = Vector2(POD_W - 3.0, POD_H - 2.0)
		glass.color = Color(0.32, 0.90, 1.0, 0.16)
		glass.z_index = 1
		pod.add_child(glass)

		# Diagonal glass glare line
		var glare := Line2D.new()
		glare.width = 1.0
		glare.default_color = Color(0.85, 0.96, 1.0, 0.22)
		glare.points = PackedVector2Array([Vector2(-6, -12), Vector2(4, -30)])
		glare.z_index = 1
		pod.add_child(glare)

		# Horizontal amber security lock bars (visible only while locked)
		var lock_bars := Node2D.new()
		lock_bars.z_index = 2
		_add_rect(lock_bars, Rect2(-POD_W * 0.5 + 1.0, -24.0, POD_W - 2.0, 1.5), Color(1.0, 0.66, 0.18, 0.78), 2)
		_add_rect(lock_bars, Rect2(-POD_W * 0.5 + 1.0, -13.0, POD_W - 2.0, 1.5), Color(1.0, 0.66, 0.18, 0.78), 2)
		pod.add_child(lock_bars)

		# Focus highlight frame (visible when player stands in front of this pod)
		var frame := Line2D.new()
		frame.width = 1.2
		frame.closed = true
		frame.default_color = Color(1.0, 1.0, 1.0, 0.85)
		frame.points = PackedVector2Array([
			Vector2(-POD_W * 0.5, -POD_H - 6.0),
			Vector2(POD_W * 0.5, -POD_H - 6.0),
			Vector2(POD_W * 0.5, 0.0),
			Vector2(-POD_W * 0.5, 0.0),
		])
		frame.visible = false
		frame.z_index = 3
		pod.add_child(frame)

		# Pod borders (thin separators)
		_add_rect(pod, Rect2(-POD_W * 0.5, -POD_H - 2.0, 1.0, POD_H - 2.0), Color(0.22, 0.30, 0.42), 2)
		_add_rect(pod, Rect2(POD_W * 0.5 - 1.0, -POD_H - 2.0, 1.0, POD_H - 2.0), Color(0.22, 0.30, 0.42), 2)

		_pods.append({
			"id": cid,
			"x": px,
			"pod": pod,
			"spr": spr,
			"glass": glass,
			"glare": glare,
			"lock_bars": lock_bars,
			"led": led,
			"ring": ring_glow,
			"glow": glow,
			"frame": frame,
		})

	_prompt = Label.new()
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.size = Vector2(130, 14)
	_prompt.position = Vector2(-65, -56)
	_prompt.add_theme_font_size_override("font_size", 6)
	_prompt.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.95))
	_prompt.add_theme_constant_override("outline_size", 2)
	_prompt.z_index = 10
	_prompt.visible = false
	add_child(_prompt)


func _refresh_all_pods() -> void:
	for p in _pods:
		var cid: String = str(p["id"])
		var cdef: Dictionary = GlobalScript.COSMETIC_DEFS.get(cid, {})
		var suit_col: Color = cdef.get("suit", Color.WHITE)
		var equipped: bool = GlobalScript.equipped_cosmetic == cid
		var owned: bool = cid in GlobalScript.unlocked_cosmetics

		var spr: Sprite2D = p["spr"]
		var glass: ColorRect = p["glass"]
		var glare: Line2D = p["glare"]
		var lock_bars: Node2D = p["lock_bars"]
		var led: ColorRect = p["led"]
		var ring: ColorRect = p["ring"]
		var glow: Sprite2D = p["glow"]

		if equipped:
			# Glass open & suit worn by the player — pod stands empty and lit green-cyan
			spr.visible = false
			glass.visible = false
			glare.visible = false
			lock_bars.visible = false
			led.color = Color(0.28, 1.0, 0.56)
			ring.color = Color(0.28, 1.0, 0.62, 0.95)
			glow.modulate = Color(0.28, 1.0, 0.62, 0.34)
		elif owned:
			# Stored unlocked suit inside cyan-tinted glass
			spr.visible = true
			spr.modulate = Color.WHITE
			glass.visible = true
			glass.color = Color(0.32, 0.90, 1.0, 0.14)
			glare.visible = true
			lock_bars.visible = false
			led.color = Color(0.32, 0.94, 1.0)
			ring.color = Color(suit_col.r, suit_col.g, suit_col.b, 0.85)
			glow.modulate = Color(0.32, 0.90, 1.0, 0.24)
		else:
			# Locked silhouette behind amber containment glass & security bars
			spr.visible = true
			spr.modulate = Color(0.14, 0.18, 0.26, 0.92)
			glass.visible = true
			glass.color = Color(1.0, 0.62, 0.14, 0.16)
			glare.visible = true
			lock_bars.visible = true
			led.color = Color(1.0, 0.66, 0.18)
			ring.color = Color(1.0, 0.58, 0.18, 0.55)
			glow.modulate = Color(1.0, 0.56, 0.16, 0.14)


func _process(delta: float) -> void:
	_anim_t += delta
	if not _in_range or not is_instance_valid(_player_ref) or GlobalScript.modal_ui_open:
		if _focused_idx != -1:
			_set_focus(-1)
		return

	var local_x := to_local(_player_ref.global_position).x
	var best_idx := 0
	var best_d := 9999.0
	for i in range(_pods.size()):
		var d := absf(local_x - float(_pods[i]["x"]))
		if d < best_d:
			best_d = d
			best_idx = i
	if best_idx != _focused_idx:
		_set_focus(best_idx)
	if _focused_idx >= 0 and _prompt:
		_prompt.position.y = -55.0 + sin(_anim_t * 3.5) * 1.2


func _set_focus(idx: int) -> void:
	_focused_idx = idx
	for i in range(_pods.size()):
		var p: Dictionary = _pods[i]
		var frame: Line2D = p["frame"]
		frame.visible = (i == idx)
		if i == idx:
			var cid: String = str(p["id"])
			var owned: bool = cid in GlobalScript.unlocked_cosmetics
			var equipped: bool = GlobalScript.equipped_cosmetic == cid
			var cost: int = int(GlobalScript.COSMETIC_DEFS.get(cid, {}).get("cost", 0))
			frame.default_color = Color(0.28, 1.0, 0.58, 0.9) if equipped else (Color(0.38, 0.96, 1.0, 0.95) if owned else (Color(1.0, 0.86, 0.28, 0.95) if GlobalScript.bank_gold >= cost else Color(1.0, 0.42, 0.34, 0.85)))
	_update_prompt()


func _update_prompt() -> void:
	if not _prompt:
		return
	if _focused_idx < 0 or _focused_idx >= _pods.size() or not _in_range or GlobalScript.modal_ui_open:
		_prompt.visible = false
		return
	var p: Dictionary = _pods[_focused_idx]
	var cid: String = str(p["id"])
	var cdef: Dictionary = GlobalScript.COSMETIC_DEFS.get(cid, {})
	var cname: String = str(cdef.get("name", cid)).to_upper()
	var cost: int = int(cdef.get("cost", 0))
	var equipped: bool = GlobalScript.equipped_cosmetic == cid
	var owned: bool = cid in GlobalScript.unlocked_cosmetics

	if equipped:
		_prompt.text = "%s [WORN]" % cname
		_prompt.add_theme_color_override("font_color", Color(0.36, 1.0, 0.62))
	elif owned:
		_prompt.text = "[E] EQUIP %s" % cname
		_prompt.add_theme_color_override("font_color", Color(0.45, 0.96, 1.0))
	elif GlobalScript.bank_gold >= cost:
		_prompt.text = "[E] UNLOCK %s (%dG)" % [cname, cost]
		_prompt.add_theme_color_override("font_color", Color(1.0, 0.88, 0.30))
	else:
		_prompt.text = "%s (%dG)" % [cname, cost]
		_prompt.add_theme_color_override("font_color", Color(1.0, 0.48, 0.38))

	_prompt.position.x = float(p["x"]) - _prompt.size.x * 0.5
	_prompt.visible = true


func _input(event: InputEvent) -> void:
	if not _in_range or _focused_idx < 0 or GlobalScript.modal_ui_open or get_tree().paused or SceneTransition.is_transitioning:
		return
	if event.is_action_pressed("interact") and not event.is_echo():
		get_viewport().set_input_as_handled()
		_interact_pod(_focused_idx)


func _interact_pod(idx: int) -> void:
	if idx < 0 or idx >= _pods.size():
		return
	var p: Dictionary = _pods[idx]
	var cid: String = str(p["id"])
	var cdef: Dictionary = GlobalScript.COSMETIC_DEFS.get(cid, {})
	var cost: int = int(cdef.get("cost", 0))
	var pod_pos: Vector2 = (p["pod"] as Node2D).global_position + Vector2(0, -18.0)
	var world := get_tree().current_scene

	if GlobalScript.equipped_cosmetic == cid:
		return
	var was_owned: bool = cid in GlobalScript.unlocked_cosmetics
	if GlobalScript.buy_or_equip_cosmetic(cid):
		AudioManager.play_sfx("relic_claim", 0.02)
		if world:
			var burst_col := Color(0.35, 0.96, 1.0) if was_owned else Color(1.0, 0.86, 0.28)
			Juice.ring(world, pod_pos, burst_col, 24.0, 0.28, 1.8)
			Juice.energy_burst(world, pod_pos, burst_col, Vector2.UP, 10 if was_owned else 16)
		_refresh_all_pods()
		_set_focus(_focused_idx)
	else:
		AudioManager.play_sfx("ui_error", 0.02)
		if world:
			Juice.damage_number(world, pod_pos + Vector2(0, -12), "NEED %dG" % cost, {"color": Color(1.0, 0.42, 0.36)})


func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player"):
		_in_range = true
		_player_ref = body as Node2D


func _on_body_exited(body: Node) -> void:
	if body.is_in_group("player"):
		_in_range = false
		_player_ref = null
		_set_focus(-1)


func _add_rect(parent: Node, r: Rect2, col: Color, z: int) -> void:
	var cr := ColorRect.new()
	cr.position = r.position
	cr.size = r.size
	cr.color = col
	cr.z_index = z
	parent.add_child(cr)
