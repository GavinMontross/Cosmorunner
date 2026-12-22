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

var _has_hit: bool = false
var _life: float = 0.0
var _exclude_rids: Array[RID] = []
var _pierce_left: int = 0
var _bounces_left: int = 0
var _homing_stacks: int = 0
var _explosive_stacks: int = 0
var _hit_targets: Dictionary = {}


func _ready() -> void:
	set_as_top_level(true)
	if attackDamage < 0:
		attackDamage = GlobalScript.attack_damage
	_pierce_left = GlobalScript.get_relic("pierce") + bonus_pierce
	_bounces_left = GlobalScript.get_relic("ricochet")
	_homing_stacks = GlobalScript.get_relic("homing")
	_explosive_stacks = GlobalScript.get_relic("explosive")
	if not is_crit and randf() < GlobalScript.get_crit_chance():
		is_crit = true
		modulate = Color(1.0, 0.92, 0.35)
		scale *= 1.15

	var p := get_tree().get_first_node_in_group("player")
	if p:
		var phb := p.get_node_or_null("PlayerHitboxComponent") as CollisionObject2D
		if phb:
			_exclude_rids = [phb.get_rid()]


func _physics_process(delta: float) -> void:
	if _has_hit:
		return

	_life += delta
	if _life >= max_lifetime:
		queue_free()
		return

	if _homing_stacks > 0:
		_steer_homing(delta)

	var vel := (Vector2.RIGHT * speed).rotated(rotation)
	var next_pos := global_position + vel * delta
	var space := get_world_2d().direct_space_state
	if space:
		# Check solid walls first so bullets never strike enemies through rock walls
		var wall_q := PhysicsRayQueryParameters2D.create(global_position, next_pos, 4)
		wall_q.collide_with_areas = false
		wall_q.collide_with_bodies = true
		var whit := space.intersect_ray(wall_q)
		var check_end := Vector2(whit["position"]) if not whit.is_empty() else next_pos

		var area_q := PhysicsRayQueryParameters2D.create(global_position, check_end)
		area_q.collide_with_areas = true
		area_q.collide_with_bodies = false
		if not _exclude_rids.is_empty():
			area_q.exclude = _exclude_rids
		var ahit := space.intersect_ray(area_q)
		if not ahit.is_empty() and ahit["collider"] is HitboxComponent:
			var hb: HitboxComponent = ahit["collider"]
			if hb.name != "PlayerHitboxComponent" and not _hit_targets.has(hb.get_instance_id()):
				global_position = ahit["position"]
				_hit_hitbox(hb)
				if _has_hit:
					return

		if not whit.is_empty():
			if _bounces_left > 0:
				_bounces_left -= 1
				if GlobalScript.has_synergy("prism_rail") and not bounce_bonus_applied:
					bounce_bonus_applied = true
					attackDamage = maxi(attackDamage + 1, int(round(float(attackDamage) * 1.5)))
					modulate = Color(0.55, 1.0, 1.0)
				var n: Vector2 = whit["normal"]
				var refl := vel.bounce(n)
				rotation = refl.angle()
				global_position = Vector2(whit["position"]) + n * 2.0
				var w_cur := get_tree().current_scene
				if w_cur:
					Juice.impact_spark(w_cur, global_position, Color(0.75, 1.0, 0.65, 0.9))
					Juice.play_fx(w_cur, "laser_hit", global_position, {"scale": 0.35, "color": Color(0.75, 1.0, 0.65)})
				return
			global_position = whit["position"]
			_hit_wall()
			return

	global_position = next_pos


func _steer_homing(delta: float) -> void:
	var best: Node2D = null
	var best_d := 145.0
	for e in get_tree().get_nodes_in_group("Enemies"):
		if not (e is Node2D) or not e.visible:
			continue
		if "isDead" in e and e.isDead:
			continue
		var hb := e.get_node_or_null("HitboxComponent")
		if hb and _hit_targets.has(hb.get_instance_id()):
			continue
		var d := global_position.distance_to((e as Node2D).global_position)
		if d < best_d:
			best_d = d
			best = e as Node2D
	if best:
		var target_ang := (best.global_position - global_position).angle()
		var diff := wrapf(target_ang - rotation, -PI, PI)
		var turn_rate := 3.8 + 1.5 * float(_homing_stacks - 1)
		if GlobalScript.has_synergy("swarm_matrix"):
			turn_rate *= 1.35
		rotation += clampf(diff, -turn_rate * delta, turn_rate * delta)


func _on_area_entered(area: Area2D) -> void:
	if _has_hit:
		return
	if area is HitboxComponent and area.name != "PlayerHitboxComponent":
		if not _hit_targets.has(area.get_instance_id()):
			_hit_hitbox(area as HitboxComponent)
	elif area.get_name() == "wall":
		_hit_wall()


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

	if _pierce_left > 0:
		_pierce_left -= 1
		return

	_has_hit = true
	set_deferred("monitoring", false)
	_finish_impact(Color.WHITE, false)


func _try_chain_lightning(hit_owner: Node) -> void:
	var stacks := GlobalScript.get_relic("chain_lightning")
	if stacks <= 0 or not is_instance_valid(hit_owner):
		return
	if randf() > minf(0.9, 0.30 + 0.15 * float(stacks - 1)):
		return
	var origin := global_position
	var best_enemy: Node2D = null
	var best_dist := 115.0
	for e in get_tree().get_nodes_in_group("Enemies"):
		if e == hit_owner or not (e is Node2D) or not e.visible:
			continue
		if "isDead" in e and e.isDead:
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
	var radius := 38.0 + 8.0 * float(_explosive_stacks - 1)
	var aoe_dmg := maxi(2, int(round(float(attackDamage) * (0.50 + 0.15 * float(_explosive_stacks - 1)))))
	var world := get_tree().current_scene
	if world:
		AudioManager.play_sfx("explosion", 0.08)
		Juice.ring(world, global_position, Color(1.0, 0.45, 0.18, 0.9), radius, 0.24, 2.0)
		Juice.play_fx(world, "warped_charged", global_position, {"scale": 0.72, "color": Color(1.0, 0.65, 0.35)})
		Juice.splatter_burst(world, global_position, Color(1.0, 0.52, 0.18), Vector2.UP, 6, false)
	for e in get_tree().get_nodes_in_group("Enemies"):
		if e == direct_owner or not (e is Node2D) or not e.visible:
			continue
		if "isDead" in e and e.isDead:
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
			if "isDead" in e and e.isDead:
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


func _hit_wall() -> void:
	_has_hit = true
	set_deferred("monitoring", false)
	_try_explosive_aoe(null)
	_finish_impact(Color(1.0, 0.82, 0.45, 0.85))


func _finish_impact(_spark_col: Color, play_wall_fx: bool = true) -> void:
	speed = 0.0
	var trail := get_node_or_null("Trail") as Line2D
	if trail:
		trail.visible = false
	if play_wall_fx:
		var world := get_tree().current_scene
		if world:
			var imp_col := modulate.lerp(Color(0.45, 0.96, 1.0), 0.55)
			Juice.energy_burst(world, global_position, imp_col, Vector2.LEFT.rotated(rotation), 8)
			Juice.ring(world, global_position, Color(imp_col.r, imp_col.g, imp_col.b, 0.8), 10.0, 0.14, 1.2)
	if has_node("AnimatedSprite2D"):
		$AnimatedSprite2D.visible = false
	await get_tree().create_timer(0.14).timeout
	if is_instance_valid(self):
		queue_free()
