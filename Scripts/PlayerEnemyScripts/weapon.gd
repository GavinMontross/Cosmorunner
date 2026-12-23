extends Sprite2D

@onready var cooltime: float = GlobalScript.fire_rate
@onready var bullet := preload("res://Scenes/PlayerStuff/bullet.tscn")

var _base_offset: Vector2 = Vector2(9, 0)
var _flash_light: PointLight2D
var _recoil_tween: Tween
var _flash_tween: Tween


func _ready() -> void:
	_base_offset = offset
	$FiringCooldown.wait_time = cooltime

	_flash_light = PointLight2D.new()
	_flash_light.color = Color(0.55, 0.92, 1.0, 1.0)
	_flash_light.energy = 0.0
	_flash_light.texture_scale = 0.55
	_flash_light.range_layer_min = 0
	_flash_light.blend_mode = Light2D.BLEND_MODE_ADD
	_flash_light.texture = Juice.get_glow_tex()
	$muzzle.add_child(_flash_light)


func _process(_delta: float) -> void:
	if get_tree().paused or GlobalScript.modal_ui_open or SceneTransition.is_transitioning:
		return
	var owner_plr := get_parent()
	if owner_plr and "_is_dead" in owner_plr and owner_plr._is_dead:
		return
	look_at(get_global_mouse_position())
	if Input.is_action_pressed("fire") and $FiringCooldown.is_stopped():
		var wdef := GlobalScript.get_weapon_def()
		shoot()
		AudioManager.play_sfx("gun", 0.05, 0.0, float(wdef.get("pitch", 1.0)))
	cooltime = GlobalScript.get_effective_fire_rate()
	$FiringCooldown.wait_time = cooltime


func shoot() -> void:
	var muzzle_pos: Vector2 = $muzzle.global_position
	var aim_dir := Vector2.RIGHT.rotated(global_rotation)
	var spawn_pos: Vector2 = muzzle_pos
	var space := get_world_2d().direct_space_state
	if space:
		var wall_q := PhysicsRayQueryParameters2D.create(global_position, muzzle_pos, 4)
		wall_q.collide_with_areas = false
		wall_q.collide_with_bodies = true
		wall_q.hit_from_inside = true
		var whit := space.intersect_ray(wall_q)
		if not whit.is_empty():
			spawn_pos = Vector2(whit["position"]) - aim_dir * 2.0
		else:
			var hb_q := PhysicsRayQueryParameters2D.create(global_position, muzzle_pos, 2)
			hb_q.collide_with_areas = true
			hb_q.collide_with_bodies = false
			hb_q.hit_from_inside = true
			var hhit := space.intersect_ray(hb_q)
			if not hhit.is_empty() and hhit["collider"] is HitboxComponent and hhit["collider"].name != "PlayerHitboxComponent":
				spawn_pos = global_position

	var wdef := GlobalScript.get_weapon_def()
	var cdef: Dictionary = GlobalScript.COSMETIC_DEFS.get(GlobalScript.equipped_cosmetic, GlobalScript.COSMETIC_DEFS["eva_standard"])
	var w_col: Color = wdef.get("color", Color.WHITE)
	var b_tint: Color = cdef.get("bullet", Color.WHITE).lerp(w_col, 0.55)

	var world := get_tree().current_scene
	var target_parent: Node = world if world else get_parent()

	var base_dmg: int = maxi(1, int(round(float(GlobalScript.attack_damage) * float(wdef.get("dmg_mult", 1.0)))))
	var b_speed: float = float(wdef.get("speed", 520.0))
	var b_pierce: int = int(wdef.get("pierce", 0))
	var pellets: int = int(wdef.get("pellets", 1))
	var spread_deg: float = float(wdef.get("spread_deg", 0.0))

	for i in range(pellets):
		var offset_ang := 0.0
		if pellets > 1:
			var t := float(i) / float(pellets - 1) - 0.5
			offset_ang = deg_to_rad(t * spread_deg + randf_range(-2.0, 2.0))
		elif spread_deg > 0.0:
			offset_ang = deg_to_rad(randf_range(-spread_deg, spread_deg))

		var b := bullet.instantiate()
		b.rotation = global_rotation + offset_ang
		b.global_position = spawn_pos
		b.speed = b_speed
		b.attackDamage = base_dmg
		b.bonus_pierce = b_pierce
		if b_pierce >= 2:
			b.scale = Vector2(1.25, 1.15)
		b.modulate = b_tint
		target_parent.add_child(b)

	var spread_stacks: int = GlobalScript.get_relic("spread_shot")
	if spread_stacks > 0:
		var pairs: int = 1 + (spread_stacks - 1) / 2
		var extra_dmg: int = maxi(1, int(round(float(base_dmg) * 0.55)))
		for p_idx in range(1, pairs + 1):
			var ang: float = deg_to_rad(10.0 * float(p_idx))
			for sign_v in [-1.0, 1.0]:
				var sb = bullet.instantiate()
				sb.rotation = global_rotation + ang * sign_v
				sb.global_position = spawn_pos
				sb.speed = b_speed
				sb.scale = Vector2(0.88, 0.88)
				sb.attackDamage = extra_dmg
				sb.bonus_pierce = b_pierce
				sb.modulate = b_tint
				target_parent.add_child(sb)
		if spread_stacks % 2 == 0:
			var extra_b = bullet.instantiate()
			extra_b.rotation = global_rotation + deg_to_rad(randf_range(-6.0, 6.0))
			extra_b.global_position = spawn_pos
			extra_b.speed = b_speed
			extra_b.scale = Vector2(0.88, 0.88)
			extra_b.attackDamage = extra_dmg
			extra_b.bonus_pierce = b_pierce
			extra_b.modulate = b_tint
			target_parent.add_child(extra_b)

	# Swarm Matrix Synergy (spread_shot + homing): fire +1 extra micro-seeker bolt
	if GlobalScript.has_synergy("swarm_matrix"):
		var m := bullet.instantiate()
		m.rotation = global_rotation + deg_to_rad(randf_range(-16.0, 16.0))
		m.global_position = spawn_pos
		m.speed = b_speed * 0.92
		m.scale = Vector2(0.82, 0.82)
		m.attackDamage = maxi(1, int(round(float(base_dmg) * 0.50)))
		m.bonus_pierce = b_pierce
		m.modulate = Color(1.0, 0.68, 0.35)
		target_parent.add_child(m)

	_spawn_muzzle_flash(spawn_pos, aim_dir)
	_play_recoil()

	var kick_amt := 2.6 if GlobalScript.equipped_weapon in ["scatter_cannon", "rail_lance"] else 1.5
	Juice.kick(-aim_dir, kick_amt)
	Juice.shake(0.11 if kick_amt > 2.0 else 0.07)
	$FiringCooldown.wait_time = GlobalScript.get_effective_fire_rate()
	$FiringCooldown.start()


func _play_recoil() -> void:
	if _recoil_tween and _recoil_tween.is_valid():
		_recoil_tween.kill()
	offset = _base_offset + Vector2(-2.5, 0)
	_recoil_tween = create_tween()
	_recoil_tween.tween_property(self, "offset", _base_offset, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _spawn_muzzle_flash(muzzle_pos: Vector2, aim_dir: Vector2) -> void:
	if _flash_tween and _flash_tween.is_valid():
		_flash_tween.kill()

	_flash_tween = create_tween()
	if _flash_light:
		_flash_light.energy = 0.45
		_flash_tween.tween_property(_flash_light, "energy", 0.0, 0.04)

	var world := get_tree().current_scene
	if world:
		var flash := Polygon2D.new()
		flash.top_level = true
		flash.z_index = 8
		flash.global_position = muzzle_pos + aim_dir * 2.0
		flash.rotation = aim_dir.angle() + randf_range(-0.25, 0.25)
		flash.color = Color(0.85, 0.98, 1.0, 0.95)
		flash.material = Juice.get_add_mat()
		flash.polygon = PackedVector2Array([
			Vector2(0, -1.5), Vector2(4.5, -3.0), Vector2(7.0, 0.0), Vector2(4.5, 3.0), Vector2(0, 1.5)
		])
		world.add_child(flash)
		var ftw := flash.create_tween()
		ftw.tween_property(flash, "scale", Vector2(1.25, 0.5), 0.045)
		ftw.parallel().tween_property(flash, "modulate:a", 0.0, 0.045)
		ftw.tween_callback(flash.queue_free)
