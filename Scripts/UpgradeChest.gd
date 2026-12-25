extends Area2D

const IMPACT_RELICS: Array[String] = [
	"spread_shot", "pierce", "ricochet", "homing",
	"explosive", "chain_lightning", "dash_nova", "lifesteal",
	"crit_visor", "vamp_frenzy", "orbital_drones",
]

@export var gold_cost: int = 10
@export var relic_id: String = ""
@export var choice_group: String = ""
@export var show_relic_in_prompt: bool = false
@export var prioritize_impactful: bool = false

var _in_range: bool = false
var _opened: bool = false

@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var _glow: Sprite2D = $Glow
@onready var _label: Label = $Label


func _ready() -> void:
	add_to_group("upgrade_chest")
	if choice_group != "":
		add_to_group(choice_group)
	if gold_cost > 0 and get_parent() and str(get_parent().name) in ["Level 4", "Level4", "Level 8", "Level8"]:
		gold_cost += Randomizer.get_loop() * 10

	_assign_unique_relic()

	if _sprite:
		_sprite.play("idle")
	if _glow:
		_glow.texture = Juice.get_glow_tex()
		_glow.material = Juice.get_add_mat()
		var info: Dictionary = GlobalScript.RELIC_DEFS.get(relic_id, {})
		var c: Color = info.get("color", Color(1.0, 0.82, 0.25))
		_glow.modulate = Color(c.r, c.g, c.b, 0.36) if show_relic_in_prompt else Color(1.0, 0.82, 0.25, 0.36)
	if _label:
		_label.visible = false
		_refresh_label()

	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_deferred_snap()


func _assign_unique_relic() -> void:
	var used := {}
	for other in get_tree().get_nodes_in_group("upgrade_chest"):
		if other != self and is_instance_valid(other) and "relic_id" in other and other.relic_id != "":
			used[other.relic_id] = true

	if relic_id != "" and GlobalScript.RELIC_DEFS.has(relic_id) and not used.has(relic_id):
		return

	var pool: Array[String] = []
	if prioritize_impactful:
		for k in IMPACT_RELICS:
			if GlobalScript.RELIC_DEFS.has(k) and not used.has(k):
				pool.append(k)
	if pool.is_empty():
		for k in GlobalScript.RELIC_DEFS.keys():
			if not used.has(k):
				pool.append(k)
	if pool.is_empty():
		for k in GlobalScript.RELIC_DEFS.keys():
			pool.append(k)
	relic_id = pool.pick_random()


func _deferred_snap() -> void:
	if not is_inside_tree():
		return
	await get_tree().physics_frame
	if not is_inside_tree():
		return
	await get_tree().physics_frame
	if not is_instance_valid(self) or not is_inside_tree() or _opened:
		return
	var w2d := get_world_2d()
	if not w2d:
		return
	var space := w2d.direct_space_state
	if not space:
		return
	var q := PhysicsRayQueryParameters2D.create(global_position + Vector2(0, -6), global_position + Vector2(0, 64), 12)
	q.collide_with_areas = false
	var hit := space.intersect_ray(q)
	if not hit.is_empty():
		global_position = Vector2(hit["position"])


func _process(_delta: float) -> void:
	if _opened:
		return
	if _in_range:
		_refresh_label()


func _refresh_label() -> void:
	if not _label:
		return
	var info: Dictionary = GlobalScript.RELIC_DEFS.get(relic_id, {})
	var rarity: String = str(info.get("rarity", "common")).to_upper()
	var rar_col: Color = GlobalScript.RARITY_COLORS.get(str(info.get("rarity", "common")), Color(0.45, 0.96, 1.0))
	if show_relic_in_prompt or (gold_cost == 0 and choice_group != ""):
		var rname: String = info.get("name", relic_id)
		var rdesc: String = info.get("desc", "")
		if gold_cost > 0:
			_label.text = "[E] [%s] %s (%dG)\n%s" % [rarity, rname, gold_cost, rdesc]
			var affordable := GlobalScript.minerals >= gold_cost
			_label.add_theme_color_override("font_color", rar_col if affordable else Color(1.0, 0.44, 0.44))
		else:
			_label.text = "[E] [%s] %s\n%s" % [rarity, rname, rdesc]
			_label.add_theme_color_override("font_color", rar_col)
	elif gold_cost > 0:
		_label.text = "[E] Open Chest (%dG)" % gold_cost
		var affordable := GlobalScript.minerals >= gold_cost
		_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.28) if affordable else Color(1.0, 0.44, 0.44))
	else:
		_label.text = "[E] Open Relic Chest"
		_label.add_theme_color_override("font_color", Color(0.45, 0.96, 1.0))


func _on_body_entered(body: Node) -> void:
	if _opened:
		return
	if body.is_in_group("player"):
		_in_range = true
		_refresh_label()
		if _label:
			_label.visible = true


func _on_body_exited(body: Node) -> void:
	if body.is_in_group("player"):
		_in_range = false
		if _label:
			_label.visible = false


func _input(event: InputEvent) -> void:
	if _opened or not _in_range or GlobalScript.modal_ui_open or get_tree().paused or SceneTransition.is_transitioning:
		return
	var p := get_tree().get_first_node_in_group("player")
	if p and "_is_dead" in p and p._is_dead:
		return
	if event.is_action_pressed("interact") and not event.is_echo():
		get_viewport().set_input_as_handled()
		if gold_cost > 0 and GlobalScript.minerals < gold_cost:
			AudioManager.play_sfx("ui_error", 0.02)
			Juice.damage_number(get_tree().current_scene, global_position + Vector2(0, -30), "NEED %dG" % gold_cost, {"color": Color(1.0, 0.4, 0.4)})
			Juice.pop(self, 1.15, 0.14)
			return
		_open_chest()


func _open_chest() -> void:
	_opened = true
	AudioManager.play_sfx("chest_open", 0.03)
	AudioManager.play_sfx("relic_claim", 0.02)
	AudioManager.duck_music(-4.0, 0.6)
	if _label:
		_label.visible = false
	if gold_cost > 0:
		GlobalScript.add_minerals(-gold_cost)

	if _sprite:
		_sprite.play("open")
		Juice.pop(_sprite, 1.18, 0.2)
	if _glow:
		_glow.modulate = Color(1.0, 0.9, 0.35, 0.55)

	GlobalScript.add_relic(relic_id)

	var is_jackpot := gold_cost > 0 and randf() < 0.18
	if is_jackpot:
		GlobalScript.add_minerals(10)
		var jworld := get_tree().current_scene
		if jworld:
			Juice.damage_number(jworld, global_position + Vector2(0, -28), "JACKPOT! +10G", {"color": Color(1.0, 0.92, 0.25), "scale": 1.35})
			Juice.ring(jworld, global_position + Vector2(0, -12), Color(1.0, 0.9, 0.25, 0.95), 36.0, 0.45, 2.2)

	var info: Dictionary = GlobalScript.RELIC_DEFS[relic_id]
	var col: Color = info["color"]
	var world := get_tree().current_scene
	if world:
		Juice.shake(0.12)
		Juice.ring(world, global_position + Vector2(0, -12), col, 26.0, 0.4, 1.8)
		Juice.energy_burst(world, global_position + Vector2(0, -12), col, Vector2.UP, 14)
		Juice.play_fx(world, "fire_sparks", global_position + Vector2(0, -12), {"scale": 0.38, "color": Color(1.0, 0.9, 0.45)})
		var player := get_tree().get_first_node_in_group("player") as Node2D
		if player:
			Juice.pop(player, 1.22, 0.18)

	if choice_group != "":
		for sib in get_tree().get_nodes_in_group(choice_group):
			if sib != self and is_instance_valid(sib) and sib.has_method("lock_unchosen"):
				sib.lock_unchosen()


func lock_unchosen() -> void:
	_opened = true
	_in_range = false
	if _label:
		_label.visible = false
	if _glow:
		_glow.visible = false
	var tw := create_tween()
	tw.tween_property(self, "modulate", Color(0.45, 0.48, 0.58, 0.42), 0.25)
