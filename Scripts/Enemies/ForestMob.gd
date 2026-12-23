extends CharacterBody2D
## Forest Biome Enemy AI supporting Boar (charger), Small Bee (flying), and Snail (armored ground mob).

const GRAVITY: float = 920.0

@export_enum("boar", "bee", "snail") var mob_type: String = "boar"
@export var pathfinding_component: PathfindingComponent

const MOB_CFG := {
	"boar": {
		"tex": "res://Assets/HighForest/Legacy-Fantasy - High Forest 2.3/Mob/Boar/Run/Run-Sheet.png",
		"hframes": 6, "vframes": 1, "scale": 0.85,
		"flying": false, "hp": 18.0, "speed": 120.0, "dmg": 2.0,
	},
	"bee": {
		"tex": "res://Assets/HighForest/Legacy-Fantasy - High Forest 2.3/Mob/Small Bee/Fly/Fly-Sheet.png",
		"hframes": 4, "vframes": 1, "scale": 0.62,
		"flying": true, "hp": 12.0, "speed": 112.0, "dmg": 2.0,
	},
	"snail": {
		"tex": "res://Assets/HighForest/Legacy-Fantasy - High Forest 2.3/Mob/Snail/walk-Sheet.png",
		"hframes": 8, "vframes": 1, "scale": 0.80,
		"flying": false, "hp": 26.0, "speed": 60.0, "dmg": 2.0,
	},
}

var isDead: bool = false
var _cfg: Dictionary = {}
var _anim_t: float = 0.0
var _charge_t: float = 0.0
var _charge_cd: float = 1.2
var _charge_dir: float = 1.0
var _drop_through_timer: float = 0.0
var _stuck_timer: float = 0.0
var _stun_timer: float = 0.0
var _was_stunned: bool = false
var _base_modulate: Color = Color.WHITE
var _move_speed: float = 100.0
var _cd_scale: float = 1.0
var _speed_scale: float = 1.0

@onready var _spr: Sprite2D = $Sprite2D


func _ready() -> void:
	if not is_in_group("Enemies"):
		add_to_group("Enemies")
	_cfg = MOB_CFG.get(mob_type, MOB_CFG["boar"])
	_speed_scale = Randomizer.get_enemy_speed_mult()
	_cd_scale = Randomizer.get_enemy_cooldown_mult()
	_move_speed = float(_cfg["speed"]) * _speed_scale
	_charge_cd *= _cd_scale
	if _spr:
		_base_modulate = _spr.modulate
		var tex := load(String(_cfg["tex"])) as Texture2D
		if tex:
			_spr.texture = tex
		_spr.hframes = int(_cfg["hframes"])
		_spr.vframes = int(_cfg["vframes"])
		var s: float = float(_cfg["scale"])
		_spr.scale = Vector2(s, s)
	var hc := get_node_or_null("HealthComponent")
	if hc:
		hc.MAX_HEALTH = float(_cfg["hp"]) * Randomizer.get_enemy_hp_scale()
		hc.health = hc.MAX_HEALTH


func _physics_process(delta: float) -> void:
	if isDead:
		velocity = Vector2.ZERO
		$HitboxComponent.monitorable = false
		$HitboxComponent.monitoring = false
		return
	if not visible:
		velocity = Vector2.ZERO
		return

	if _drop_through_timer > 0.0:
		_drop_through_timer -= delta
		if _drop_through_timer <= 0.0:
			set_collision_mask_value(4, true)

	if _stun_timer > 0.0:
		_stun_timer = maxf(0.0, _stun_timer - delta)
		_was_stunned = true
		if bool(_cfg["flying"]):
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
	if _spr and _spr.hframes > 1:
		_spr.frame = int(_anim_t * 10.0) % _spr.hframes

	var aggro := pathfinding_component != null and pathfinding_component.isInVision()
	var player := pathfinding_component.get_player() if pathfinding_component else null
	var is_flying := bool(_cfg["flying"])
	var spd := _move_speed

	if not is_flying:
		velocity.y += GRAVITY * delta
		if aggro and player:
			var dx := player.global_position.x - global_position.x
			var dir := signf(dx) if absf(dx) > 6.0 else 0.0
			if mob_type == "boar":
				_charge_cd -= delta
				if _charge_t > 0.0:
					_charge_t -= delta
					velocity.x = _charge_dir * (240.0 * _speed_scale)
					if is_on_floor() and is_on_wall():
						_charge_t = 0.0
						velocity.y = -345.0
				elif _charge_cd <= 0.0 and absf(dx) < 160.0 and absf(player.global_position.y - global_position.y) < 32.0:
					_charge_cd = 1.65 * _cd_scale
					_charge_t = 0.42
					_charge_dir = dir if dir != 0.0 else 1.0
				else:
					velocity.x = move_toward(velocity.x, dir * spd, 800.0 * delta)
				if is_on_floor() and absf(dx) > 16.0 and absf(velocity.x) < 10.0:
					_stuck_timer += delta
					if _stuck_timer >= 0.40:
						_stuck_timer = 0.0
						velocity.y = -345.0
				else:
					_stuck_timer = 0.0
			else:
				velocity.x = move_toward(velocity.x, dir * spd, 600.0 * delta)
				if is_on_floor() and absf(dx) > 16.0 and absf(velocity.x) < 10.0:
					_stuck_timer += delta
					if _stuck_timer >= 0.35:
						_stuck_timer = 0.0
						velocity.y = -330.0
				else:
					_stuck_timer = 0.0
			if is_on_floor() and is_on_wall():
				velocity.y = -345.0 if mob_type == "boar" else -330.0
			_try_drop_through_platform(player)
		else:
			_charge_t = 0.0
			velocity.x = move_toward(velocity.x, 0.0, 600.0 * delta)
	else:
		if aggro and player:
			var to_p := (player.global_position - global_position)
			var hover := Vector2(0.0, sin(_anim_t * 4.5) * 18.0)
			var desired := _steer_around_walls(to_p.normalized() * spd + hover, player.global_position, spd)
			velocity = velocity.lerp(desired, 5.0 * delta)
		else:
			velocity = velocity.lerp(Vector2(cos(_anim_t * 1.4) * 24.0, sin(_anim_t * 2.8) * 12.0), 4.0 * delta)

	if _spr and absf(velocity.x) > 5.0:
		# HighForest mob sheets face left by default
		_spr.flip_h = velocity.x > 0.0

	move_and_slide()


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
	_charge_t = 0.0
	if mob_type == "bee":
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
	Juice.play_enemy_death(self)
