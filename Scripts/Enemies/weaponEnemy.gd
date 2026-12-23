extends Sprite2D
## Aimed enemy blaster: safely tracks player.global_position and won't shoot when dormant or dead.

@onready var bullet := preload("res://Scenes/Enemies/enemyBullet.tscn")
@export var vision_component: VisionComponent

var shootingInterval: float = 1.45
var shootTimer := Timer.new()

signal weaponShot
signal line_of_sight_blocked


func _ready() -> void:
	shootingInterval *= Randomizer.get_enemy_cooldown_mult()
	shootTimer.one_shot = true
	add_child(shootTimer)
	shootTimer.timeout.connect(_on_shootTimer_timeout)
	shootTimer.start(shootingInterval)
	set_as_top_level(true)
	# Hide the blaster texture so skulls cast green flames directly without holding a gun
	texture = null


func _is_owner_incapacitated(owner_enemy: Node) -> bool:
	if not owner_enemy or not owner_enemy.visible:
		return true
	if owner_enemy.has_meta("spawning_in") or not owner_enemy.is_physics_processing():
		return true
	if ("isDead" in owner_enemy and owner_enemy.isDead) or ("isDying" in owner_enemy and owner_enemy.isDying):
		return true
	if "_stun_timer" in owner_enemy and float(owner_enemy._stun_timer) > 0.0:
		return true
	return false


func _process(_delta: float) -> void:
	var owner_enemy := get_parent() as Node2D
	if _is_owner_incapacitated(owner_enemy):
		visible = false
		return
	visible = true
	global_position = owner_enemy.global_position
	var p := get_tree().get_first_node_in_group("player") as Node2D
	if p and is_instance_valid(p) and vision_component and vision_component.isPlayerDetected():
		look_at(p.global_position)


func shoot() -> void:
	var owner_enemy := get_parent() as Node2D
	if _is_owner_incapacitated(owner_enemy):
		return
	emit_signal("weaponShot")
	var loop_idx := Randomizer.get_loop()
	var offsets: Array[float] = [0.0]
	if loop_idx == 1:
		offsets = [-0.12, 0.12]
	elif loop_idx >= 2:
		offsets = [-0.18, 0.0, 0.18]
	var proj_spd := 135.0 * Randomizer.get_enemy_projectile_speed_mult()
	var world := get_tree().current_scene
	var target_parent: Node = world if world else get_parent()
	for off in offsets:
		var bullet_instance = bullet.instantiate()
		bullet_instance.speed = proj_spd
		bullet_instance.rotation = rotation + off
		bullet_instance.global_position = owner_enemy.global_position
		bullet_instance.set("shot_style", "purple_flame")
		target_parent.add_child(bullet_instance)
	shootTimer.start(shootingInterval)


func _on_shootTimer_timeout() -> void:
	shootTimer.start(shootingInterval)
	var owner_enemy := get_parent() as Node2D
	if _is_owner_incapacitated(owner_enemy):
		return
	if vision_component and vision_component.isPlayerDetected():
		var p := get_tree().get_first_node_in_group("player") as Node2D
		if p and is_instance_valid(p):
			var space := get_world_2d().direct_space_state
			if space:
				var q := PhysicsRayQueryParameters2D.create(owner_enemy.global_position, p.global_position, 4)
				q.collide_with_areas = false
				if not space.intersect_ray(q).is_empty():
					emit_signal("line_of_sight_blocked")
					return
		shoot()
