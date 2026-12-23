extends CharacterBody2D

@export var pathfinding_component: PathfindingComponent

@onready var player = get_tree().get_first_node_in_group("player")
@export var health_component : HealthComponent

const acceleration = 1000
const deceleration = 2000

var jumpForce: float = 300

var gravity = 980
@export var maxSpeed = 200

var tempMaxSpeed = maxSpeed
var dashSpeed: float = 290
var punchDistance: float = 20

var dashDuration: float = 1.3
var dashCooldown: float = 3.2

var isDashing = false
var canDash = true
var _stun_timer: float = 0.0

var dashTimer = Timer.new()
var dashCooldownTimer = Timer.new()

var state_machine

var runIntoDamage: float = 3

var isAttacking = false
var isCasting = false
var isDying = false
var isDead: bool = false
var _base_modulate: Color = Color.WHITE
var _atk_seq: int = 0
var _last_anim: String = ""
var _stuck_timer: float = 0.0

func make_timers():
	dashTimer.set_one_shot(true)
	dashCooldownTimer.set_one_shot(true)

	add_child(dashTimer)
	add_child(dashCooldownTimer)

	dashTimer.timeout.connect(_on_dashTimer_timeout)
	dashCooldownTimer.timeout.connect(_on_dashCooldownTimer_timeout)
	
	dashTimer.wait_time = dashDuration
	dashCooldownTimer.wait_time = dashCooldown

func _ready():
	var spd_mult := Randomizer.get_enemy_speed_mult()
	maxSpeed *= spd_mult
	tempMaxSpeed = maxSpeed
	dashSpeed *= spd_mult
	dashCooldown *= Randomizer.get_enemy_cooldown_mult()
	make_timers()
	if has_node("Sprite"):
		_base_modulate = $Sprite.modulate
	$AnimationTree.active = true
	state_machine = $AnimationTree.get("parameters/playback")
	if health_component:
		GlobalScript.set_boss_health(health_component.health, health_component.MAX_HEALTH, "VOID TITAN")
		health_component.takeDamage.connect(func():
			if is_instance_valid(health_component):
				GlobalScript.set_boss_health(health_component.health, health_component.MAX_HEALTH)
		)

# Timer Timeouts

func _on_dashTimer_timeout():
	tempMaxSpeed = maxSpeed
	isDashing = false
	
func _on_dashCooldownTimer_timeout():
	canDash = true

func dashAttack():
	if not pathfinding_component:
		return
	if pathfinding_component.isInVision() and canDash and not isDashing and not isAttacking and not isCasting and is_on_floor():
		tempMaxSpeed = dashSpeed
		isDashing = true
		# Apply Movement
		
		velocity.x += pathfinding_component.sendMovement(self) * dashSpeed
		
		dashTimer.wait_time = dashDuration
		dashTimer.start()
		
		canDash = false
		dashCooldownTimer.wait_time = dashCooldown
		dashCooldownTimer.start()

func _process(_delta):
	$bossWeapon.position = self.global_position - Vector2(0, -20)
	
func _physics_process(delta):
	if _stun_timer > 0.0:
		_stun_timer = maxf(0.0, _stun_timer - delta)
		velocity.x = move_toward(velocity.x, 0.0, 900.0 * delta)
		if not is_on_floor():
			velocity.y += gravity * delta
		move_and_slide()
		return

	var dir := float(pathfinding_component.sendMovement(self)) if pathfinding_component else 0.0
	if dir > 0:
		$Sprite.flip_h = false
	elif dir < 0:
		$Sprite.flip_h = true

	if isDying:
		velocity.x = 0.0
		if not is_on_floor():
			velocity.y += gravity * delta
		move_and_slide()
	elif isCasting or isAttacking:
		velocity.x = 0
		if not is_on_floor():
			velocity.y += gravity * delta
		move_and_slide()
	else:
		xaccelerate(dir, delta)
		if is_on_floor() and is_on_wall():
			velocity.y = -345.0
		if is_on_floor() and absf(dir) > 0.1 and absf(velocity.x) < 12.0:
			_stuck_timer += delta
			if _stuck_timer >= 0.32:
				_stuck_timer = 0.0
				velocity.y = -345.0
		else:
			_stuck_timer = 0.0
		player_movement(velocity, delta)
		dashAttack()

	var next_anim := "idle"
	if isDying:
		next_anim = "die"
	elif isDashing:
		next_anim = "dash"
	elif isCasting:
		next_anim = "cast"
	elif isAttacking:
		next_anim = "attack1"
	elif absf(velocity.x) > 8.0:
		next_anim = "walk"

	if state_machine and next_anim != _last_anim:
		_last_anim = next_anim
		state_machine.travel(next_anim)
	
func player_movement(_velocity, delta):
	if not is_on_floor():
		velocity.y += gravity * delta

	move_and_slide()
	
func apply_parry_stun(from_pos: Vector2, duration: float = 0.35) -> void:
	_stun_timer = maxf(_stun_timer, minf(duration, 0.35))
	_atk_seq += 1
	isDashing = false
	tempMaxSpeed = maxSpeed
	dashTimer.stop()
	isAttacking = false
	isCasting = false
	if has_node("bossWeapon") and $bossWeapon.has_method("cancel_attacks"):
		$bossWeapon.cancel_attacks()
	var away := signf(global_position.x - from_pos.x)
	if away == 0.0:
		away = 1.0
	velocity = Vector2(away * 140.0, -80.0)
	if has_node("Sprite"):
		Juice.flash($Sprite, Color(1.6, 1.45, 0.85, 1.0), 0.16, _base_modulate)


func xaccelerate(direction, delta):
	var xInput = direction * acceleration * delta
	velocity.x += xInput
	if abs(velocity.x) > tempMaxSpeed:
		velocity.x = signf(velocity.x) * tempMaxSpeed
	
	if direction == 0:
		var friction = min(deceleration * delta, abs(velocity.x))
		if velocity.x > 0:
			velocity.x = max(0, velocity.x - friction)
		elif velocity.x < 0:
			velocity.x = min(0, velocity.x + friction)
func _on_hitbox_component_area_entered(area):
	if isDying:
		return
	if area is HitboxComponent and area.name == "PlayerHitboxComponent":
		var hitbox : HitboxComponent = area

		var attack = Attack.new()
		attack.attack_damage = runIntoDamage
		attack.attack_position = global_position

		hitbox.damage(attack)

func _on_boss_weapon_burst():
	_atk_seq += 1
	var seq := _atk_seq
	isAttacking = true
	await(get_tree().create_timer(1.6).timeout)
	if not is_inside_tree() or seq != _atk_seq:
		return
	isAttacking = false

func _on_boss_weapon_wall():
	_atk_seq += 1
	var seq := _atk_seq
	isCasting = true
	await(get_tree().create_timer(1.6).timeout)
	if not is_inside_tree() or seq != _atk_seq:
		return
	isCasting = false


func _on_health_component_boss_die():
	isDying = true
	isDead = true
	remove_from_group("Enemies")
	collision_layer = 0
	if has_node("HitboxComponent"):
		$HitboxComponent.set_deferred("monitorable", false)
		$HitboxComponent.set_deferred("monitoring", false)
