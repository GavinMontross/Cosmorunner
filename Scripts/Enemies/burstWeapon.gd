extends Sprite2D

@onready var bullet := preload("res://Scenes/Enemies/enemyBullet.tscn")
@export var vision_component: VisionComponent

var shootingInterval: float = 2.35
var shootTimer := Timer.new()

signal weaponShot


func _ready() -> void:
	shootingInterval *= Randomizer.get_enemy_cooldown_mult()
	shootTimer.one_shot = true
	add_child(shootTimer)
	shootTimer.timeout.connect(_on_shootTimer_timeout)
	shootTimer.start(shootingInterval)
	set_as_top_level(true)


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


func shoot() -> void:
	var owner_enemy := get_parent() as Node2D
	if _is_owner_incapacitated(owner_enemy):
		return
	emit_signal("weaponShot")
	var world := get_tree().current_scene
	var target_parent: Node = world if world else get_parent()
	var count := 4 + mini(2, Randomizer.get_loop()) * 2
	var proj_spd := 80.0 * Randomizer.get_enemy_projectile_speed_mult()
	for i in range(count):
		var bullet_instance = bullet.instantiate()
		bullet_instance.speed = proj_spd
		bullet_instance.rotation = i * (TAU / float(count))
		bullet_instance.global_position = $muzzle.global_position
		target_parent.add_child(bullet_instance)
	shootTimer.start(shootingInterval)


func _on_shootTimer_timeout() -> void:
	shootTimer.start(shootingInterval)
	var owner_enemy := get_parent() as Node2D
	if _is_owner_incapacitated(owner_enemy):
		return
	if vision_component and vision_component.isPlayerDetected():
		shoot()
