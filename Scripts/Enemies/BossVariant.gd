extends CharacterBody2D
## Multi-archetype boss controller supporting:
## - "cryo"       (Cryo Sentinel: hovering frost spiral + 3-shot icicle volley)
## - "solaris"    (Solaris Warden: leap slam + dual shockwaves + 5-way solar fan)
## - "matriarch"  (Phantom Matriarch: corner teleports + void spread + bat summons)
## - "juggernaut" (Abyssal Juggernaut: bull rush + 10-way mortar ring + enrage <50% HP)

@export_enum("cryo", "solaris", "matriarch", "juggernaut") var boss_type: String = "cryo"
@export var health_component: HealthComponent

const SCN_ENEMY_BULLET := preload("res://Scenes/Enemies/enemyBullet.tscn")
const SCN_BAT := preload("res://Scenes/Enemies/enemyBat.tscn")

const BOSS_CONFIG := {
	"cryo": {
		"title": "CRYO SENTINEL",
		"tex": "res://Assets/enemies/Golem_Full.png",
		"hframes": 9, "vframes": 9, "anim_frames": 4, "scale": 1.65,
		"offset": Vector2(0.0, -1.0), "body_r": 18.0, "body_h": 44.0, "hit_r": 22.0, "hit_h": 46.0,
		"color": Color(0.45, 0.92, 1.0),
		"flying": true, "hp": 210.0, "speed": 110.0, "atk_cd": 1.48,
	},
	"solaris": {
		"title": "SOLARIS WARDEN",
		"tex": "res://Assets/enemies/boss.png",
		"hframes": 16, "vframes": 8, "anim_frames": 8, "scale": 0.90,
		"offset": Vector2(0.0, -25.0), "body_r": 22.0, "body_h": 70.0, "hit_r": 26.0, "hit_h": 72.0,
		"color": Color(1.0, 0.72, 0.28),
		"flying": false, "hp": 230.0, "speed": 130.0, "atk_cd": 1.68,
	},
	"matriarch": {
		"title": "PHANTOM MATRIARCH",
		"tex": "res://Assets/enemies/skull.png",
		"hframes": 4, "vframes": 4, "anim_frames": 4, "scale": 1.75,
		"offset": Vector2(0.0, 1.0), "body_r": 20.0, "body_h": 46.0, "hit_r": 24.0, "hit_h": 48.0,
		"color": Color(0.88, 0.42, 1.0),
		"flying": true, "hp": 195.0, "speed": 90.0, "atk_cd": 1.60,
	},
	"juggernaut": {
		"title": "ABYSSAL JUGGERNAUT",
		"tex": "res://Assets/enemies/slime.png",
		"hframes": 8, "vframes": 3, "anim_frames": 4, "scale": 1.9,
		"offset": Vector2(0.0, -4.5), "body_r": 13.5, "body_h": 27.0, "hit_r": 20.0, "hit_h": 40.0,
		"color": Color(0.35, 1.0, 0.55),
		"flying": false, "hp": 250.0, "speed": 150.0, "atk_cd": 1.75,
	},
}

var _arena_bounds: Rect2 = Rect2(64.0, 64.0, 544.0, 224.0)
var _teleport_spots: Array[Vector2] = []

var isDying: bool = false
var isDead: bool = false
var _atk_timer: float = 1.4
var _move_t: float = 0.0
var _spiral_angle: float = 0.0
var _rush_timer: float = 0.0
var _rush_dir: float = 1.0
var _was_in_air: bool = false
var _solaris_leaping: bool = false
var _player: Node2D = null
var _accent: Color = Color.CYAN
var _base_modulate: Color = Color.WHITE
var _base_scale: Vector2 = Vector2.ONE
var _is_flying: bool = false
var _base_speed: float = 100.0
var _atk_cd: float = 2.0
var _phase_atk: int = 0
var _stun_timer: float = 0.0
var _stuck_timer: float = 0.0
var _drop_through_timer: float = 0.0

@onready var _spr: Sprite2D = $Sprite


func _ready() -> void:
	add_to_group("boss")
	add_to_group("Enemies")
	var cfg: Dictionary = BOSS_CONFIG.get(boss_type, BOSS_CONFIG["cryo"])
	_accent = cfg["color"]
	_is_flying = bool(cfg["flying"])
	if _is_flying:
		collision_mask = 4
	_base_speed = float(cfg["speed"]) * Randomizer.get_enemy_speed_mult()
	_atk_cd = float(cfg["atk_cd"]) * Randomizer.get_enemy_cooldown_mult()

	if _spr:
		var tex := load(cfg["tex"]) as Texture2D
		if tex:
			_spr.texture = tex
		_spr.hframes = int(cfg["hframes"])
		_spr.vframes = int(cfg["vframes"])
		_spr.frame = 0
		_spr.offset = cfg.get("offset", Vector2.ZERO)
		_spr.modulate = _accent.lerp(Color.WHITE, 0.32)
		_base_modulate = _spr.modulate
		var sc := float(cfg["scale"])
		_spr.scale = Vector2(sc, sc)
		_base_scale = _spr.scale

	var cbox := get_node_or_null("CollisionBox") as CollisionShape2D
	if cbox and cbox.shape is CapsuleShape2D:
		var cap := (cbox.shape as CapsuleShape2D).duplicate() as CapsuleShape2D
		cap.radius = float(cfg.get("body_r", 18.0))
		cap.height = float(cfg.get("body_h", 46.0))
		cbox.shape = cap

	var hbox := get_node_or_null("HitboxComponent/HitBox") as CollisionShape2D
	if hbox and hbox.shape is CapsuleShape2D:
		var hcap := (hbox.shape as CapsuleShape2D).duplicate() as CapsuleShape2D
		hcap.radius = float(cfg.get("hit_r", 20.0))
		hcap.height = float(cfg.get("hit_h", 48.0))
		hbox.shape = hcap

	if health_component:
		health_component.MAX_HEALTH = float(cfg["hp"]) * Randomizer.get_enemy_hp_scale()
		health_component.health = health_component.MAX_HEALTH
		GlobalScript.set_boss_health(health_component.health, health_component.MAX_HEALTH, cfg["title"])
		health_component.takeDamage.connect(func():
			if is_instance_valid(health_component):
				GlobalScript.set_boss_health(health_component.health, health_component.MAX_HEALTH)
		)
		health_component.bossDie.connect(_on_boss_die)

	_player = get_tree().get_first_node_in_group("player") as Node2D
	_compute_arena_bounds()


func _compute_arena_bounds() -> void:
	var tm: TileMap = null
	var owner_scene := get_parent()
	if owner_scene:
		tm = owner_scene.get_node_or_null("TileMap") as TileMap
	if not tm:
		var cs := get_tree().current_scene
		if cs:
			tm = cs.get_node_or_null("TileMap") as TileMap
			if not tm:
				var tms := cs.find_children("*", "TileMap", true, false)
				if not tms.is_empty():
					tm = tms[0] as TileMap
	if tm and not tm.get_used_cells(0).is_empty():
		var ur := tm.get_used_rect()
		var ts := Vector2(tm.tile_set.tile_size) if tm.tile_set else Vector2(16, 16)
		var tl := tm.to_global(Vector2(ur.position) * ts) + Vector2(48.0, 48.0)
		var br := tm.to_global(Vector2(ur.end) * ts) - Vector2(48.0, 48.0)
		if br.x > tl.x + 64.0 and br.y > tl.y + 64.0:
			_arena_bounds = Rect2(tl, br - tl)
	var cx := _arena_bounds.get_center().x
	var cy := _arena_bounds.get_center().y
	var l := _arena_bounds.position.x
	var r := _arena_bounds.end.x
	var t := _arena_bounds.position.y
	var b := _arena_bounds.end.y
	var raw_spots: Array[Vector2] = [
		Vector2(lerpf(l, cx, 0.25), lerpf(t, cy, 0.35)),
		Vector2(lerpf(cx, r, 0.75), lerpf(t, cy, 0.35)),
		Vector2(cx, t + 24.0),
		Vector2(lerpf(l, cx, 0.35), lerpf(cy, b, 0.7)),
		Vector2(lerpf(cx, r, 0.65), lerpf(cy, b, 0.7)),
	]
	_teleport_spots.clear()
	for s in raw_spots:
		_teleport_spots.append(_sanitize_arena_spot(s, tm, b))


func _sanitize_arena_spot(spot: Vector2, tm: TileMap, max_y: float) -> Vector2:
	if not tm or not tm.tile_set:
		return spot
	var p := spot
	for _step in range(16):
		var cell := tm.local_to_map(tm.to_local(p))
		var blocked := false
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				var td := tm.get_cell_tile_data(0, cell + Vector2i(dx, dy))
				if td and td.get_collision_polygons_count(0) > 0 and not td.is_collision_polygon_one_way(0, 0):
					blocked = true
					break
			if blocked:
				break
		if not blocked:
			return p
		p.y = minf(max_y - 16.0, p.y + 16.0)
	return spot


func _physics_process(delta: float) -> void:
	if isDying or isDead:
		velocity = Vector2.ZERO
		return
	if _stun_timer > 0.0:
		_stun_timer = maxf(0.0, _stun_timer - delta)
		if not _is_flying:
			velocity.y += 980.0 * delta
		velocity.x = move_toward(velocity.x, 0.0, 900.0 * delta)
		move_and_slide()
		return
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D

	if _drop_through_timer > 0.0:
		_drop_through_timer -= delta
		if _drop_through_timer <= 0.0:
			set_collision_mask_value(4, true)

	_move_t += delta
	var cfg: Dictionary = BOSS_CONFIG.get(boss_type, BOSS_CONFIG["cryo"])
	var anim_cnt: int = int(cfg.get("anim_frames", _spr.hframes if _spr else 1))
	if _spr and anim_cnt > 1:
		var frame_offset := 4 if (boss_type == "juggernaut" and absf(velocity.x) > 10.0) else 0
		_spr.frame = frame_offset + (int(_move_t * 6.0) % anim_cnt)

	var enraged := health_component != null and health_component.health <= health_component.MAX_HEALTH * 0.5
	var eff_cd := _atk_cd * (0.72 if enraged else 1.0)

	if _is_flying:
		_process_flying(delta)
	else:
		_process_grounded(delta, enraged)

	_atk_timer -= delta
	if _atk_timer <= 0.0:
		_atk_timer = eff_cd
		_perform_attack(enraged)


func _process_flying(delta: float) -> void:
	if boss_type == "cryo":
		var ac := _arena_bounds.get_center()
		var target := Vector2(ac.x + sin(_move_t * 1.1) * (_arena_bounds.size.x * 0.36), _arena_bounds.position.y + 48.0 + cos(_move_t * 1.8) * 28.0)
		var desired := (target - global_position) * 2.4
		velocity = _steer_around_walls(desired, target)
	else: # matriarch hovers gently between teleports
		velocity = Vector2(cos(_move_t * 1.4) * 26.0, sin(_move_t * 2.1) * 22.0)
	if _player and _spr:
		_spr.flip_h = _player.global_position.x < global_position.x
	move_and_slide()


func _steer_around_walls(desired: Vector2, target_pos: Vector2) -> Vector2:
	if desired.length_squared() < 1.0:
		return desired
	var space := get_world_2d().direct_space_state
	if not space:
		return desired
	var q := PhysicsRayQueryParameters2D.create(global_position, global_position + desired.normalized() * 28.0, 4)
	q.collide_with_areas = false
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return desired
	var n: Vector2 = hit["normal"]
	var tangent := Vector2(-n.y, n.x)
	if tangent.dot(target_pos - global_position) < 0.0:
		tangent = -tangent
	return (tangent + n * 0.4).normalized() * maxf(desired.length(), 70.0)


func _process_grounded(delta: float, enraged: bool) -> void:
	velocity.y += 980.0 * delta
	if _rush_timer > 0.0:
		_rush_timer -= delta
		var rush_spd := 310.0 if enraged else 255.0
		velocity.x = _rush_dir * rush_spd
		if is_on_wall():
			_rush_timer = 0.0
			if is_on_floor():
				velocity.y = -345.0
	elif _player:
		var dx := _player.global_position.x - global_position.x
		var dir := signf(dx) if absf(dx) > 22.0 else 0.0
		var spd := _base_speed * (1.25 if enraged else 1.0)
		velocity.x = move_toward(velocity.x, dir * spd, 850.0 * delta)
		if _spr and dir != 0.0:
			_spr.flip_h = dir < 0.0
		if is_on_floor() and absf(dir) > 0.1 and absf(velocity.x) < 12.0:
			_stuck_timer += delta
			if _stuck_timer >= 0.30:
				_stuck_timer = 0.0
				velocity.y = -345.0
		else:
			_stuck_timer = 0.0
		_try_drop_through_platform()
	if is_on_floor() and is_on_wall():
		velocity.y = -345.0

	move_and_slide()
	if boss_type == "solaris":
		if not is_on_floor():
			_was_in_air = true
		elif _solaris_leaping and _was_in_air:
			_solaris_leaping = false
			_was_in_air = false
			Juice.shake(0.2)
			Juice.play_fx(get_tree().current_scene, "fire_sparks", global_position + Vector2(0, 10), {"scale": 0.55, "color": _accent})
			_fire_bullet(0.0, 155.0, _accent)
			_fire_bullet(PI, 155.0, _accent)
		else:
			_was_in_air = false


func _try_drop_through_platform() -> void:
	if _drop_through_timer > 0.0 or not is_on_floor() or not is_instance_valid(_player):
		return
	if _player.global_position.y - global_position.y <= 32.0:
		return
	var space := get_world_2d().direct_space_state
	if not space:
		return
	var foot_y := float(BOSS_CONFIG.get(boss_type, {}).get("body_h", 46.0)) * 0.5
	var ray_from := global_position + Vector2(0, maxf(0.0, foot_y - 6.0))
	var ray_to := global_position + Vector2(0, foot_y + 14.0)
	var q_solid := PhysicsRayQueryParameters2D.create(ray_from, ray_to, 4)
	q_solid.collide_with_areas = false
	if not space.intersect_ray(q_solid).is_empty():
		return
	var q_plat := PhysicsRayQueryParameters2D.create(ray_from, ray_to, 8)
	q_plat.collide_with_areas = false
	if not space.intersect_ray(q_plat).is_empty():
		_drop_through_timer = 0.24
		set_collision_mask_value(4, false)
		position.y += 2.0
		velocity.y = maxf(velocity.y, 70.0)


func _perform_attack(enraged: bool) -> void:
	_phase_atk = (_phase_atk + 1) % 3
	var world := get_tree().current_scene
	if world:
		Juice.play_fx(world, "warped_spark", global_position, {"scale": 0.55, "color": _accent})
	var aim := (_player.global_position - global_position).angle() if _player else 0.0
	var loop_bonus := mini(2, Randomizer.get_loop())

	match boss_type:
		"cryo":
			if _phase_atk == 0:
				var arms := (8 if enraged else 6) + loop_bonus * 2
				for i in arms:
					_fire_bullet(_spiral_angle + i * (TAU / arms), 105.0, _accent)
				_spiral_angle += 0.35
			else:
				var offsets: Array[float] = [-0.22, 0.0, 0.22]
				if loop_bonus >= 1:
					offsets.append(-0.42)
					offsets.append(0.42)
				for off in offsets:
					_fire_bullet(aim + off, 130.0, _accent)
		"solaris":
			if _phase_atk == 0 and is_on_floor():
				velocity.y = -350.0
				if _player:
					velocity.x = signf(_player.global_position.x - global_position.x) * 180.0
				_solaris_leaping = true
				_was_in_air = false
			else:
				var count := (7 if enraged else 5) + loop_bonus * 2
				for i in count:
					var off := (float(i) - float(count - 1) * 0.5) * 0.16
					_fire_bullet(aim + off, 125.0, _accent)
		"matriarch":
			if _phase_atk == 0:
				var spot: Vector2 = _teleport_spots.pick_random() if not _teleport_spots.is_empty() else global_position
				if world:
					Juice.play_fx(world, "spawn_portal", global_position, {"scale": 0.65, "color": _accent})
				global_position = spot
				if world:
					Juice.play_fx(world, "spawn_portal", global_position, {"scale": 0.65, "color": _accent})
			elif _phase_atk == 1:
				var mcount := (7 if enraged else 5) + loop_bonus * 2
				for i in mcount:
					var off := (float(i) - float(mcount - 1) * 0.5) * 0.18
					_fire_bullet(aim + off, 110.0, _accent)
			else:
				_try_summon_bat()
		"juggernaut":
			if _phase_atk == 0 and is_on_floor():
				_rush_dir = signf(_player.global_position.x - global_position.x) if _player else 1.0
				if _rush_dir == 0.0:
					_rush_dir = 1.0
				_rush_timer = 0.85
				Juice.pop(_spr, 1.25, 0.2)
			else:
				var ring_n := (12 if enraged else 8) + loop_bonus * 2
				for i in ring_n:
					_fire_bullet(i * (TAU / ring_n), 105.0, _accent)


func _fire_bullet(ang: float, spd: float, col: Color) -> void:
	var b := SCN_ENEMY_BULLET.instantiate()
	b.rotation = ang
	b.speed = spd * Randomizer.get_enemy_projectile_speed_mult()
	b.global_position = global_position
	b.modulate = col.lerp(Color.WHITE, 0.35)
	if get_parent():
		get_parent().add_child(b)


func _try_summon_bat() -> void:
	var active_minions := 0
	for e in get_tree().get_nodes_in_group("Enemies"):
		if e != self and is_instance_valid(e) and not ("isDead" in e and e.isDead):
			active_minions += 1
	var max_minions := 2 + mini(2, Randomizer.get_loop())
	if active_minions >= max_minions or not get_parent():
		return
	var spawn_pos := global_position + Vector2(randf_range(-40, 40), 20)
	var space := get_world_2d().direct_space_state
	if space:
		var rq := PhysicsRayQueryParameters2D.create(global_position, spawn_pos, 4)
		rq.collide_with_areas = false
		var rhit := space.intersect_ray(rq)
		if not rhit.is_empty():
			spawn_pos = Vector2(rhit["position"]) + Vector2(rhit["normal"]) * 12.0
	var bat := SCN_BAT.instantiate() as Node2D
	bat.global_position = spawn_pos
	bat.add_to_group("Enemies", true)
	get_parent().add_child(bat)
	Juice.play_fx(get_tree().current_scene, "spawn_portal", bat.global_position, {"scale": 0.55, "color": _accent})


func _on_hitbox_component_area_entered(area: Area2D) -> void:
	if isDying or isDead:
		return
	if area is HitboxComponent and area.name == "PlayerHitboxComponent":
		var atk := Attack.new()
		atk.attack_damage = 3.0
		atk.attack_position = global_position
		(area as HitboxComponent).damage(atk)


func apply_parry_stun(from_pos: Vector2, duration: float = 0.35) -> void:
	_stun_timer = maxf(_stun_timer, minf(duration, 0.35))
	_rush_timer = 0.0
	_solaris_leaping = false
	var away := signf(global_position.x - from_pos.x)
	if away == 0.0:
		away = 1.0
	velocity = Vector2(away * 140.0, -70.0 if not _is_flying else 0.0)
	if _spr:
		Juice.flash(_spr, Color(1.6, 1.45, 0.85, 1.0), 0.16, _base_modulate)


func _on_boss_die() -> void:
	isDying = true
	isDead = true
	remove_from_group("Enemies")
	collision_layer = 0
	if has_node("HitboxComponent"):
		$HitboxComponent.set_deferred("monitorable", false)
		$HitboxComponent.set_deferred("monitoring", false)
	AudioManager.play_sfx("golem_attack")
	if _spr and is_instance_valid(_spr):
		Juice.stop_pop(_spr)
		var tw := _spr.create_tween()
		tw.set_parallel(true)
		tw.tween_property(_spr, "modulate:a", 0.0, 0.32)
		tw.tween_property(_spr, "scale", Vector2.ZERO, 0.32)
		tw.chain().tween_callback(func():
			if is_instance_valid(_spr):
				_spr.visible = false
		)
