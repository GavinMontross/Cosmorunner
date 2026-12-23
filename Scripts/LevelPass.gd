extends PointLight2D


func _ready() -> void:
	if texture == null:
		texture = Juice.get_glow_tex()
		texture_scale = maxf(texture_scale, 1.35)


func _on_enemy_checker_enemies_gone() -> void:
	enabled = true
