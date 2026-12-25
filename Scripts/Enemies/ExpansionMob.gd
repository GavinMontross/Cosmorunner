extends CharacterBody2D
## Reusable animated enemy controller for all 8 expansion enemy types:
## crab, rat, pebble, spiked_slime, dusk_bat, bone_skull, demon_imp, blood_fiend

const GRAVITY: float = 920.0
const SCN_BULLET := preload("res://Scenes/Enemies/enemyBullet.tscn")

@export_enum("crab", "rat", "pebble", "spiked_slime", "dusk_bat", "bone_skull", "demon_imp", "blood_fiend") var mob_type: String = "crab"
@export var tint_color: Color = Color.WHITE
@export var pathfinding_component: PathfindingComponent

const MOB_CFG := {
	"crab": {
		"flying": false, "hp": 24.0, "speed": 85.0, "dmg": 2.0,
		"scale": 1.15, "spr_y": -8.4, "radius": 10.0, "face_right": true,
		"idle": ["res://Assets/Expansion/Enemies/Crab/Crab_Idle.png", 4, 1, 4, 6.0],
		"run": ["res://Assets/Expansion/Enemies/Crab/Crab_Run.png", 4, 2, 6, 9.0],
		"atk": ["res://Assets/Expansion/Enemies/Crab/Crab_AttackA.png", 4, 3, 10, 14.0],
		"atk_fx": ["res://Assets/Expansion/Enemies/Crab/Crab_AttackA_FX.png", 3, 1, 3, 10.0],
		"ability": ["res://Assets/Expansion/Enemies/Crab/Crab_Ability.png", 4, 3, 10, 10.0],
		"death": ["res://Assets/Expansion/Enemies/Crab/Crab_Death.png", 4, 2, 5, 9.0],
	},
	"rat": {
		"flying": false, "hp": 14.0, "speed": 145.0, "dmg": 2.0,
		"scale": 1.10, "spr_y": -9.6, "radius": 8.0, "face_right": true,
		"idle": ["res://Assets/Expansion/Enemies/Rat/Rat_Idle.png", 4, 1, 4, 7.0],
		"run": ["res://Assets/Expansion/Enemies/Rat/Rat_Run.png", 4, 2, 6, 12.0],
		"atk": ["res://Assets/Expansion/Enemies/Rat/Rat_Attack.png", 4, 2, 8, 14.0],
		"atk_fx": ["res://Assets/Expansion/Enemies/Rat/Rat_Attack_FX.png", 4, 2, 5, 12.0],
		"death": ["res://Assets/Expansion/Enemies/Rat/Rat_Death.png", 4, 2, 5, 9.0],
	},
	"pebble": {
		"flying": false, "hp": 20.0, "speed": 110.0, "dmg": 2.0,
		"scale": 1.25, "spr_y": 2.0, "radius": 7.0, "face_right": true,
		"idle": ["res://Assets/Expansion/Enemies/Pebble/Pebble_Idle.png", 4, 1, 4, 6.0],
		"run": ["res://Assets/Expansion/Enemies/Pebble/Pebble_Run.png", 4, 2, 5, 12.0],
		"death": ["res://Assets/Expansion/Enemies/Pebble/Pebble_Death.png", 4, 2, 7, 10.0],
	},
	"spiked_slime": {
		"flying": false, "hp": 22.0, "speed": 95.0, "dmg": 2.0,
		"scale": 1.15, "spr_y": -8.4, "radius": 10.0, "face_right": true,
		"idle": ["res://Assets/Expansion/Enemies/SlimeSpiked/Slime_Spiked_Idle.png", 4, 1, 4, 6.0],
		"run": ["res://Assets/Expansion/Enemies/SlimeSpiked/Slime_Spiked_Run.png", 4, 1, 4, 8.0],
		"jump": ["res://Assets/Expansion/Enemies/SlimeSpiked/Slime_Spiked_Jump.png", 4, 2, 8, 11.0],
		"atk": ["res://Assets/Expansion/Enemies/SlimeSpiked/Slime_Spiked_Ability.png", 4, 1, 4, 8.0],
		"atk_fx": ["res://Assets/Expansion/Enemies/SlimeSpiked/Slime_Spiked_Ability_FX.png", 2, 2, 3, 9.0],
		"death": ["res://Assets/Expansion/Enemies/SlimeSpiked/Slime_Spiked_Death.png", 4, 2, 6, 9.0],
	},
	"dusk_bat": {
		"flying": true, "hp": 15.0, "speed": 125.0, "dmg": 2.0,
		"scale": 1.15, "spr_y": -1.0, "radius": 9.0, "face_right": true,
		"idle": ["res://Assets/Expansion/Enemies/Bat/Bat_Fly.png", 4, 1, 4, 10.0],
		"run": ["res://Assets/Expansion/Enemies/Bat/Bat_Fly.png", 4, 1, 4, 11.0],
		"atk": ["res://Assets/Expansion/Enemies/Bat/Bat_Attack.png", 4, 2, 7, 13.0],
		"atk_fx": ["res://Assets/Expansion/Enemies/Bat/Bat_Attack_FX.png", 4, 1, 4, 11.0],
		"death": ["res://Assets/Expansion/Enemies/Bat/Bat_Death.png", 4, 3, 11, 12.0],
	},
	"bone_skull": {
		"flying": true, "hp": 18.0, "speed": 88.0, "dmg": 2.0,
		"scale": 1.25, "spr_y": 0.0, "radius": 9.0, "face_right": true,
		"idle": ["res://Assets/Expansion/Enemies/Skull/Bones_SingleSkull_Idle.png", 4, 1, 4, 6.0],
		"run": ["res://Assets/Expansion/Enemies/Skull/Bones_SingleSkull_Fly.png", 4, 2, 8, 10.0],
		"death": ["res://Assets/Expansion/Enemies/Skull/Bones_SingleSkull_Death.png", 4, 3, 10, 11.0],
	},
	"demon_imp": {
		"flying": false, "hp": 26.0, "speed": 128.0, "dmg": 3.0,
		"scale": 1.25, "spr_y": -1.2, "radius": 10.0, "face_right": true,
		"idle": ["res://Assets/Expansion/Bosses/Demon/Demon_A_Idle.png", 6, 1, 6, 8.0],
		"run": ["res://Assets/Expansion/Bosses/Demon/Demon_A_Walk.png", 8, 1, 8, 11.0],
		"atk": ["res://Assets/Expansion/Bosses/Demon/Demon_A_Attack01.png", 7, 1, 7, 13.0],
		"ability": ["res://Assets/Expansion/Bosses/Demon/Demon_A_Attack02.png", 7, 1, 7, 11.0],
		"death": ["res://Assets/Expansion/Bosses/Demon/Demon_A_Death.png", 4, 1, 4, 8.0],
	},
	"blood_fiend": {
		"flying": false, "hp": 24.0, "speed": 135.0, "dmg": 2.0,
		"scale": 1.25, "spr_y": 0.0, "radius": 10.0, "face_right": true,
		"idle": ["res://Assets/Expansion/Bosses/Demon/Blood Monster_A_Idle.png", 6, 1, 6, 8.0],
		"run": ["res://Assets/Expansion/Bosses/Demon/Blood Monster_A_Walk.png", 8, 1, 8, 11.0],
		"atk": ["res://Assets/Expansion/Bosses/Demon/Blood Monster_A_Attack01.png", 8, 1, 8, 13.0],
		"ability": ["res://Assets/Expansion/Bosses/Demon/Blood Monster_A_Attack02.png", 8, 1, 8, 12.0],
		"death": ["res://Assets/Expansion/Bosses/Demon/Blood Monster_A_Death.png", 4, 1, 4, 8.0],
	},
}

var isDead: bool = false
var _cfg: Dictionary = {}
var _textures: Dictionary = {}
var _anim_key: String = ""
var _anim_t: float = 0.0
var _anim_used: int = 4
var _anim_fps: float = 8.0
var _fx_t: float = 0.0
var _fx_used: int = 0
var _fx_fps: float = 10.0

var _state: String = "idle" # idle, chase, attack, ability, roll, dive
var _state_t: float = 0.0
var _atk_cd: float = 1.2
var _action_fired: bool = false
var _shell_active: bool = false
var _facing: float = 1.0
var _move_dir: float = 1.0
var _dive_dir: Vector2 = Vector2.RIGHT
var _drop_through_timer: float = 0.0
var _stuck_timer: float = 0.0
var _stun_timer: float = 0.0
var _was_stunned: bool = false
var _base_modulate: Color = Color.WHITE
var _move_speed: float = 100.0
var _cd_scale: float = 1.0
var _speed_scale: float = 1.0

@onready var _spr: Sprite2D = $Sprite2D
@onready var _fx_spr: Sprite2D = $FxSprite


func _ready() -> void:
	if not is_in_group("Enemies"):
		add_to_group("Enemies")
	_cfg = MOB_CFG.get(mob_type, MOB_CFG["crab"])
	_speed_scale = Randomizer.get_enemy_speed_mult()
	_cd_scale = Randomizer.get_enemy_cooldown_mult()
	_move_speed = float(_cfg["speed"]) * _speed_scale
	_atk_cd = randf_range(0.85, 1.55) * _cd_scale

	if bool(_cfg["flying"]):
		collision_mask = 4

	var r: float = float(_cfg["radius"])
	var cbox := get_node_or_null("CollisionBox") as CollisionShape2D
	if cbox and cbox.shape is CircleShape2D:
		var cs := (cbox.shape as CircleShape2D).duplicate() as CircleShape2D
		cs.radius = r
		cbox.shape = cs
	var hbox := get_node_or_null("HitboxComponent/CollisionShape2D") as CollisionShape2D
	if hbox and hbox.shape is CircleShape2D:
		var hs := (hbox.shape as CircleShape2D).duplicate() as CircleShape2D
		hs.radius = r + 2.0
		hbox.shape = hs

	for key in ["idle", "run", "jump", "atk", "atk_fx", "ability", "death"]:
		if _cfg.has(key):
			var spec: Array = _cfg[key]
			_textures[key] = load(String(spec[0])) as Texture2D

	if _spr:
		var s: float = float(_cfg["scale"])
		_spr.scale = Vector2(s, s)
		_spr.position = Vector2(0.0, float(_cfg["spr_y"]))
		_spr.modulate = tint_color
		_base_modulate = tint_color
		_play_anim("idle")
	if _fx_spr:
		var s: float = float(_cfg["scale"])
		_fx_spr.scale = Vector2(s, s)
		_fx_spr.position = Vector2(0.0, float(_cfg["spr_y"]))
		_fx_spr.visible = false

	var hc := get_node_or_null("HealthComponent")
	if hc:
		hc.MAX_HEALTH = float(_cfg["hp"]) * Randomizer.get_enemy_hp_scale()
		hc.health = hc.MAX_HEALTH


func filter_incoming_attack(attack: Attack) -> Attack:
	if _shell_active and attack != null:
		var mitigated := Attack.new()
		mitigated.attack_damage = maxf(1.0, attack.attack_damage * 0.40)
		mitigated.attack_position = attack.attack_position
		mitigated.is_crit = attack.is_crit
		AudioManager.play_sfx("shield_deflect", 0.08)
		return mitigated
	return attack


func _physics_process(delta: float) -> void:
	if isDead:
		velocity = Vector2.ZERO
		if _spr and _anim_key == "death":
			_anim_t += delta * _anim_fps
			_spr.frame = mini(_anim_used - 1, int(_anim_t))
		return
	if not visible:
		velocity = Vector2.ZERO
		return

	if _drop_through_timer > 0.0:
		_drop_through_timer -= delta
		if _drop_through_timer <= 0.0:
			set_collision_mask_value(4, true)

	var is_flying := bool(_cfg["flying"])
	if _stun_timer > 0.0:
		_stun_timer = maxf(0.0, _stun_timer - delta)
		_was_stunned = true
		_shell_active = false
		if is_flying:
			velocity = velocity.move_toward(Vector2.ZERO, 420.0 * delta)
		else:
			velocity.y += GRAVITY * delta
			velocity.x = move_toward(velocity.x, 0.0, 900.0 * delta)
		if _spr:
			_spr.modulate = Color(1.4, 1.35, 0.85) if int(_stun_timer * 14.0) % 2 == 0 else _base_modulate
		move_and_slide()
		return
	elif _was_stunned:
		_was_stunned = false
		if _spr:
			_spr.modulate = _base_modulate

	_anim_t += delta
	_state_t -= delta
	_atk_cd -= delta
	if _spr and _anim_used > 0:
		var f_idx := int(_anim_t * _anim_fps)
		if _state in ["attack", "ability", "dive"] or _anim_key == "jump":
			_spr.frame = mini(_anim_used - 1, f_idx)
		else:
			_spr.frame = f_idx % _anim_used
	_tick_fx(delta)

	var aggro := pathfinding_component != null and pathfinding_component.isInVision()
	var player := pathfinding_component.get_player() if pathfinding_component else null

	if is_flying:
		_process_flying(delta, aggro, player)
	else:
		_process_grounded(delta, aggro, player)

	_sync_facing()
	move_and_slide()


func _process_grounded(delta: float, aggro: bool, player: Node2D) -> void:
	velocity.y += GRAVITY * delta
	if _state == "attack":
		if mob_type == "rat" and _state_t > 0.16:
			velocity.x = _facing * (215.0 * _speed_scale)
		elif mob_type == "demon_imp" and _state_t > 0.20:
			velocity.x = _facing * (195.0 * _speed_scale)
		elif mob_type == "blood_fiend" and _state_t > 0.22:
			velocity.x = _facing * (210.0 * _speed_scale)
		else:
			velocity.x = move_toward(velocity.x, 0.0, 950.0 * delta)
		if not _action_fired and _state_t <= 0.24:
			_action_fired = true
			if mob_type == "spiked_slime":
				_fire_radial_burst(6, 155.0, Color(0.68, 1.0, 0.42))
				AudioManager.play_sfx("slime_attack")
			elif mob_type == "crab":
				AudioManager.play_sfx("bat_attack")
		if _state_t <= 0.0:
			_state = "chase"
			_atk_cd = randf_range(1.15, 1.75) * _cd_scale
		return

	if _state == "ability":
		velocity.x = move_toward(velocity.x, 0.0, 1000.0 * delta)
		if mob_type == "crab":
			_shell_active = true
		elif not _action_fired and _state_t <= 0.28:
			_action_fired = true
			if mob_type == "demon_imp":
				var ang := 0.0 if _facing >= 0.0 else PI
				_fire_bullet(ang, 195.0, Color(1.0, 0.48, 0.20))
				AudioManager.play_sfx("skull_attack")
			elif mob_type == "blood_fiend":
				var ang := 0.0 if _facing >= 0.0 else PI
				for off in [-0.25, 0.0, 0.25]:
					_fire_bullet(ang + off, 185.0, Color(1.0, 0.22, 0.36))
				AudioManager.play_sfx("skull_attack")
		if _state_t <= 0.0:
			_shell_active = false
			_state = "chase"
			_atk_cd = randf_range(1.35, 2.05) * _cd_scale
		return

	if _state == "roll":
		velocity.x = _move_dir * (240.0 * _speed_scale)
		if is_on_wall():
			_move_dir = -_move_dir
			_facing = _move_dir
		if _state_t <= 0.0:
			_state = "chase"
			_atk_cd = randf_range(1.1, 1.65) * _cd_scale
		return

	if aggro and player:
		var dx := player.global_position.x - global_position.x
		var abs_dx := absf(dx)
		var dir := signf(dx) if abs_dx > 6.0 else 0.0
		if dir != 0.0:
			_facing = dir
		if mob_type == "spiked_slime" and is_on_floor() and _atk_cd > 0.35 and abs_dx > 36.0 and randf() < 0.04:
			velocity.y = -245.0
			velocity.x = dir * (_move_speed * 1.35)
			_play_anim("jump")
		elif mob_type == "spiked_slime" and not is_on_floor():
			velocity.x = move_toward(velocity.x, dir * _move_speed, 460.0 * delta)
			_play_anim("jump")
		else:
			velocity.x = move_toward(velocity.x, dir * _move_speed, 760.0 * delta)
			_play_anim("run" if absf(velocity.x) > 10.0 else "idle")
		if is_on_floor() and is_on_wall():
			velocity.y = -340.0
		if is_on_floor() and abs_dx > 16.0 and absf(velocity.x) < 10.0:
			_stuck_timer += delta
			if _stuck_timer >= 0.36:
				_stuck_timer = 0.0
				velocity.y = -340.0
		else:
			_stuck_timer = 0.0
		_try_drop_through_platform(player)

		if _atk_cd <= 0.0 and absf(player.global_position.y - global_position.y) < 52.0:
			_trigger_grounded_special(abs_dx, dir)
	else:
		velocity.x = move_toward(velocity.x, 0.0, 620.0 * delta)
		_play_anim("idle")


func _trigger_grounded_special(abs_dx: float, dir: float) -> void:
	_action_fired = false
	var use_dir := dir if dir != 0.0 else _facing
	match mob_type:
		"crab":
			if abs_dx > 52.0 and randf() < 0.45:
				_state = "ability"
				_state_t = 1.10
				_shell_active = true
				_play_anim("ability")
			elif abs_dx < 68.0:
				_state = "attack"
				_state_t = 0.58
				_play_anim("atk")
				_play_fx("atk_fx")
		"rat":
			if abs_dx < 92.0:
				_state = "attack"
				_state_t = 0.48
				velocity.y = -140.0
				_play_anim("atk")
				_play_fx("atk_fx")
		"pebble":
			if abs_dx < 170.0:
				_state = "roll"
				_state_t = 0.72
				_move_dir = use_dir
				_facing = use_dir
				_play_anim("run")
				AudioManager.play_sfx("golem_attack")
		"spiked_slime":
			if abs_dx < 140.0:
				_state = "attack"
				_state_t = 0.55
				_play_anim("atk")
				_play_fx("atk_fx")
		"demon_imp", "blood_fiend":
			if abs_dx > 66.0 and abs_dx < 190.0:
				_state = "ability"
				_state_t = 0.60
				_play_anim("ability")
			elif abs_dx <= 66.0:
				_state = "attack"
				_state_t = 0.52
				_play_anim("atk")
				if mob_type == "blood_fiend":
					velocity.y = -165.0


func _process_flying(delta: float, aggro: bool, player: Node2D) -> void:
	if _state == "dive":
		velocity = _dive_dir * (210.0 * _speed_scale)
		if is_on_wall() or is_on_floor() or is_on_ceiling() or _state_t <= 0.0:
			_state = "chase"
			_atk_cd = randf_range(1.4, 2.1) * _cd_scale
			_play_anim("run")
		return

	if aggro and player:
		var to_p := player.global_position - global_position
		var deadzone := 14.0 if mob_type == "bone_skull" else 8.0
		if absf(to_p.x) > deadzone:
			_facing = signf(to_p.x)
		var dist := to_p.length()
		if mob_type == "bone_skull":
			# Keep midrange 95..150px and shoot 2-bolt arcane burst
			var desired := Vector2.ZERO
			if dist < 95.0:
				desired = -to_p.normalized() * _move_speed
			elif dist > 150.0:
				desired = to_p.normalized() * _move_speed
			desired.y += sin(_anim_t * 3.5) * 18.0
			desired = _steer_around_walls(desired, player.global_position, _move_speed)
			velocity = velocity.lerp(desired, 4.5 * delta)
			_play_anim("run")
			if _atk_cd <= 0.0 and dist < 240.0:
				_atk_cd = randf_range(1.65, 2.35) * _cd_scale
				var aim := global_position.angle_to_point(player.global_position)
				_fire_bullet(aim - 0.12, 175.0, Color(0.55, 0.92, 1.0))
				_fire_bullet(aim + 0.12, 175.0, Color(0.55, 0.92, 1.0))
				AudioManager.play_sfx("skull_attack")
		else:
			# dusk_bat swoop dive
			var hover := Vector2(0.0, -34.0 + sin(_anim_t * 4.5) * 14.0)
			var target := player.global_position + hover
			var desired := _steer_around_walls((target - global_position).normalized() * _move_speed, target, _move_speed)
			velocity = velocity.lerp(desired, 5.0 * delta)
			_play_anim("run")
			if _atk_cd <= 0.0 and dist < 135.0:
				_state = "dive"
				_state_t = 0.48
				_dive_dir = to_p.normalized() if dist > 1.0 else Vector2(_facing, 0.35).normalized()
				if absf(_dive_dir.x) > 0.05:
					_facing = signf(_dive_dir.x)
				_play_anim("atk")
				_play_fx("atk_fx")
				AudioManager.play_sfx("bat_attack")
	else:
		_play_anim("idle")
		velocity = velocity.lerp(Vector2(cos(_anim_t * 1.3) * 22.0, sin(_anim_t * 2.6) * 11.0), 4.0 * delta)


func _play_anim(key: String) -> void:
	if not _spr or not _cfg.has(key) or not _textures.has(key):
		return
	if _anim_key == key:
		return
	var spec: Array = _cfg[key]
	_anim_key = key
	_spr.texture = _textures[key]
	_spr.hframes = int(spec[1])
	_spr.vframes = int(spec[2])
	_anim_used = maxi(1, int(spec[3]))
	_anim_fps = float(spec[4])
	_spr.frame = 0
	_anim_t = 0.0


func _play_fx(key: String) -> void:
	if not _fx_spr or not _cfg.has(key) or not _textures.has(key):
		return
	var spec: Array = _cfg[key]
	_fx_spr.texture = _textures[key]
	_fx_spr.hframes = int(spec[1])
	_fx_spr.vframes = int(spec[2])
	_fx_used = maxi(1, int(spec[3]))
	_fx_fps = float(spec[4])
	_fx_spr.frame = 0
	_fx_t = 0.0
	_fx_spr.visible = true


func _tick_fx(delta: float) -> void:
	if not _fx_spr or not _fx_spr.visible:
		return
	_fx_t += delta * _fx_fps
	var idx := int(_fx_t)
	if idx >= _fx_used:
		_fx_spr.visible = false
	else:
		_fx_spr.frame = idx


func _sync_facing() -> void:
	var face_right := bool(_cfg.get("face_right", true))
	var flip := (_facing < 0.0) if face_right else (_facing > 0.0)
	if _spr:
		_spr.flip_h = flip
	if _fx_spr:
		_fx_spr.flip_h = flip


func _fire_bullet(angle: float, spd: float, tint: Color) -> void:
	var b := SCN_BULLET.instantiate()
	b.global_position = global_position + Vector2(_facing * 8.0, -2.0)
	b.rotation = angle
	b.speed = spd * Randomizer.get_enemy_projectile_speed_mult()
	b.attackDamage = 2
	b.modulate = tint
	if get_parent():
		get_parent().add_child(b)


func _fire_radial_burst(count: int, spd: float, tint: Color) -> void:
	for i in count:
		_fire_bullet(float(i) * (TAU / float(count)), spd, tint)


func _steer_around_walls(desired: Vector2, target_pos: Vector2, spd: float) -> Vector2:
	if desired.length_squared() < 1.0:
		return desired
	var space := get_world_2d().direct_space_state
	if not space:
		return desired
	var q := PhysicsRayQueryParameters2D.create(global_position, global_position + desired.normalized() * 26.0, 4)
	q.collide_with_areas = false
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return desired
	var n: Vector2 = hit["normal"]
	var tangent := Vector2(-n.y, n.x)
	if tangent.dot(target_pos - global_position) < 0.0:
		tangent = -tangent
	return (tangent + n * 0.35).normalized() * spd


func _try_drop_through_platform(player: Node2D) -> void:
	if _drop_through_timer > 0.0 or not is_on_floor() or not player:
		return
	if player.global_position.y - global_position.y <= 28.0:
		return
	var space := get_world_2d().direct_space_state
	if not space:
		return
	var q_solid := PhysicsRayQueryParameters2D.create(global_position, global_position + Vector2(0, 22), 4)
	q_solid.collide_with_areas = false
	if not space.intersect_ray(q_solid).is_empty():
		return
	var q_plat := PhysicsRayQueryParameters2D.create(global_position, global_position + Vector2(0, 22), 8)
	q_plat.collide_with_areas = false
	if not space.intersect_ray(q_plat).is_empty():
		_drop_through_timer = 0.22
		set_collision_mask_value(4, false)
		position.y += 2.0
		velocity.y = maxf(velocity.y, 65.0)


func apply_parry_stun(from_pos: Vector2, duration: float = 1.1) -> void:
	_stun_timer = maxf(_stun_timer, duration)
	_shell_active = false
	_state = "chase"
	if _fx_spr:
		_fx_spr.visible = false
	if bool(_cfg["flying"]):
		var away_vec := (global_position - from_pos).normalized()
		velocity = away_vec * 210.0 if away_vec != Vector2.ZERO else Vector2.UP * 140.0
	else:
		var away := signf(global_position.x - from_pos.x)
		if away == 0.0:
			away = 1.0
		velocity = Vector2(away * 220.0, -140.0)


func _on_hitbox_component_area_entered(area: Area2D) -> void:
	if isDead or not visible:
		return
	if area is HitboxComponent and area.name == "PlayerHitboxComponent":
		var atk := Attack.new()
		atk.attack_damage = float(_cfg.get("dmg", 2.0))
		atk.attack_position = global_position
		(area as HitboxComponent).damage(atk)


func _on_health_component_die_animation() -> void:
	isDead = true
	_shell_active = false
	if has_node("HitboxComponent"):
		$HitboxComponent.set_deferred("monitorable", false)
		$HitboxComponent.set_deferred("monitoring", false)
	if _fx_spr:
		_fx_spr.visible = false
	_play_anim("death")
	Juice.play_enemy_death(self)
