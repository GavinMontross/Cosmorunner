extends Area2D
## Sci-Fi Lab Hazard (Saw / Laser Spikes) dealing 2 damage on player contact.

@export_enum("spikes", "saw") var hazard_type: String = "spikes"

var _anim_t: float = 0.0
var _cd: float = 0.0
var _patrol_origin_x: float = 0.0
var _spr: Sprite2D


func _ready() -> void:
	collision_layer = 0
	collision_mask = 1
	monitoring = true
	_patrol_origin_x = position.x

	var col := CollisionShape2D.new()
	var shp := RectangleShape2D.new()
	shp.size = Vector2(20, 10) if hazard_type == "spikes" else Vector2(18, 18)
	col.shape = shp
	col.position = Vector2(0, -5) if hazard_type == "spikes" else Vector2(0, -9)
	add_child(col)

	_spr = Sprite2D.new()
	if hazard_type == "spikes":
		_spr.texture = load("res://Assets/SciFiLab/Foozle_2DT0001_Science_Fiction_Labs_Tileset/Traps/laser_spikes_idle.png")
		_spr.hframes = 10
		_spr.position = Vector2(0, -16)
	else:
		_spr.texture = load("res://Assets/SciFiLab/Foozle_2DT0001_Science_Fiction_Labs_Tileset/Traps/saw_idle.png")
		_spr.hframes = 6
		_spr.position = Vector2(0, -8)
	add_child(_spr)

	area_entered.connect(_on_area_entered)


func _process(delta: float) -> void:
	_anim_t += delta
	_cd = maxf(0.0, _cd - delta)
	if _spr and _spr.texture:
		_spr.frame = int(_anim_t * 12.0) % maxi(1, _spr.hframes)
	if hazard_type == "saw":
		position.x = _patrol_origin_x + sin(_anim_t * 2.2) * 24.0
	if _cd <= 0.0:
		for area in get_overlapping_areas():
			if area is HitboxComponent and area.name == "PlayerHitboxComponent":
				_on_area_entered(area)
				break


func _on_area_entered(area: Area2D) -> void:
	if _cd > 0.0:
		return
	if area is HitboxComponent and area.name == "PlayerHitboxComponent":
		_cd = 0.75
		var atk := Attack.new()
		atk.attack_damage = 2.0
		(area as HitboxComponent).damage(atk)
