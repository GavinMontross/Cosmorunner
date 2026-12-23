extends Area2D

@export_enum("extract", "continue") var portal_mode: String = "extract"

var _in_range: bool = false
var _used: bool = false
var _beacon_t: float = 0.0

@onready var _label: Label = $Label
@onready var _glow: Sprite2D = $Glow


func _ready() -> void:
	add_to_group("ExtractionPortals")
	if _glow:
		_glow.texture = Juice.get_glow_tex()
		_glow.material = Juice.get_add_mat()
		_glow.modulate = Color(1.0, 0.85, 0.25, 0.38) if portal_mode == "extract" else Color(0.75, 0.35, 1.0, 0.38)
	if _label:
		_label.visible = false
		_refresh_label()
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	call_deferred("_deferred_snap")


func _deferred_snap() -> void:
	for _i in range(2):
		if not is_inside_tree():
			return
		await get_tree().physics_frame
	if not is_inside_tree():
		return
	var space := get_world_2d().direct_space_state
	if not space:
		return
	var q := PhysicsRayQueryParameters2D.create(global_position + Vector2(0, -40), global_position + Vector2(0, 180), 12)
	q.collide_with_areas = false
	q.collide_with_bodies = true
	var hit := space.intersect_ray(q)
	if not hit.is_empty():
		global_position.y = (hit["position"] as Vector2).y


func _refresh_label() -> void:
	if not _label:
		return
	if portal_mode == "extract":
		_label.text = "[E] EXTRACT TO SHIP\nBank %d GOLD safely" % GlobalScript.minerals
		_label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.32))
	else:
		var next_loop := Randomizer.get_loop() + 1
		var next_mult := 1.0 + 0.50 * float(next_loop)
		var next_r := float(Randomizer.rooms_cleared + 1)
		var next_hp_pct := int(round((1.0 + 0.13 * next_r + 0.008 * next_r * next_r) * pow(1.48, float(next_loop)) * 100.0))
		var next_dmg := int(minf(3.0, float(next_loop)))
		_label.text = "[E] CONTINUE DEEPER\nLoop %d (x%.1f GOLD · %d%% HP · +%d DMG)" % [next_loop + 1, next_mult, next_hp_pct, next_dmg]
		_label.add_theme_color_override("font_color", Color(0.82, 0.45, 1.0))


func _process(delta: float) -> void:
	if _used:
		return
	_beacon_t += delta
	if _glow:
		var pulse := 0.34 + sin(_beacon_t * 2.2) * 0.08
		_glow.modulate.a = pulse
	if _in_range:
		_refresh_label()


func _on_body_entered(body: Node) -> void:
	if _used:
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
	if _used or not _in_range or GlobalScript.modal_ui_open or get_tree().paused or SceneTransition.is_transitioning:
		return
	var p := get_tree().get_first_node_in_group("player")
	if p and "_is_dead" in p and p._is_dead:
		return
	if event.is_action_pressed("interact") and not event.is_echo():
		get_viewport().set_input_as_handled()
		_activate()


func _activate() -> void:
	for portal in get_tree().get_nodes_in_group("ExtractionPortals"):
		if is_instance_valid(portal) and "_used" in portal:
			portal._used = true
	_used = true
	if _label:
		_label.visible = false
	SceneTransition.switch()
	await get_tree().create_timer(0.55).timeout
	if not is_inside_tree():
		return
	if portal_mode == "extract":
		Randomizer.extract_to_hub()
	else:
		Randomizer.generate()
	SceneTransition.end()
