extends Node2D
## Animated holographic vault sign & golden choice tether linking mutually exclusive free-pick chests.

var _title: Label
var _sub: Label
var _tether: Line2D
var _t: float = 0.0
var _claimed: bool = false


func setup(c1_pos: Vector2, c2_pos: Vector2) -> void:
	name = "VaultHeader"
	z_index = 5
	var mid_x := (c1_pos.x + c2_pos.x) * 0.5
	var top_y := minf(c1_pos.y, c2_pos.y) - 54.0

	_tether = Line2D.new()
	_tether.width = 1.6
	_tether.antialiased = true
	_tether.default_color = Color(1.0, 0.85, 0.28, 0.58)
	_tether.material = Juice.get_add_mat()
	var arc_y := top_y + 18.0
	_tether.points = PackedVector2Array([
		c1_pos + Vector2(0.0, -24.0),
		Vector2(c1_pos.x, arc_y),
		Vector2(mid_x, arc_y - 4.0),
		Vector2(c2_pos.x, arc_y),
		c2_pos + Vector2(0.0, -24.0),
	])
	add_child(_tether)

	_title = Label.new()
	_title.text = "SELECT ONE RELIC"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.position = Vector2(mid_x - 86.0, top_y - 12.0)
	_title.size = Vector2(172.0, 16.0)
	_title.add_theme_font_size_override("font_size", 8)
	_title.add_theme_color_override("font_color", Color(1.0, 0.90, 0.34))
	_title.add_theme_color_override("font_outline_color", Color(0.03, 0.04, 0.08, 0.96))
	_title.add_theme_constant_override("outline_size", 3)
	add_child(_title)

	_sub = Label.new()
	_sub.text = "1 FREE CHOICE  —  OTHER CHEST LOCKS"
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub.position = Vector2(mid_x - 104.0, top_y - 1.0)
	_sub.size = Vector2(208.0, 14.0)
	_sub.add_theme_font_size_override("font_size", 6)
	_sub.add_theme_color_override("font_color", Color(0.95, 0.72, 0.36))
	_sub.add_theme_color_override("font_outline_color", Color(0.03, 0.04, 0.08, 0.95))
	_sub.add_theme_constant_override("outline_size", 2)
	add_child(_sub)


func _process(delta: float) -> void:
	if _claimed:
		return
	_t += delta
	if is_instance_valid(_tether):
		_tether.default_color.a = 0.42 + 0.24 * sin(_t * 4.2)


func mark_claimed() -> void:
	_claimed = true
	if is_instance_valid(_title):
		_title.text = "RELIC CLAIMED"
		_title.add_theme_color_override("font_color", Color(0.35, 1.0, 0.68))
	if is_instance_valid(_sub):
		_sub.text = "VAULT CHOICE SEALED"
		_sub.add_theme_color_override("font_color", Color(0.75, 0.80, 0.88))
	if is_instance_valid(_tether):
		var tw := _tether.create_tween()
		tw.tween_property(_tether, "modulate:a", 0.0, 0.28)
