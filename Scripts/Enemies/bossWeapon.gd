extends Sprite2D

@onready var bullet := preload("res://Scenes/Enemies/enemyBullet.tscn")
@export var vision_component: VisionComponent
@export var pathfinding_component: PathfindingComponent

var attackRotation: float = 0.0
var burstTimer := Timer.new()
var burstInterval: float = 3.6
var wallBurstTimer := Timer.new()
var wallBurstInterval: float = 5.2
var _is_firing_volley: bool = false
var _volley_seq: int = 0

signal wall
signal burst


func _ready() -> void:
	var cd_mult := Randomizer.get_enemy_cooldown_mult()
	burstInterval *= cd_mult
	wallBurstInterval *= cd_mult
	burstTimer.one_shot = true
	wallBurstTimer.one_shot = true
	add_child(burstTimer)
	add_child(wallBurstTimer)
	burstTimer.timeout.connect(burstShoot)
	wallBurstTimer.timeout.connect(bulletWallShoot)
	burstTimer.start(burstInterval)
	wallBurstTimer.start(wallBurstInterval)
	set_as_top_level(true)


func cancel_attacks() -> void:
	_volley_seq += 1
	_is_firing_volley = false
	burstTimer.start(burstInterval)
	wallBurstTimer.start(wallBurstInterval)


func _is_owner_incapacitated(owner_enemy: Node) -> bool:
	if not is_instance_valid(owner_enemy) or not owner_enemy.visible:
		return true
	if ("isDead" in owner_enemy and owner_enemy.isDead) or ("isDying" in owner_enemy and owner_enemy.isDying):
		return true
	if "_stun_timer" in owner_enemy and float(owner_enemy._stun_timer) > 0.0:
		return true
	return false


func _can_fire_attack(owner_enemy: Node) -> bool:
	if _is_owner_incapacitated(owner_enemy):
		return false
	if owner_enemy.has_meta("spawning_in"):
		return false
	if vision_component != null and not vision_component.isPlayerDetected():
		return false
	if _is_firing_volley or bool(owner_enemy.get("isDashing")) or bool(owner_enemy.get("isAttacking")) or bool(owner_enemy.get("isCasting")):
		return false
	return true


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
	if not _can_fire_attack(owner_enemy):
		burstTimer.start(0.75)
		return
	emit_signal("burst")
	burstTimer.start(burstInterval)
	var world := get_tree().current_scene
	var target_parent: Node = world if world else get_parent()
	Juice.play_fx(world, "warped_spark", $muzzle.global_position, {"scale": 0.5, "color": Color(1.0, 0.3, 0.45)})
	var count := 8 + mini(2, Randomizer.get_loop()) * 2
	var proj_spd := 125.0 * Randomizer.get_enemy_projectile_speed_mult()
	for i in range(count):
		var bullet_instance = bullet.instantiate()
		bullet_instance.speed = proj_spd
		bullet_instance.rotation = i * (TAU / float(count))
		bullet_instance.global_position = $muzzle.global_position
		target_parent.add_child(bullet_instance)


func bulletWallShoot() -> void:
	var owner_enemy := get_parent()
	if not _can_fire_attack(owner_enemy):
		wallBurstTimer.start(0.75)
		return
	_is_firing_volley = true
	_volley_seq += 1
	var seq := _volley_seq
	emit_signal("wall")
	wallBurstTimer.start(wallBurstInterval)
	var world := get_tree().current_scene
	var target_parent: Node = world if world else get_parent()
	Juice.play_fx(world, "warped_spark", $muzzle.global_position, {"scale": 0.5, "color": Color(1.0, 0.25, 0.65)})
	var waves := 2 + (1 if Randomizer.get_loop() >= 1 else 0)
	var proj_spd := 125.0 * Randomizer.get_enemy_projectile_speed_mult()
	for wave in range(waves):
		if not is_inside_tree() or seq != _volley_seq or _is_owner_incapacitated(owner_enemy):
			if seq == _volley_seq:
				_is_firing_volley = false
			return
		if not is_instance_valid(target_parent):
			if seq == _volley_seq:
				_is_firing_volley = false
			return
		for i in range(6):
			var bullet_instance = bullet.instantiate()
			bullet_instance.speed = proj_spd
			bullet_instance.rotation = ((i - 2) * PI / 24.0) + attackRotation
			bullet_instance.global_position = $muzzle.global_position
			target_parent.add_child(bullet_instance)
		await get_tree().create_timer(0.8).timeout
	if seq == _volley_seq:
		_is_firing_volley = false
