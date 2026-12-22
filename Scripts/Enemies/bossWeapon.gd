extends Sprite2D

@onready var bullet := preload("res://Scenes/Enemies/enemyBullet.tscn")
@export var vision_component: VisionComponent
@export var pathfinding_component: PathfindingComponent

var attackRotation: float = 0.0
var burstTimer := Timer.new()
var burstInterval: float = 3.6
var wallBurstTimer := Timer.new()
var wallBurstInterval: float = 5.2

signal wall
signal burst


func _ready() -> void:
	burstTimer.one_shot = true
	wallBurstTimer.one_shot = true
	add_child(burstTimer)
	add_child(wallBurstTimer)
	burstTimer.timeout.connect(burstShoot)
	wallBurstTimer.timeout.connect(bulletWallShoot)
	burstTimer.start(burstInterval)
	wallBurstTimer.start(wallBurstInterval)
	set_as_top_level(true)


func _is_owner_incapacitated(owner_enemy: Node) -> bool:
	if not owner_enemy or not owner_enemy.visible:
		return true
	if ("isDead" in owner_enemy and owner_enemy.isDead) or ("isDying" in owner_enemy and owner_enemy.isDying):
		return true
	if "_stun_timer" in owner_enemy and float(owner_enemy._stun_timer) > 0.0:
		return true
	return false


func _process(_delta: float) -> void:
	var owner_enemy := get_parent()
	if owner_enemy and (("isDying" in owner_enemy and owner_enemy.isDying) or ("isDead" in owner_enemy and owner_enemy.isDead)):
		if not burstTimer.is_stopped():
			burstTimer.stop()
		if not wallBurstTimer.is_stopped():
			wallBurstTimer.stop()
		return
	if pathfinding_component:
		var dir := pathfinding_component.sendMovement(self)
		if dir > 0:
			attackRotation = 0.0
		elif dir < 0:
			attackRotation = PI


func burstShoot() -> void:
	var owner_enemy := get_parent()
	if _is_owner_incapacitated(owner_enemy):
		burstTimer.start(burstInterval)
		return
	emit_signal("burst")
	burstTimer.start(burstInterval)
	var world := get_tree().current_scene
	var target_parent: Node = world if world else get_parent()
	Juice.play_fx(world, "warped_spark", $muzzle.global_position, {"scale": 0.5, "color": Color(1.0, 0.3, 0.45)})
	for i in range(8):
		var bullet_instance = bullet.instantiate()
		bullet_instance.speed = 125
		bullet_instance.rotation = i * PI / 4.0
		bullet_instance.global_position = $muzzle.global_position
		target_parent.add_child(bullet_instance)


func bulletWallShoot() -> void:
	var owner_enemy := get_parent()
	if _is_owner_incapacitated(owner_enemy):
		wallBurstTimer.start(wallBurstInterval)
		return
	emit_signal("wall")
	wallBurstTimer.start(wallBurstInterval)
	var world := get_tree().current_scene
	var target_parent: Node = world if world else get_parent()
	Juice.play_fx(world, "warped_spark", $muzzle.global_position, {"scale": 0.5, "color": Color(1.0, 0.25, 0.65)})
	for wave in range(2):
		if not is_inside_tree() or _is_owner_incapacitated(owner_enemy):
			return
		for i in range(6):
			var bullet_instance = bullet.instantiate()
			bullet_instance.speed = 125
			bullet_instance.rotation = ((i - 2) * PI / 24.0) + attackRotation
			bullet_instance.global_position = $muzzle.global_position
			target_parent.add_child(bullet_instance)
		await get_tree().create_timer(0.8).timeout
