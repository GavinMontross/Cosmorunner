extends Area2D

@export var speed: float = 240.0
@export var attackDamage: int = 2
@export var knockbackForce: float = 0.0
@export var stun_time: float = 1.5
@export var max_lifetime: float = 4.0
@export var shot_style: String = "orb"

var _has_hit: bool = false
var _life: float = 0.0
var _trail_fx: CPUParticles2D
var _core_glow: Sprite2D


func _ready() -> void:
	add_to_group("EnemyBullets")
	set_as_top_level(true)
	_setup_shot_visuals()


func _setup_shot_visuals() -> void:
	var spr := get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	var is_flame := shot_style == "purple_flame" or shot_style == "green_flame"
	var core_col := Color(0.82, 0.35, 1.0, 0.95) if is_flame else Color(1.0, 0.42, 0.28, 0.95)
	var mid_col := Color(0.55, 0.16, 0.92, 0.85) if is_flame else Color(0.95, 0.22, 0.18, 0.85)

	if spr:
		spr.visible = not is_flame
		if not is_flame:
			spr.modulate = Color(1.0, 0.65, 0.45, 0.95)

	_core_glow = Sprite2D.new()
	_core_glow.texture = Juice.get_glow_tex()
	_core_glow.material = Juice.get_add_mat()
	_core_glow.modulate = core_col
	_core_glow.scale = Vector2(0.32, 0.32) if is_flame else Vector2(0.24, 0.24)
	add_child(_core_glow)

	_trail_fx = CPUParticles2D.new()
	_trail_fx.texture = Juice.get_orb_tex()
	_trail_fx.material = Juice.get_add_mat()
	_trail_fx.amount = 10 if is_flame else 6
	_trail_fx.lifetime = 0.28 if is_flame else 0.18
	_trail_fx.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	_trail_fx.emission_sphere_radius = 2.5
	_trail_fx.direction = Vector2(-1, 0)
	_trail_fx.spread = 22.0
	_trail_fx.initial_velocity_min = 8.0
	_trail_fx.initial_velocity_max = 20.0
	_trail_fx.gravity = Vector2(0, -14) if is_flame else Vector2.ZERO
	_trail_fx.scale_amount_min = 0.75
	_trail_fx.scale_amount_max = 1.25
	_trail_fx.scale_amount_curve = Juice.get_shrink_curve()
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	g.colors = PackedColorArray([Color.WHITE.lerp(core_col, 0.4), mid_col, Color(mid_col.r, mid_col.g, mid_col.b, 0.0)])
	_trail_fx.color_ramp = g
	add_child(_trail_fx)


func _physics_process(delta: float) -> void:
	if _has_hit:
		return
	_life += delta
	if _life >= max_lifetime:
		queue_free()
		return

	var vel := (Vector2.RIGHT * speed).rotated(rotation)
	var next_pos := global_position + vel * delta
	var space := get_world_2d().direct_space_state
	if space:
		var area_q := PhysicsRayQueryParameters2D.create(global_position, next_pos)
		area_q.collide_with_areas = true
		area_q.collide_with_bodies = false
		var ahit := space.intersect_ray(area_q)
		if not ahit.is_empty() and ahit["collider"] is HitboxComponent:
			var hb: HitboxComponent = ahit["collider"]
			if hb.name == "PlayerHitboxComponent":
				global_position = ahit["position"]
				_hit_player(hb)
				return

		var wall_q := PhysicsRayQueryParameters2D.create(global_position, next_pos, 4)
		wall_q.collide_with_areas = false
		wall_q.collide_with_bodies = true
		var whit := space.intersect_ray(wall_q)
		if not whit.is_empty():
			global_position = whit["position"]
			_hit_wall()
			return

	global_position = next_pos


func _on_visible_on_screen_notifier_2d_screen_exited() -> void:
	queue_free()


func _on_area_entered(body: Area2D) -> void:
	if _has_hit:
		return
	if body is HitboxComponent and body.name == "PlayerHitboxComponent":
		_hit_player(body as HitboxComponent)
	elif body.get_name() == "wall":
		_hit_wall()


func _hit_player(hitbox: HitboxComponent) -> void:
	_has_hit = true
	set_deferred("monitoring", false)
	var attack := Attack.new()
	attack.attack_damage = attackDamage
	attack.knockback_force = knockbackForce
	hitbox.damage(attack)
	var col := Color(0.78, 0.32, 1.0, 0.9) if (shot_style == "purple_flame" or shot_style == "green_flame") else Color(1.0, 0.35, 0.35, 0.9)
	_finish_impact(col)


func _hit_wall() -> void:
	_has_hit = true
	set_deferred("monitoring", false)
	var col := Color(0.68, 0.25, 0.95, 0.85) if (shot_style == "purple_flame" or shot_style == "green_flame") else Color(1.0, 0.55, 0.35, 0.8)
	_finish_impact(col)


func _finish_impact(col: Color) -> void:
	speed = 0.0
	if _trail_fx:
		_trail_fx.emitting = false
	if _core_glow:
		_core_glow.visible = false
	var world := get_tree().current_scene
	if world:
		Juice.impact_spark(world, global_position, col)
		if shot_style == "purple_flame" or shot_style == "green_flame":
			Juice.splatter_burst(world, global_position, Color(0.72, 0.25, 0.98), Vector2.UP, 7, false)
		else:
			Juice.play_fx(world, "enemy_hit", global_position, {"scale": 0.45})
	if has_node("AnimatedSprite2D"):
		$AnimatedSprite2D.frame = 0
		$AnimatedSprite2D.play("collision")
	await get_tree().create_timer(0.2).timeout
	if is_instance_valid(self):
		queue_free()
