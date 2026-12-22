extends Node
## Dynamically constructs a sealed, expandable sci-fi spaceship (MK-I / MK-II / MK-III)
## with opaque metallic bulkheads, framed space viewport windows, animated thruster plumes,
## a flush Armory Terminal, and a dedicated Warp Control Computer separate from the Warp Pad.

const FLOOR_Y: float = 168.0
const COLLIDER_THICK: float = 40.0
const SCR_NAV_CONSOLE := preload("res://Scripts/HubNavConsole.gd")

var _ship_root: Node2D
var _nav_console: Area2D


func _ready() -> void:
	_hide_legacy_hub_geometry()
	_ensure_player_setup()
	call_deferred("_rebuild_ship")
	if not GlobalScript.ship_upgraded.is_connected(_on_ship_or_planet_changed):
		GlobalScript.ship_upgraded.connect(_on_ship_or_planet_changed)
	if not GlobalScript.planet_changed.is_connected(_on_planet_changed):
		GlobalScript.planet_changed.connect(_on_planet_changed)


func _exit_tree() -> void:
	if GlobalScript.ship_upgraded.is_connected(_on_ship_or_planet_changed):
		GlobalScript.ship_upgraded.disconnect(_on_ship_or_planet_changed)
	if GlobalScript.planet_changed.is_connected(_on_planet_changed):
		GlobalScript.planet_changed.disconnect(_on_planet_changed)


func _on_ship_or_planet_changed(_tier: int) -> void:
	_rebuild_ship()


func _on_planet_changed(_planet_id: String) -> void:
	_rebuild_ship()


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
		plr.position = Vector2(0, FLOOR_Y - 16.0)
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

	_ship_root = Node2D.new()
	_ship_root.name = "DynamicShip"
	_ship_root.z_index = -2
	hub.add_child(_ship_root)

	var tier: int = GlobalScript.ship_tier
	var half_w: float = 180.0 if tier == 1 else (260.0 if tier == 2 else 340.0)
	var top_y: float = 28.0 if tier == 1 else (0.0 if tier == 2 else -28.0)
	var nose_tip_x: float = half_w + (68.0 if tier == 1 else (86.0 if tier == 2 else 108.0))
	var stern_x: float = -half_w - 22.0

	var accent := Color(1.0, 0.56, 0.24) if tier == 1 else (Color(0.28, 0.92, 1.0) if tier == 2 else Color(1.0, 0.85, 0.34))
	var wall_base := Color(0.09, 0.12, 0.18, 1.0)
	var wall_seam := Color(0.06, 0.08, 0.13, 1.0)
	var armor_dark := Color(0.11, 0.14, 0.21, 1.0)
	var armor_mid := Color(0.18, 0.22, 0.31, 1.0)

	# 1. Outer Wing Fins / Nacelles
	_add_poly(_ship_root, PackedVector2Array([
		Vector2(-half_w + 35.0, top_y + 18.0),
		Vector2(-half_w - 42.0, top_y - 26.0),
		Vector2(-half_w - 64.0, top_y - 26.0),
		Vector2(-half_w - 18.0, top_y + 38.0),
	]), armor_dark, -6)
	_add_poly(_ship_root, PackedVector2Array([
		Vector2(-half_w + 45.0, FLOOR_Y - 4.0),
		Vector2(-half_w - 36.0, FLOOR_Y + 34.0),
		Vector2(-half_w - 58.0, FLOOR_Y + 34.0),
		Vector2(-half_w - 12.0, FLOOR_Y + 8.0),
	]), armor_dark, -6)

	# 2. 100% Opaque Layered Metallic Bulkhead Interior + Framed Space Viewport Windows
	var win_top: float = top_y + 20.0
	var win_bot: float = win_top + 36.0
	var left_in: float = -half_w + 34.0
	var right_in: float = half_w - 38.0

	# Left stern angled bulkhead fill (matches dorsal slope cleanly with zero overhang)
	_add_poly(_ship_root, PackedVector2Array([
		Vector2(stern_x + 12.0, top_y + 24.0),
		Vector2(left_in, top_y),
		Vector2(left_in, FLOOR_Y),
		Vector2(stern_x + 12.0, FLOOR_Y),
	]), wall_base, -5)
	# Top ceiling header strip (opaque)
	_add_rect(_ship_root, Rect2(left_in, top_y, right_in - left_in, win_top - top_y), wall_base, -5)
	# Lower cabin bulkhead wall below windows (100% opaque)
	_add_rect(_ship_root, Rect2(left_in, win_bot, right_in - left_in, FLOOR_Y - win_bot), wall_base, -5)
	# Dark baseboard plating along floor & ceiling girder
	_add_rect(_ship_root, Rect2(stern_x + 12.0, FLOOR_Y - 10.0, right_in - (stern_x + 12.0), 10.0), wall_seam, -4)
	_add_rect(_ship_root, Rect2(left_in, top_y, right_in - left_in, 8.0), wall_seam, -4)

	# Carve framed viewport windows along the upper cabin band (openings show space parallax!)
	var win_count: int = 2 if tier == 1 else (3 if tier == 2 else 4)
	var span_w: float = right_in - left_in
	var win_w: float = 48.0 if tier == 1 else 54.0
	var slot_w: float = span_w / float(win_count)
	var cur_x: float = left_in
	for i in range(win_count):
		var wx0: float = left_in + float(i) * slot_w + (slot_w - win_w) * 0.5
		var wx1: float = wx0 + win_w
		# Solid opaque pillar to the left of this window
		if wx0 > cur_x:
			_add_rect(_ship_root, Rect2(cur_x, win_top, wx0 - cur_x, win_bot - win_top), wall_base, -5)
		# Window opening: subtle tinted glass + metallic frame + diagonal glare
		_add_rect(_ship_root, Rect2(wx0, win_top, win_w, win_bot - win_top), Color(0.03, 0.08, 0.16, 0.24), -4)
		_add_window_frame(Rect2(wx0, win_top, win_w, win_bot - win_top), armor_mid, armor_dark)
		cur_x = wx1
	if cur_x < right_in:
		_add_rect(_ship_root, Rect2(cur_x, win_top, right_in - cur_x, win_bot - win_top), wall_base, -5)

	# Vertical panel seams & subtle interior glow strips on lower opaque wall
	var seam_x := left_in + 48.0
	while seam_x < right_in - 20.0:
		_add_rect(_ship_root, Rect2(seam_x, win_bot, 2.0, FLOOR_Y - win_bot), wall_seam, -4)
		_add_rect(_ship_root, Rect2(seam_x - 8.0, top_y + 10.0, 18.0, 2.0), Color(accent.r, accent.g, accent.b, 0.45), -3)
		seam_x += 72.0

	# Sloped Cockpit Nose Windshield (matches dorsal & floor hull edges with zero gaps)
	var cockpit_poly := PackedVector2Array([
		Vector2(right_in, top_y),
		Vector2(nose_tip_x - 14.0, FLOOR_Y - 18.0),
		Vector2(nose_tip_x - 16.0, FLOOR_Y),
		Vector2(right_in, FLOOR_Y),
	])
	_add_poly(_ship_root, cockpit_poly, Color(0.03, 0.08, 0.16, 0.26), -4)

	# 3. Sleek Outer Armor Hull Shell
	_add_poly(_ship_root, PackedVector2Array([
		Vector2(stern_x, FLOOR_Y),
		Vector2(nose_tip_x - 16.0, FLOOR_Y),
		Vector2(nose_tip_x, FLOOR_Y - 12.0),
		Vector2(nose_tip_x - 36.0, FLOOR_Y + 18.0),
		Vector2(-half_w + 20.0, FLOOR_Y + 20.0),
		Vector2(stern_x - 8.0, FLOOR_Y + 10.0),
	]), armor_mid, -1)

	# Floor deck strip + panel ticks
	_add_rect(_ship_root, Rect2(stern_x + 6.0, FLOOR_Y, (nose_tip_x - 20.0) - (stern_x + 6.0), 2.5), accent, 0)

	# Dorsal Spine / Roof Armor + Windshield Frame
	_add_poly(_ship_root, PackedVector2Array([
		Vector2(stern_x, top_y + 24.0),
		Vector2(-half_w + 34.0, top_y - 12.0),
		Vector2(half_w - 30.0, top_y - 12.0),
		Vector2(nose_tip_x, FLOOR_Y - 12.0),
		Vector2(nose_tip_x - 14.0, FLOOR_Y - 18.0),
		Vector2(half_w - 38.0, top_y),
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
		_add_catwalk(-65.0, 65.0, 114.0, accent)
	elif tier == 2:
		_add_catwalk(-240.0, -110.0, 114.0, accent)
		_add_catwalk(110.0, 240.0, 114.0, accent)
		_add_catwalk(-80.0, 80.0, 74.0, accent)
	else:
		_add_catwalk(-315.0, -155.0, 116.0, accent)
		_add_catwalk(155.0, 315.0, 116.0, accent)
		_add_catwalk(-125.0, 125.0, 74.0, accent)
		_add_catwalk(-65.0, 65.0, 32.0, accent)

	# 6. Animated CPUParticles2D Stern Thruster Plumes
	var thrusters := 1 if tier == 1 else (2 if tier == 2 else 3)
	for t in range(thrusters):
		var ty := lerpf(top_y + 42.0, FLOOR_Y - 22.0, float(t + 1) / float(thrusters + 1))
		_add_rect(_ship_root, Rect2(stern_x - 24.0, ty - 7.0, 12.0, 14.0), Color(0.24, 0.28, 0.36), 0)

		var plume := CPUParticles2D.new()
		plume.texture = Juice.get_orb_tex()
		plume.material = Juice.get_add_mat()
		plume.position = Vector2(stern_x - 25.0, ty)
		plume.amount = 18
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

	# 7. Flush Armory Terminal, Astrogation Holotable, Dedicated Warp Computer & Warp Pad
	var term := hub.get_node_or_null("ShipTerminal") as Node2D
	if term:
		term.position = Vector2(-115.0 if tier == 1 else (-165.0 if tier == 2 else -215.0), FLOOR_Y)

	if not is_instance_valid(_nav_console):
		_nav_console = Area2D.new()
		_nav_console.name = "AstrogationHolotable"
		_nav_console.set_script(SCR_NAV_CONSOLE)
		hub.add_child(_nav_console)
	_nav_console.position = Vector2(-24.0 if tier == 1 else (-36.0 if tier == 2 else -48.0), FLOOR_Y)

	var warp_x: float = 125.0 if tier == 1 else (185.0 if tier == 2 else 255.0)
	var console_x: float = warp_x - 68.0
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
		plr.position.x = clampf(plr.position.x, -half_w + 24.0, half_w - 24.0)
		plr.position.y = clampf(minf(plr.position.y, FLOOR_Y - 14.0), top_y + 20.0, FLOOR_Y - 14.0)
		var cam := plr.get_node_or_null("Camera2D") as Camera2D
		if cam:
			cam.limit_left = int(stern_x - 90.0)
			cam.limit_right = int(nose_tip_x + 70.0)
			cam.limit_top = int(top_y - 68.0)
			cam.limit_bottom = int(FLOOR_Y + 68.0)
			cam.reset_smoothing()

	for lname in ["PointLight2D", "PointLight2D2", "PointLight2D3"]:
		var pl := hub.get_node_or_null(lname) as PointLight2D
		if pl:
			pl.color = accent
			pl.energy = 0.55 if tier == 1 else (0.85 if tier == 2 else 1.0)


func _build_warp_station(console_x: float, warp_x: float, accent: Color) -> void:
	# Power conduit cable along the floor from console_x to warp_x
	_add_rect(_ship_root, Rect2(console_x, FLOOR_Y - 2.0, warp_x - console_x, 2.0), Color(0.18, 0.25, 0.34), -1)
	_add_rect(_ship_root, Rect2(console_x, FLOOR_Y - 1.5, warp_x - console_x, 1.0), Color(0.28, 0.90, 1.0, 0.65), 0)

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

	# Subtle diagonal glass-glare lines
	var glare := Line2D.new()
	glare.width = 1.0
	glare.default_color = Color(0.75, 0.92, 1.0, 0.22)
	glare.points = PackedVector2Array([
		r.position + Vector2(6, r.size.y - 5),
		r.position + Vector2(18, 5),
	])
	glare.z_index = -3
	_ship_root.add_child(glare)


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

	# Support struts under catwalk ends
	for sx in [x0 + 6.0, x1 - 6.0]:
		var strut := Line2D.new()
		strut.width = 1.5
		strut.default_color = Color(0.14, 0.18, 0.26, 0.85)
		strut.points = PackedVector2Array([Vector2(sx, y + 5.0), Vector2(sx, FLOOR_Y)])
		strut.z_index = -3
		_ship_root.add_child(strut)
