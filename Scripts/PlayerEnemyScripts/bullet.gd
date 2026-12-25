extends Area2D

@export var speed: float = 520.0
@export var attackDamage: int = -1
@export var bypass_shield: bool = false
@export var bonus_pierce: int = 0
@export var knockbackForce: float = 0.0
@export var stun_time: float = 1.5
@export var max_lifetime: float = 2.5
@export var is_crit: bool = false
@export var bounce_bonus_applied: bool = false
@export var proc_coeff: float = 1.0
@export var bolt_style: String = "pulse_rifle"
@export var bolt_color: Color = Color(0.32, 0.94, 1.0)

var _has_hit: bool = false
var _life: float = 0.0
var _exclude_rids: Array[RID] = []
var _pierce_left: int = 0
var _bounces_left: int = 0
var _homing_stacks: int = 0
var _explosive_stacks: int = 0
var _hit_targets: Dictionary = {}
var _bolt_visual: Node2D = null
var _bolt_light: PointLight2D = null
var _streak_trail: Line2D = null
var _trail_pts: Array[Vector2] = []
var _is_heavy_bolt: bool = false


func _ready() -> void:
	set_as_top_level(true)
	if attackDamage < 0:
		attackDamage = GlobalScript.attack_damage
	_pierce_left = GlobalScript.get_relic("pierce") + bonus_pierce
	_bounces_left = GlobalScript.get_relic("ricochet")
	_homing_stacks = GlobalScript.get_relic("homing")
	_explosive_stacks = GlobalScript.get_relic("explosive")

	# Inherit tint from modulate if bolt_color wasn't customized
	if modulate != Color.WHITE and bolt_color == Color(0.32, 0.94, 1.0):
		bolt_color = modulate
	modulate = Color.WHITE

	if not is_crit and randf() < GlobalScript.get_crit_chance():
		is_crit = true
		bolt_color = Color(1.0, 0.86, 0.28)
		scale *= 1.15

	_is_heavy_bolt = bolt_style in ["rail_lance", "scatter_cannon"] or is_crit
	_build_star_wars_bolt()

	var p := get_tree().get_first_node_in_group("player")
	if p:
		var phb := p.get_node_or_null("PlayerHitboxComponent") as CollisionObject2D
		if phb:
			_exclude_rids = [phb.get_rid()]


func _build_star_wars_bolt() -> void:
	if has_node("AnimatedSprite2D"):
		$AnimatedSprite2D.visible = false

	# Per-weapon Star Wars plasma bolt proportions (elongated white-hot core + neon plasma sheath)
	var b_len := 20.0
	var b_half_w := 2.3
	var core_half_w := 0.95
	var light_energy := 0.95
	var light_scale := 0.92

	match bolt_style:
		"rail_lance":
			b_len = 34.0
			b_half_w = 2.8
			core_half_w = 1.25
			light_energy = 1.45
			light_scale = 1.38
		"scatter_cannon":
			b_len = 14.5
			b_half_w = 2.7
			core_half_w = 1.15
			light_energy = 0.82
			light_scale = 0.84
		"plasma_smg":
			b_len = 17.5
			b_half_w = 1.85
			core_half_w = 0.78
			light_energy = 0.78
			light_scale = 0.78
		"drone":
			b_len = 13.0
			b_half_w = 1.7
			core_half_w = 0.70
			light_energy = 0.65
			light_scale = 0.70
		"parry":
			b_len = 26.0
			b_half_w = 2.9
			core_half_w = 1.30
			light_energy = 1.35
			light_scale = 1.25

	var vis := Node2D.new()
	vis.name = "StarWarsBolt"
	vis.z_index = 8
	add_child(vis)
	_bolt_visual = vis

	var tail_x := -b_len * 0.68
	var tip_x := b_len * 0.32
	var mid_x := b_len * 0.08

	# 1) Soft stretched atmospheric bloom halo
	var halo := Sprite2D.new()
	halo.texture = Juice.get_glow_tex()
	halo.material = Juice.get_add_mat()
	halo.position = Vector2((tail_x + tip_x) * 0.45, 0.0)
	halo.scale = Vector2(b_len * 0.018, b_half_w * 0.068)
	halo.modulate = Color(bolt_color.r, bolt_color.g, bolt_color.b, 0.58)
	vis.add_child(halo)

	# 2) Saturated plasma envelope (classic Star Wars glowing sheath)
	var sheath := Polygon2D.new()
	sheath.material = Juice.get_add_mat()
	sheath.color = Color(bolt_color.r, bolt_color.g, bolt_color.b, 0.96)
	sheath.polygon = PackedVector2Array([
		Vector2(tail_x - 2.0, 0.0),
		Vector2(tail_x + 4.0, -b_half_w * 0.78),
		Vector2(mid_x, -b_half_w),
		Vector2(tip_x + 1.5, 0.0),
		Vector2(mid_x, b_half_w),
		Vector2(tail_x + 4.0, b_half_w * 0.78),
	])
	vis.add_child(sheath)

	# 3) Incandescent pure white-hot needle core
	var core := Polygon2D.new()
	core.material = Juice.get_add_mat()
	core.color = Color(1.0, 0.99, 0.96, 1.0)
	core.polygon = PackedVector2Array([
		Vector2(tail_x + 2.5, 0.0),
		Vector2(tail_x + 5.5, -core_half_w * 0.82),
		Vector2(mid_x + 0.5, -core_half_w),
		Vector2(tip_x + 0.4, 0.0),
		Vector2(mid_x + 0.5, core_half_w),
		Vector2(tail_x + 5.5, core_half_w * 0.82),
	])
	vis.add_child(core)

	# 4) Dynamic real-time PointLight2D illuminating tiles/walls/enemies in flight
	var pl := PointLight2D.new()
	pl.name = "BoltLight"
	pl.texture = Juice.get_glow_tex()
	pl.blend_mode = Light2D.BLEND_MODE_ADD
	pl.color = bolt_color.lerp(Color.WHITE, 0.20)
	pl.energy = light_energy
	pl.texture_scale = light_scale
	pl.position = Vector2(2.0, 0.0)
	add_child(pl)
	_bolt_light = pl

	# 5) High-speed streaking ionized wake trail
	var tr := Line2D.new()
	tr.name = "StreakTrail"
	tr.top_level = true
	tr.z_index = 7
	tr.width = b_half_w * 1.15
	tr.antialiased = true
	tr.material = Juice.get_add_mat()
	var w_curve := Curve.new()
	w_curve.add_point(Vector2(0.0, 0.05))
	w_curve.add_point(Vector2(0.7, 0.55))
	w_curve.add_point(Vector2(1.0, 1.0))
	tr.width_curve = w_curve
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.65, 1.0])
	grad.colors = PackedColorArray([
		Color(bolt_color.r, bolt_color.g, bolt_color.b, 0.0),
		Color(bolt_color.r, bolt_color.g, bolt_color.b, 0.42),
		Color(1.0, 0.98, 0.94, 0.85),
	])
	tr.gradient = grad
	add_child(tr)
	_streak_trail = tr
	_trail_pts = [global_position, global_position]


func _recolor_bolt(new_col: Color) -> void:
	bolt_color = new_col
	if is_instance_valid(_bolt_light):
		_bolt_light.color = new_col.lerp(Color.WHITE, 0.20)
	if is_instance_valid(_bolt_visual):
		for ch in _bolt_visual.get_children():
			if ch is Sprite2D:
				(ch as Sprite2D).modulate = Color(new_col.r, new_col.g, new_col.b, 0.58)
			elif ch is Polygon2D and (ch as Polygon2D).color != Color(1.0, 0.99, 0.96, 1.0):
				(ch as Polygon2D).color = Color(new_col.r, new_col.g, new_col.b, 0.96)


func _update_streak_trail() -> void:
	if not is_instance_valid(_streak_trail):
		return
	_trail_pts.append(global_position)
	var max_pts := 6 if bolt_style == "rail_lance" else 4
	while _trail_pts.size() > max_pts:
		_trail_pts.pop_front()
	_streak_trail.points = PackedVector2Array(_trail_pts)


func _physics_process(delta: float) -> void:
	if _has_hit:
		return

	_life += delta
	if _life >= max_lifetime:
		if max_lifetime < 0.7:
			var world := get_tree().current_scene
			if world:
				Juice.impact_spark(world, global_position, bolt_color)
		queue_free()
		return

	if _homing_stacks > 0:
		_steer_homing(delta)

	var vel := (Vector2.RIGHT * speed).rotated(rotation)
	var next_pos := global_position + vel * delta
	var space := get_world_2d().direct_space_state
	if space:
		# Check solid walls first so bullets never strike enemies through rock walls
		var orig_pos := global_position
		var wall_q := PhysicsRayQueryParameters2D.create(orig_pos, next_pos, 4)
		wall_q.collide_with_areas = false
		wall_q.collide_with_bodies = true
		wall_q.hit_from_inside = true
		var whit := space.intersect_ray(wall_q)
		var check_end := Vector2(whit["position"]) if not whit.is_empty() else next_pos

		var step_exclude: Array[RID] = _exclude_rids.duplicate()
		for _i in range(8):
			var area_q := PhysicsRayQueryParameters2D.create(orig_pos, check_end, 2)
			area_q.collide_with_areas = true
			area_q.collide_with_bodies = false
			area_q.hit_from_inside = true
			if not step_exclude.is_empty():
				area_q.exclude = step_exclude
			var ahit := space.intersect_ray(area_q)
			if ahit.is_empty():
				break
			var col = ahit["collider"]
			if col is HitboxComponent:
				var hb: HitboxComponent = col
				if hb.name != "PlayerHitboxComponent" and not _hit_targets.has(hb.get_instance_id()):
					global_position = ahit["position"]
					_hit_hitbox(hb)
					if _has_hit:
						return
				step_exclude.append(hb.get_rid())
			else:
				if ahit.has("rid") and ahit["rid"] is RID:
					step_exclude.append(ahit["rid"])
				elif col is CollisionObject2D:
					step_exclude.append((col as CollisionObject2D).get_rid())
				else:
					break
		if not _has_hit:
			global_position = orig_pos

		if not whit.is_empty():
			var hit_n: Vector2 = whit["normal"]
			if _bounces_left > 0:
				_bounces_left -= 1
				if GlobalScript.has_synergy("prism_rail") and not bounce_bonus_applied:
					bounce_bonus_applied = true
					attackDamage = maxi(attackDamage + 1, int(round(float(attackDamage) * 1.5)))
					_recolor_bolt(Color(0.55, 1.0, 1.0))
				var refl := vel.bounce(hit_n)
				rotation = refl.angle()
				global_position = Vector2(whit["position"]) + hit_n * 2.0
				_trail_pts = [global_position]
				var w_cur := get_tree().current_scene
				if w_cur:
					Juice.blaster_impact(w_cur, global_position, hit_n, Color(0.75, 1.0, 0.65), false, false)
					AudioManager.play_sfx("shield_deflect", 0.08, -7.0, 1.25)
				return
			global_position = whit["position"]
			_hit_wall(hit_n)
			return

	global_position = next_pos
	_update_streak_trail()


static func get_homing_profile(stacks: int, has_swarm: bool = false) -> Dictionary:
	if stacks <= 0:
		return {"turn_rate": 0.0, "max_cone_rad": 0.0, "detect_range": 0.0}
	var extra := float(stacks - 1)
	var turn_rate := minf(7.5, 0.55 + 0.65 * extra + 0.15 * extra * extra)
	var max_cone_deg := minf(155.0, 20.0 + 16.0 * extra + 2.5 * extra * extra)
	var detect_range := minf(225.0, 95.0 + 28.0 * extra)
	if has_swarm:
		turn_rate = minf(8.5, turn_rate * 1.25)
		max_cone_deg = minf(165.0, max_cone_deg + 12.0)
		detect_range = minf(245.0, detect_range + 15.0)
	return {
		"turn_rate": turn_rate,
		"max_cone_rad": deg_to_rad(max_cone_deg),
		"detect_range": detect_range,
	}


func _steer_homing(delta: float) -> void:
	if _life < 0.045:
		return
	var prof := get_homing_profile(_homing_stacks, GlobalScript.has_synergy("swarm_matrix"))
	var turn_rate: float = float(prof["turn_rate"])
	var max_cone_rad: float = float(prof["max_cone_rad"])
	var detect_range: float = float(prof["detect_range"])
	if turn_rate <= 0.0 or detect_range <= 0.0:
		return
	var space := get_world_2d().direct_space_state
	var best: Node2D = null
	var best_score := INF
	var best_diff := 0.0
	for e in get_tree().get_nodes_in_group("Enemies"):
		if not (e is Node2D) or not e.visible:
			continue
		if ("isDead" in e and e.isDead) or ("isDying" in e and e.isDying):
			continue
		var hb := e.get_node_or_null("HitboxComponent")
		if hb and _hit_targets.has(hb.get_instance_id()):
			continue
		var enemy_pos: Vector2 = (e as Node2D).global_position
		var to_e := enemy_pos - global_position
		var d := to_e.length()
		if d > detect_range or d < 1.0:
			continue
		var diff := wrapf(to_e.angle() - rotation, -PI, PI)
		if absf(diff) > max_cone_rad:
			continue
		var score := d * (1.0 + absf(diff) * 1.4)
		if score >= best_score:
			continue
		if space:
			var los_q := PhysicsRayQueryParameters2D.create(global_position, enemy_pos, 4)
			los_q.collide_with_areas = false
			los_q.collide_with_bodies = true
			if not space.intersect_ray(los_q).is_empty():
				continue
		best_score = score
		best_diff = diff
		best = e as Node2D
	if best != null:
		rotation += clampf(best_diff, -turn_rate * delta, turn_rate * delta)


func _on_area_entered(area: Area2D) -> void:
	if _has_hit:
		return
	if area is HitboxComponent and area.name != "PlayerHitboxComponent":
		if not _hit_targets.has(area.get_instance_id()):
			_hit_hitbox(area as HitboxComponent)
	elif area.get_name() == "wall":
		var vel := (Vector2.RIGHT * speed).rotated(rotation)
		var n := _estimate_wall_normal(area, vel)
		if _bounces_left > 0:
			_bounces_left -= 1
			if GlobalScript.has_synergy("prism_rail") and not bounce_bonus_applied:
				bounce_bonus_applied = true
				attackDamage = maxi(attackDamage + 1, int(round(float(attackDamage) * 1.5)))
				_recolor_bolt(Color(0.55, 1.0, 1.0))
			var refl := vel.bounce(n)
			rotation = refl.angle()
			global_position += n * 2.0
			_trail_pts = [global_position]
			var w_cur := get_tree().current_scene
			if w_cur:
				Juice.blaster_impact(w_cur, global_position, n, Color(0.75, 1.0, 0.65), false, false)
				AudioManager.play_sfx("shield_deflect", 0.08, -7.0, 1.25)
			return
		_hit_wall(n)


func _estimate_wall_normal(area: Area2D, vel: Vector2) -> Vector2:
	var best_n := Vector2.ZERO
	var best_d := INF
	for c in area.get_children():
		if c is CollisionShape2D and (c as CollisionShape2D).shape != null:
			var cs := c as CollisionShape2D
			var diff := global_position - cs.global_position
			var d := diff.length()
			if d < best_d:
				best_d = d
				if cs.shape is RectangleShape2D:
					var he := (cs.shape as RectangleShape2D).size * 0.5
					var local_d := cs.to_local(global_position)
					var pen_x := he.x - absf(local_d.x)
					var pen_y := he.y - absf(local_d.y)
					if pen_x < pen_y:
						var ln := Vector2(signf(local_d.x) if absf(local_d.x) > 0.001 else -signf(vel.x), 0.0)
						best_n = cs.global_transform.basis_xform(ln).normalized()
					else:
						var ln := Vector2(0.0, signf(local_d.y) if absf(local_d.y) > 0.001 else -signf(vel.y))
						best_n = cs.global_transform.basis_xform(ln).normalized()
				elif diff != Vector2.ZERO:
					best_n = diff.normalized()
	if best_n == Vector2.ZERO:
		if absf(vel.x) >= absf(vel.y):
			best_n = Vector2(-signf(vel.x) if vel.x != 0.0 else 1.0, 0.0)
		else:
			best_n = Vector2(0.0, -signf(vel.y) if vel.y != 0.0 else 1.0)
	return best_n


func _hit_hitbox(hitbox: HitboxComponent) -> void:
	var target_owner := hitbox.get_parent()
	if target_owner and (("isDead" in target_owner and target_owner.isDead) or ("isDying" in target_owner and target_owner.isDying)):
		_exclude_rids.append(hitbox.get_rid())
		return
	_hit_targets[hitbox.get_instance_id()] = true
	_exclude_rids.append(hitbox.get_rid())
	var attack := Attack.new()
	attack.attack_damage = int(round(float(attackDamage) * GlobalScript.get_crit_mult())) if is_crit else attackDamage
	attack.knockback_force = knockbackForce
	attack.attack_position = global_position
	attack.is_aoe = bypass_shield
	attack.is_crit = is_crit
	hitbox.damage(attack)
	_try_chain_lightning(hitbox.get_parent())
	_try_explosive_aoe(hitbox.get_parent())

	var hit_world := get_tree().current_scene
	if hit_world:
		Juice.blaster_impact(hit_world, global_position, Vector2.LEFT.rotated(rotation), bolt_color, _is_heavy_bolt, false)

	if _pierce_left > 0:
		_pierce_left -= 1
		return

	_has_hit = true
	set_deferred("monitoring", false)
	set_deferred("monitorable", false)
	_finish_impact(Vector2.LEFT.rotated(rotation), false)


func _try_chain_lightning(hit_owner: Node) -> void:
	var stacks := GlobalScript.get_relic("chain_lightning")
	if stacks <= 0 or not is_instance_valid(hit_owner):
		return
	var chance: float = minf(0.9, 0.30 + 0.15 * float(stacks - 1)) * proc_coeff
	if randf() > chance:
		return
	var origin := global_position
	var best_enemy: Node2D = null
	var best_dist := 115.0
	for e in get_tree().get_nodes_in_group("Enemies"):
		if e == hit_owner or not (e is Node2D) or not e.visible:
			continue
		if ("isDead" in e and e.isDead) or ("isDying" in e and e.isDying):
			continue
		var d := origin.distance_to((e as Node2D).global_position)
		if d < best_dist:
			best_dist = d
			best_enemy = e as Node2D
	if not best_enemy:
		return
	var hb := best_enemy.get_node_or_null("HitboxComponent") as HitboxComponent
	if hb:
		var arc_atk := Attack.new()
		arc_atk.attack_damage = 3 + stacks
		hb.damage(arc_atk)
	var world := get_tree().current_scene
	if world:
		Juice.lightning_arc(world, origin, best_enemy.global_position, Color(1.0, 0.94, 0.35))


func _try_explosive_aoe(direct_owner: Node = null) -> void:
	if _explosive_stacks <= 0:
		return
	if proc_coeff < 1.0 and randf() > proc_coeff:
		return
	var radius := 38.0 + 8.0 * float(_explosive_stacks - 1)
	var aoe_dmg := maxi(2, int(round(float(attackDamage) * (0.50 + 0.15 * float(_explosive_stacks - 1)))))
	var world := get_tree().current_scene
	if world:
		AudioManager.play_sfx("explosion", 0.08)
		Juice.ring(world, global_position, Color(1.0, 0.48, 0.16, 0.95), radius, 0.24, 2.2)
	for e in get_tree().get_nodes_in_group("Enemies"):
		if e == direct_owner or not (e is Node2D) or not e.visible:
			continue
		if ("isDead" in e and e.isDead) or ("isDying" in e and e.isDying):
			continue
		if global_position.distance_to((e as Node2D).global_position) <= radius:
			var hb := e.get_node_or_null("HitboxComponent") as HitboxComponent
			if hb:
				var aoe := Attack.new()
				aoe.attack_damage = aoe_dmg
				aoe.is_aoe = true
				hb.damage(aoe)
	for brk in get_tree().get_nodes_in_group("breakable"):
		if brk == direct_owner or not (brk is Node2D) or not is_instance_valid(brk):
			continue
		if global_position.distance_to((brk as Node2D).global_position) <= radius + 8.0:
			var bhb := brk.get_node_or_null("HitboxComponent") as HitboxComponent
			if bhb:
				var baoe := Attack.new()
				baoe.attack_damage = aoe_dmg
				baoe.is_aoe = true
				bhb.damage(baoe)

	if GlobalScript.has_synergy("storm_nova"):
		var arced := 0
		for e in get_tree().get_nodes_in_group("Enemies"):
			if arced >= 2:
				break
			if e == direct_owner or not (e is Node2D) or not e.visible:
				continue
			if ("isDead" in e and e.isDead) or ("isDying" in e and e.isDying):
				continue
			if global_position.distance_to((e as Node2D).global_position) <= 115.0:
				var ehb := e.get_node_or_null("HitboxComponent") as HitboxComponent
				if ehb:
					var latk := Attack.new()
					latk.attack_damage = 4 + GlobalScript.get_relic("chain_lightning") * 2
					latk.is_aoe = true
					ehb.damage(latk)
					arced += 1
					if world:
						Juice.lightning_arc(world, global_position, (e as Node2D).global_position, Color(0.55, 0.96, 1.0))


func _hit_wall(hit_normal: Vector2 = Vector2.ZERO) -> void:
	_has_hit = true
	set_deferred("monitoring", false)
	set_deferred("monitorable", false)
	_try_explosive_aoe(null)
	var n := hit_normal if hit_normal.length() > 0.05 else Vector2.LEFT.rotated(rotation)
	_finish_impact(n, true)


func _finish_impact(hit_normal: Vector2, play_wall_fx: bool = true) -> void:
	speed = 0.0
	if is_instance_valid(_bolt_visual):
		_bolt_visual.visible = false
	if is_instance_valid(_bolt_light):
		_bolt_light.enabled = false
	if is_instance_valid(_streak_trail):
		var tw := _streak_trail.create_tween()
		tw.tween_property(_streak_trail, "modulate:a", 0.0, 0.07)
	if play_wall_fx:
		var world := get_tree().current_scene
		if world:
			Juice.blaster_impact(world, global_position, hit_normal, bolt_color, _is_heavy_bolt, true)
			AudioManager.play_sfx("blaster_impact", 0.08, -2.5 if not _is_heavy_bolt else 0.5)
	if has_node("AnimatedSprite2D"):
		$AnimatedSprite2D.visible = false
	await get_tree().create_timer(0.10).timeout
	if is_instance_valid(self):
		queue_free()
