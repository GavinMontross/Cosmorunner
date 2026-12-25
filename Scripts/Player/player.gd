extends CharacterBody2D
## Astronaut player controller: crisp acceleration, variable jump, coyote time,
## jetpack multi-jump, uninterrupted dash, deterministic animation state machine,
## thruster VFX, and GTA-style ragdoll death sequence.

const ACCELERATION: float = 1150.0
const DECELERATION: float = 2100.0
const GRAVITY: float = 980.0
const MAX_SPEED: float = 195.0
const JUMP_VELOCITY: float = -305.0
const WALL_JUMP_PUSH: float = 148.0
const WALL_SLIDE_FRICTION: float = 95.0
const MAX_WALL_JUMPS_PER_AIR: int = 2

var dashSpeed: float = 520.0
var dashCooldown: float = 0.75
var dashDuration: float = 0.22

var isDashing: bool = false
var canDash: bool = true
var is_wall_sliding: bool = false
var isJumping: bool = false
var isDoubleJump: bool = false
var isFalling: bool = false
var mouseRight: bool = true

var _air_jumps_left: int = 1
var _wall_jumps_left: int = MAX_WALL_JUMPS_PER_AIR
var _last_wall_normal_x: float = 0.0
var _wall_jump_lock_timer: float = 0.0
var _wall_slide_time: float = 0.0
var _drop_in_active: bool = false
var _dash_img_timer: float = 0.0
var _hurt_invuln_timer: float = 0.0
var _spawn_grace_timer: float = 1.0
var _hurt_pose_timer: float = 0.0
var _wall_dust_timer: float = 0.0
var _was_in_air: bool = false
var _last_air_vy: float = 0.0
var _is_dead: bool = false
var _coyote_timer: float = 0.0
var _jump_buffer_timer: float = 0.0
var _base_sprite_scale: Vector2 = Vector2.ONE
var _rest_suit_color: Color = Color.WHITE
var _trail_color: Color = Color(0.35, 0.94, 1.0)
const PARRY_WINDOW := 0.24
const PARRY_COOLDOWN := 0.58
const PARRY_BULLET_SCN := preload("res://Scenes/PlayerStuff/bullet.tscn")

var _current_anim: String = ""
var _last_step_frame: int = -1
var _parry_active_timer: float = 0.0
var _parry_cd: float = 0.0
var _parry_invuln: float = 0.0
var _parry_heal_cd: float = 0.0
var _parry_aim_dir: Vector2 = Vector2.RIGHT
var _parry_arc: Line2D
var _parry_glow: Sprite2D
var _relic_anim_t: float = 0.0
var _tesla_arc: Line2D
var _soul_orbs: Array[Node2D] = []
var _parry_gauntlet: Polygon2D
var _radar_led: Polygon2D
var _speed_spark_t: float = 0.0
var _drones: Array[Node2D] = []
var _drone_fire_t: float = 0.0
var _drone_shot_idx: int = 0
var _overhead_hud: Node2D
var _dash_ratio_vis: float = 1.0
var _parry_ratio_vis: float = 1.0
var _dash_hud_alpha: float = 0.0
var _dash_ready_flash: float = 0.0
var _parry_hud_alpha: float = 0.0
var _parry_ready_flash: float = 0.0

var dashDurationTimer := Timer.new()
var cooldownTimer := Timer.new()
var _jetpack_fx: CPUParticles2D
var _wall_slide_fx: CPUParticles2D
var _dash_grad: Gradient
var _jump_grad: Gradient

signal dashingSignal

@onready var marker: Marker2D = get_node("weapon/muzzle")
@export var health_component: HealthComponent
@onready var global_script = get_node("/root/GlobalScript")


func _ready() -> void:
	dashDurationTimer.one_shot = true
	cooldownTimer.one_shot = true
	add_child(dashDurationTimer)
	add_child(cooldownTimer)
	dashDurationTimer.timeout.connect(_on_dashDurationTimer_timeout)
	cooldownTimer.timeout.connect(_on_cooldownTimer_timeout)

	_base_sprite_scale = $Sprite.scale
	floor_snap_length = 4.0
	_setup_jetpack_particles()
	_setup_wall_slide_particles()
	_setup_overhead_hud()
	_apply_cosmetic()
	if not GlobalScript.cosmetic_changed.is_connected(_on_cosmetic_changed):
		GlobalScript.cosmetic_changed.connect(_on_cosmetic_changed)
	_rebuild_relic_visuals()
	if not GlobalScript.relics_changed.is_connected(_on_relics_changed):
		GlobalScript.relics_changed.connect(_on_relics_changed)
	if has_node("AnimationPlayer"):
		$AnimationPlayer.play("idle")
		_current_anim = "idle"
	if Randomizer.pending_drop_in:
		Randomizer.pending_drop_in = false
		_drop_in_active = true
		_spawn_grace_timer = 1.7
		call_deferred("_start_orbital_drop_in")


func _start_orbital_drop_in() -> void:
	if not is_inside_tree():
		_drop_in_active = false
		return
	var target_pos := global_position
	var world := get_tree().current_scene
	if not world:
		_drop_in_active = false
		return

	# Wait briefly while shutters open so the player watches the actual drop-in
	var start_pos := target_pos + Vector2(0.0, -148.0)
	global_position = start_pos
	velocity = Vector2.ZERO
	if has_node("weapon"):
		$weapon.visible = false
	_play_anim("fall")

	# Glowing vertical orbital insertion beam + moving thruster light
	var beam := Polygon2D.new()
	beam.top_level = true
	beam.z_index = 6
	beam.material = Juice.get_add_mat()
	beam.color = Color(0.35, 0.92, 1.0, 0.42)
	beam.polygon = PackedVector2Array([
		Vector2(-10.0, -180.0), Vector2(10.0, -180.0),
		Vector2(6.0, 10.0), Vector2(-6.0, 10.0),
	])
	beam.global_position = target_pos
	world.add_child(beam)

	var core_beam := Polygon2D.new()
	core_beam.material = Juice.get_add_mat()
	core_beam.color = Color(1.0, 0.96, 0.85, 0.80)
	core_beam.polygon = PackedVector2Array([
		Vector2(-2.5, -180.0), Vector2(2.5, -180.0),
		Vector2(2.0, 10.0), Vector2(-2.0, 10.0),
	])
	beam.add_child(core_beam)

	var drop_light := PointLight2D.new()
	drop_light.color = Color(0.45, 0.96, 1.0)
	drop_light.energy = 1.55
	drop_light.texture = Juice.get_glow_tex()
	drop_light.texture_scale = 1.6
	drop_light.blend_mode = Light2D.BLEND_MODE_ADD
	add_child(drop_light)

	if _jetpack_fx:
		_jetpack_fx.color_ramp = _dash_grad
		_jetpack_fx.emitting = true

	var dtw := create_tween()
	dtw.set_ignore_time_scale(true)
	dtw.tween_interval(0.16)
	dtw.tween_property(self, "global_position", target_pos, 0.34).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	await dtw.finished

	if not is_instance_valid(self) or not is_inside_tree():
		if is_instance_valid(beam):
			beam.queue_free()
		return

	# Touchdown impact slam!
	global_position = target_pos
	velocity = Vector2.ZERO
	_drop_in_active = false
	if _jetpack_fx:
		_jetpack_fx.emitting = false
	if has_node("weapon"):
		$weapon.visible = true

	AudioManager.play_sfx("drop_impact", 0.03)
	Juice.shake(0.48)
	Juice.zoom_punch(0.055)
	Juice.squash($Sprite, _base_sprite_scale, 0.32, 0.22)
	Juice.flash($Sprite, Color(0.75, 0.98, 1.0, 1.0), 0.16)

	var w_now := get_tree().current_scene
	if w_now:
		Juice.ring(w_now, target_pos + Vector2(0, 8), Color(0.42, 0.96, 1.0, 0.95), 44.0, 0.32, 2.4)
		Juice.ring(w_now, target_pos + Vector2(0, 8), Color(1.0, 0.72, 0.28, 0.85), 28.0, 0.24, 1.8)
		Juice.dust_puff(w_now, target_pos + Vector2(-4, 9), Color(0.85, 0.90, 0.95, 0.88), Vector2(-1.0, -0.25), 6)
		Juice.dust_puff(w_now, target_pos + Vector2(4, 9), Color(0.85, 0.90, 0.95, 0.88), Vector2(1.0, -0.25), 6)
		Juice.energy_burst(w_now, target_pos + Vector2(0, 6), Color(0.45, 0.96, 1.0, 0.95), Vector2.UP, 10)

	if is_instance_valid(beam):
		var btw := beam.create_tween().set_parallel(true)
		btw.tween_property(beam, "scale:x", 2.4, 0.22).set_ease(Tween.EASE_OUT)
		btw.tween_property(beam, "modulate:a", 0.0, 0.22)
		btw.chain().tween_callback(beam.queue_free)
	if is_instance_valid(drop_light):
		var ltw := drop_light.create_tween()
		ltw.tween_property(drop_light, "energy", 0.0, 0.28)
		ltw.tween_callback(drop_light.queue_free)


func _exit_tree() -> void:
	if GlobalScript.cosmetic_changed.is_connected(_on_cosmetic_changed):
		GlobalScript.cosmetic_changed.disconnect(_on_cosmetic_changed)
	if GlobalScript.relics_changed.is_connected(_on_relics_changed):
		GlobalScript.relics_changed.disconnect(_on_relics_changed)


func _on_relics_changed(_relics: Dictionary) -> void:
	_rebuild_relic_visuals()


func _make_poly_gear(pts: PackedVector2Array, col: Color, z: int = 1) -> Polygon2D:
	var p := Polygon2D.new()
	p.polygon = pts
	p.color = col
	p.z_index = z
	return p


func _rebuild_relic_visuals() -> void:
	var rv := get_node_or_null("Sprite/RelicVisuals") as Node2D
	var wv := get_node_or_null("weapon/WeaponRelicVisuals") as Node2D
	if rv:
		for c in rv.get_children():
			rv.remove_child(c)
			c.queue_free()
	if wv:
		for c in wv.get_children():
			wv.remove_child(c)
			c.queue_free()
	_tesla_arc = null
	_soul_orbs.clear()
	_parry_gauntlet = null
	_radar_led = null
	for d in _drones:
		if is_instance_valid(d):
			d.queue_free()
	_drones.clear()

	# 1. Overclock Core (fire_rate): glowing cyan cooling vents on backpack
	var fr_cnt := GlobalScript.get_relic("fire_rate")
	if rv and fr_cnt > 0:
		rv.add_child(_make_poly_gear(PackedVector2Array([Vector2(-7, -3), Vector2(-4, -3), Vector2(-4, 2), Vector2(-7, 2)]), Color(0.18, 0.24, 0.36), 1))
		rv.add_child(_make_poly_gear(PackedVector2Array([Vector2(-8, -2), Vector2(-6, -2), Vector2(-6, -1), Vector2(-8, -1)]), Color(0.35, 0.96, 1.0), 2))
		rv.add_child(_make_poly_gear(PackedVector2Array([Vector2(-8, 0), Vector2(-6, 0), Vector2(-6, 1), Vector2(-8, 1)]), Color(0.35, 0.96, 1.0), 2))
		if fr_cnt >= 2:
			rv.add_child(_make_poly_gear(PackedVector2Array([Vector2(-9, -4), Vector2(-6, -4), Vector2(-6, -3), Vector2(-9, -3)]), Color(0.75, 1.0, 1.0), 2))

	# 2. Hollow-Point (damage): heavy crimson-tipped barrel extender on weapon
	var dmg_cnt := GlobalScript.get_relic("damage")
	if wv and dmg_cnt > 0:
		wv.add_child(_make_poly_gear(PackedVector2Array([Vector2(14, -2), Vector2(19, -2), Vector2(19, 2), Vector2(14, 2)]), Color(0.28, 0.30, 0.36), 1))
		wv.add_child(_make_poly_gear(PackedVector2Array([Vector2(17, -2), Vector2(20, -1.5), Vector2(20, 1.5), Vector2(17, 2)]), Color(1.0, 0.32, 0.32), 2))
		if dmg_cnt >= 2:
			wv.add_child(_make_poly_gear(PackedVector2Array([Vector2(19, -1), Vector2(22, 0), Vector2(19, 1)]), Color(1.0, 0.65, 0.35), 2))

	# 3. Turbo Boots (speed): neon-green/orange rocket thrusters on boots
	var spd_cnt := GlobalScript.get_relic("speed")
	if rv and spd_cnt > 0:
		rv.add_child(_make_poly_gear(PackedVector2Array([Vector2(-4, 9), Vector2(-1, 9), Vector2(-2, 12), Vector2(-5, 12)]), Color(0.28, 0.96, 0.48), 2))
		rv.add_child(_make_poly_gear(PackedVector2Array([Vector2(1, 9), Vector2(4, 9), Vector2(3, 12), Vector2(0, 12)]), Color(1.0, 0.56, 0.22), 2))

	# 4. Hopoo Thruster (jumps): twin angled mini-wings on upper backpack
	var jmp_cnt := GlobalScript.get_relic("jumps")
	if rv and jmp_cnt > 0:
		var w_len := 10.0 if jmp_cnt >= 2 else 7.0
		rv.add_child(_make_poly_gear(PackedVector2Array([Vector2(-4, -4), Vector2(-4 - w_len, -8), Vector2(-4 - w_len * 0.7, -3)]), Color(0.55, 0.88, 1.0, 0.92), 1))
		rv.add_child(_make_poly_gear(PackedVector2Array([Vector2(-5, -2), Vector2(-5 - w_len * 0.75, -5), Vector2(-5 - w_len * 0.5, -1)]), Color(0.92, 0.98, 1.0, 0.95), 2))

	# 5. Tesla Coil (chain_lightning): copper/gold spire antenna on top of helmet + crackling arc
	var tes_cnt := GlobalScript.get_relic("chain_lightning")
	if rv and tes_cnt > 0:
		rv.add_child(_make_poly_gear(PackedVector2Array([Vector2(-1, -11), Vector2(1, -11), Vector2(1, -15), Vector2(-1, -15)]), Color(0.86, 0.52, 0.24), 2))
		rv.add_child(_make_poly_gear(PackedVector2Array([Vector2(-3, -15), Vector2(3, -15), Vector2(2, -16), Vector2(-2, -16)]), Color(1.0, 0.92, 0.32), 2))
		if tes_cnt >= 2:
			rv.add_child(_make_poly_gear(PackedVector2Array([Vector2(-2, -13), Vector2(2, -13), Vector2(2, -14), Vector2(-2, -14)]), Color(1.0, 0.92, 0.32), 2))
		var arc := Line2D.new()
		arc.width = 1.2
		arc.default_color = Color(1.0, 0.96, 0.38, 0.95)
		arc.z_index = 3
		rv.add_child(arc)
		_tesla_arc = arc

	# 6. Soul Leech (lifesteal): floating magenta/crimson vampire crystal shard(s)
	var ls_cnt := GlobalScript.get_relic("lifesteal")
	if rv and ls_cnt > 0:
		var orbs := 2 if ls_cnt >= 2 else 1
		for _o in range(orbs):
			var orb := Node2D.new()
			orb.z_index = 2
			orb.add_child(_make_poly_gear(PackedVector2Array([Vector2(0, -3), Vector2(2, 0), Vector2(0, 3), Vector2(-2, 0)]), Color(1.0, 0.28, 0.72, 0.95), 2))
			rv.add_child(orb)
			_soul_orbs.append(orb)

	# 7. Prism Splitter (spread_shot): tri-prism crystal mounted over blaster barrel
	var spr_cnt := GlobalScript.get_relic("spread_shot")
	if wv and spr_cnt > 0:
		wv.add_child(_make_poly_gear(PackedVector2Array([Vector2(8, -2), Vector2(11, -5), Vector2(14, -2)]), Color(0.95, 0.55, 1.0, 0.95), 2))
		if spr_cnt >= 2:
			wv.add_child(_make_poly_gear(PackedVector2Array([Vector2(9, -3), Vector2(11, -7), Vector2(13, -3)]), Color(1.0, 0.85, 1.0, 0.95), 3))

	# 8. Railgun Core (pierce): twin magnetic accelerator rails along top/bottom of blaster
	if wv and GlobalScript.get_relic("pierce") > 0:
		wv.add_child(_make_poly_gear(PackedVector2Array([Vector2(6, -3), Vector2(18, -3), Vector2(18, -2), Vector2(6, -2)]), Color(0.45, 0.88, 1.0, 0.95), 2))
		wv.add_child(_make_poly_gear(PackedVector2Array([Vector2(6, 2), Vector2(18, 2), Vector2(18, 3), Vector2(6, 3)]), Color(0.45, 0.88, 1.0, 0.95), 2))

	# 9. Mirror Lens (ricochet): reflective lime-green optic lens clipped onto helmet visor
	if rv and GlobalScript.get_relic("ricochet") > 0:
		rv.add_child(_make_poly_gear(PackedVector2Array([Vector2(2, -9), Vector2(6, -9), Vector2(6, -6), Vector2(3, -6)]), Color(0.62, 1.0, 0.45, 0.92), 3))

	# 10. Seeker Chip (homing): blinking amber radar dish on shoulder
	if rv and GlobalScript.get_relic("homing") > 0:
		rv.add_child(_make_poly_gear(PackedVector2Array([Vector2(-5, -5), Vector2(-2, -7), Vector2(-1, -4)]), Color(0.42, 0.48, 0.58), 2))
		var led := _make_poly_gear(PackedVector2Array([Vector2(-3, -8), Vector2(-1, -8), Vector2(-1, -6), Vector2(-3, -6)]), Color(1.0, 0.65, 0.25), 3)
		rv.add_child(led)
		_radar_led = led

	# 11. Nova Rounds (explosive): orange-red heavy ordnance drum magazine beneath blaster
	if wv and GlobalScript.get_relic("explosive") > 0:
		wv.add_child(_make_poly_gear(PackedVector2Array([Vector2(6, 2), Vector2(11, 2), Vector2(11, 6), Vector2(6, 6)]), Color(0.88, 0.28, 0.18), 2))
		wv.add_child(_make_poly_gear(PackedVector2Array([Vector2(7, 3), Vector2(10, 3), Vector2(10, 5), Vector2(7, 5)]), Color(1.0, 0.72, 0.22), 3))

	# 12. Ion Thrusters (dash_nova): glowing cyan ring-emitter band around suit waist
	if rv and GlobalScript.get_relic("dash_nova") > 0:
		rv.add_child(_make_poly_gear(PackedVector2Array([Vector2(-4, 2), Vector2(4, 2), Vector2(4, 3.5), Vector2(-4, 3.5)]), Color(0.32, 0.96, 1.0, 0.95), 2))

	# 13. Kinetic Capacitor (kinetic_capacitor): gold-cyan wrist/gauntlet emitter
	if rv and GlobalScript.get_relic("kinetic_capacitor") > 0:
		var g := _make_poly_gear(PackedVector2Array([Vector2(2, 0), Vector2(5, 0), Vector2(5, 3), Vector2(2, 3)]), Color(0.35, 0.92, 1.0, 0.95), 3)
		rv.add_child(g)
		_parry_gauntlet = g

	# 14. Deadeye Visor (crit_visor): bright gold targeting lens over visor
	if rv and GlobalScript.get_relic("crit_visor") > 0:
		rv.add_child(_make_poly_gear(PackedVector2Array([Vector2(1, -10), Vector2(6, -10), Vector2(6, -7), Vector2(1, -7)]), Color(1.0, 0.86, 0.22, 0.95), 4))

	# 15. Bloodlust Core (vamp_frenzy): glowing crimson energy pack on spine
	if rv and GlobalScript.get_relic("vamp_frenzy") > 0:
		rv.add_child(_make_poly_gear(PackedVector2Array([Vector2(-6, -4), Vector2(-3, -4), Vector2(-3, 2), Vector2(-6, 2)]), Color(1.0, 0.22, 0.38, 0.95), 2))

	# 16. Sentinel Drone (orbital_drones): autonomous wingman drone(s) orbiting player
	var drone_cnt := mini(2, GlobalScript.get_relic("orbital_drones"))
	if drone_cnt > 0:
		for _di in range(drone_cnt):
			var dr := Node2D.new()
			dr.z_index = 5
			dr.add_child(_make_poly_gear(PackedVector2Array([Vector2(-4, -2), Vector2(0, -4), Vector2(4, -2), Vector2(4, 2), Vector2(0, 3), Vector2(-4, 2)]), Color(0.24, 0.32, 0.44), 1))
			dr.add_child(_make_poly_gear(PackedVector2Array([Vector2(-1.5, -1.5), Vector2(1.5, -1.5), Vector2(1.5, 1.5), Vector2(-1.5, 1.5)]), Color(0.45, 1.0, 0.92), 2))
			add_child(dr)
			_drones.append(dr)


func _update_relic_visual_animations(delta: float) -> void:
	_relic_anim_t += delta
	if is_instance_valid(_tesla_arc):
		_tesla_arc.points = PackedVector2Array([
			Vector2(-2.5, -16),
			Vector2(randf_range(-1.5, 1.5), randf_range(-18.5, -15.5)),
			Vector2(2.5, -16),
		])
	for i in _soul_orbs.size():
		var orb := _soul_orbs[i]
		if is_instance_valid(orb):
			var ang := _relic_anim_t * 2.8 + float(i) * PI
			orb.position = Vector2(-9.0 + cos(ang) * 3.5, -5.0 + sin(ang * 1.4) * 3.0)
	if is_instance_valid(_radar_led):
		_radar_led.visible = int(_relic_anim_t * 4.0) % 2 == 0
	if GlobalScript.get_relic("speed") > 0 and is_on_floor() and absf(velocity.x) > 40.0:
		_speed_spark_t -= delta
		if _speed_spark_t <= 0.0:
			_speed_spark_t = 0.09
			var world := get_tree().current_scene
			if world:
				Juice.dust_puff(world, global_position + Vector2(0, 8), Color(0.35, 1.0, 0.55, 0.65), Vector2(-signf(velocity.x), -0.3), 1)
	_update_orbital_drones(delta)


func _update_orbital_drones(delta: float) -> void:
	if _drones.is_empty():
		return
	for i in _drones.size():
		var dr := _drones[i]
		if is_instance_valid(dr):
			var ang := _relic_anim_t * 2.4 + float(i) * PI
			dr.position = Vector2(cos(ang) * 18.0, -14.0 + sin(ang * 1.5) * 4.5)
	if _is_dead or GlobalScript.modal_ui_open or SceneTransition.is_transitioning:
		return
	var stacks := GlobalScript.get_relic("orbital_drones")
	if stacks <= 0:
		return
	_drone_fire_t -= delta
	if _drone_fire_t > 0.0:
		return
	_drone_fire_t = maxf(0.38, 0.90 / float(stacks))

	var best: Node2D = null
	var best_d := 190.0
	for e in get_tree().get_nodes_in_group("Enemies"):
		if not is_instance_valid(e) or not (e is Node2D) or not e.visible:
			continue
		if ("isDead" in e and e.isDead) or ("isDying" in e and e.isDying):
			continue
		var d := global_position.distance_to((e as Node2D).global_position)
		if d < best_d:
			best_d = d
			best = e as Node2D
	if not best:
		return
	var world := get_tree().current_scene
	if world and PARRY_BULLET_SCN:
		var valid_drones: Array[Node2D] = []
		for dr in _drones:
			if is_instance_valid(dr):
				valid_drones.append(dr)
		var origin := global_position + Vector2(0, -14)
		if not valid_drones.is_empty():
			origin = valid_drones[_drone_shot_idx % valid_drones.size()].global_position
			_drone_shot_idx = (_drone_shot_idx + 1) % valid_drones.size()
		var b := PARRY_BULLET_SCN.instantiate() as Node2D
		b.global_position = origin
		b.rotation = (best.global_position - origin).angle()
		b.set("speed", 460.0)
		b.set("attackDamage", maxi(2, int(round(float(GlobalScript.attack_damage) * 0.60))))
		b.set("bolt_style", "drone")
		b.set("bolt_color", Color(0.45, 1.0, 0.92))
		world.add_child(b)
		AudioManager.play_sfx("gun_smg", 0.08, -7.0, 1.25)


func _on_cosmetic_changed(_id: String) -> void:
	_apply_cosmetic()


func _apply_cosmetic() -> void:
	var cdef: Dictionary = GlobalScript.COSMETIC_DEFS.get(GlobalScript.equipped_cosmetic, GlobalScript.COSMETIC_DEFS["eva_standard"])
	_rest_suit_color = Color.WHITE
	if has_node("Sprite"):
		var sheet_path: String = str(cdef.get("sheet", ""))
		if sheet_path != "" and ResourceLoader.exists(sheet_path):
			$Sprite.texture = load(sheet_path)
		if not isDashing:
			$Sprite.modulate = _rest_suit_color
	if has_node("weapon") and $weapon.has_method("refresh_visuals"):
		$weapon.refresh_visuals(false)
	var tcol: Color = cdef["trail"]
	_trail_color = tcol
	if _dash_grad:
		_dash_grad.colors = PackedColorArray([
			Color(1.0, 1.0, 1.0, 1.0),
			Color(tcol.r, tcol.g, tcol.b, 0.95),
			Color(tcol.r * 0.5, tcol.g * 0.5, tcol.b * 0.85, 0.6),
			Color(tcol.r * 0.25, tcol.g * 0.25, tcol.b * 0.5, 0.0),
		])
	if _jump_grad:
		_jump_grad.colors = PackedColorArray([
			Color(1.0, 1.0, 1.0, 1.0),
			Color(tcol.r, tcol.g, tcol.b, 0.92),
			Color(tcol.r * 0.6, tcol.g * 0.6, tcol.b * 0.7, 0.5),
			Color(tcol.r * 0.3, tcol.g * 0.3, tcol.b * 0.4, 0.0),
		])


func _setup_jetpack_particles() -> void:
	_dash_grad = Gradient.new()
	_dash_grad.offsets = PackedFloat32Array([0.0, 0.35, 0.75, 1.0])
	_dash_grad.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 1.0),
		Color(0.35, 0.94, 1.0, 0.95),
		Color(0.15, 0.45, 0.95, 0.6),
		Color(0.1, 0.25, 0.65, 0.0),
	])

	_jump_grad = Gradient.new()
	_jump_grad.offsets = PackedFloat32Array([0.0, 0.35, 0.75, 1.0])
	_jump_grad.colors = PackedColorArray([
		Color(1.0, 0.98, 0.85, 1.0),
		Color(1.0, 0.72, 0.22, 0.95),
		Color(0.95, 0.34, 0.12, 0.6),
		Color(0.6, 0.15, 0.05, 0.0),
	])

	_jetpack_fx = CPUParticles2D.new()
	_jetpack_fx.texture = Juice.get_orb_tex()
	_jetpack_fx.material = Juice.get_add_mat()
	_jetpack_fx.emitting = false
	_jetpack_fx.amount = 24
	_jetpack_fx.lifetime = 0.28
	_jetpack_fx.direction = Vector2(0, 1)
	_jetpack_fx.spread = 26.0
	_jetpack_fx.initial_velocity_min = 45.0
	_jetpack_fx.initial_velocity_max = 100.0
	_jetpack_fx.gravity = Vector2(0, 25)
	_jetpack_fx.damping_min = 45.0
	_jetpack_fx.damping_max = 85.0
	_jetpack_fx.scale_amount_curve = Juice.get_shrink_curve()
	_jetpack_fx.color_ramp = _jump_grad
	_jetpack_fx.z_index = -1
	add_child(_jetpack_fx)


func _setup_wall_slide_particles() -> void:
	_wall_slide_fx = CPUParticles2D.new()
	_wall_slide_fx.texture = Juice.get_dust_tex()
	_wall_slide_fx.emitting = false
	_wall_slide_fx.amount = 18
	_wall_slide_fx.lifetime = 0.42
	_wall_slide_fx.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_wall_slide_fx.emission_rect_extents = Vector2(2.0, 6.0)
	_wall_slide_fx.direction = Vector2(-1.0, -0.8)
	_wall_slide_fx.spread = 32.0
	_wall_slide_fx.initial_velocity_min = 24.0
	_wall_slide_fx.initial_velocity_max = 54.0
	_wall_slide_fx.gravity = Vector2(0, 28)
	_wall_slide_fx.damping_min = 45.0
	_wall_slide_fx.damping_max = 85.0
	_wall_slide_fx.scale_amount_min = 1.2
	_wall_slide_fx.scale_amount_max = 2.2
	_wall_slide_fx.scale_amount_curve = Juice.get_shrink_curve()
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	g.colors = PackedColorArray([Color(0.88, 0.93, 1.0, 0.85), Color(0.75, 0.84, 0.94, 0.5), Color(0.75, 0.84, 0.94, 0.0)])
	_wall_slide_fx.color_ramp = g
	_wall_slide_fx.z_index = 2
	add_child(_wall_slide_fx)


func _setup_overhead_hud() -> void:
	_overhead_hud = Node2D.new()
	_overhead_hud.name = "OverheadCooldownHUD"
	_overhead_hud.position = Vector2(0, -19)
	_overhead_hud.z_index = 25
	_overhead_hud.draw.connect(_draw_overhead_hud)
	add_child(_overhead_hud)


func _draw_overhead_hud() -> void:
	if _dash_hud_alpha > 0.01:
		var a := _dash_hud_alpha
		var track_col := Color(0.02, 0.04, 0.09, 0.85 * a)
		var border_col := Color(0.28, 0.72, 0.90, 0.55 * a)
		_overhead_hud.draw_rect(Rect2(-9.5, -2.0, 19.0, 4.0), track_col, true)
		_overhead_hud.draw_line(Vector2(-10.5, -2.0), Vector2(-10.5, 2.0), border_col, 1.0)
		_overhead_hud.draw_line(Vector2(10.5, -2.0), Vector2(10.5, 2.0), border_col, 1.0)
		var fill_w := clampf(_dash_ratio_vis, 0.0, 1.0) * 18.0
		if fill_w > 0.1:
			var flash_t := clampf(_dash_ready_flash / 0.30, 0.0, 1.0)
			var base_fill := Color(0.28, 0.94, 1.0, a)
			var fill_col := base_fill.lerp(Color(1.0, 1.0, 1.0, a), flash_t)
			_overhead_hud.draw_rect(Rect2(-9.0, -1.25, fill_w, 2.5), fill_col, true)
			if _dash_ratio_vis < 0.999:
				var tip_x := -9.0 + fill_w
				_overhead_hud.draw_rect(Rect2(tip_x - 1.5, -1.25, 1.5, 2.5), Color(0.92, 1.0, 1.0, a), true)

	if _parry_hud_alpha > 0.01:
		var pa := _parry_hud_alpha
		_overhead_hud.draw_rect(Rect2(-6.5, 3.0, 13.0, 2.5), Color(0.02, 0.04, 0.09, 0.80 * pa), true)
		var pfill_w := clampf(_parry_ratio_vis, 0.0, 1.0) * 12.0
		if pfill_w > 0.1:
			var pflash := clampf(_parry_ready_flash / 0.25, 0.0, 1.0)
			var pcol := Color(1.0, 0.86, 0.26, pa).lerp(Color(1.0, 1.0, 1.0, pa), pflash)
			_overhead_hud.draw_rect(Rect2(-6.0, 3.5, pfill_w, 1.5), pcol, true)


func _on_health_component_take_damage() -> void:
	if _is_dead:
		return
	global_script.set_player_health(health_component.health)
	_hurt_invuln_timer = maxf(_hurt_invuln_timer, 0.85)
	_hurt_pose_timer = 0.18
	var col := $PlayerHitboxComponent/CollisionShape2D
	if is_instance_valid(col):
		col.set_deferred("disabled", true)
	Juice.shake(0.28)
	Juice.zoom_punch(0.025)
	if health_component and health_component.health > 0.0:
		Juice.hitstop(0.045)
	Juice.pop($Sprite, 1.22, 0.18)


func _trigger_parry() -> void:
	_parry_active_timer = PARRY_WINDOW
	_parry_cd = PARRY_COOLDOWN * GlobalScript.get_cooldown_mult()
	GlobalScript.set_parry_ratio(0.0)
	_parry_aim_dir = (get_global_mouse_position() - global_position).normalized()
	if _parry_aim_dir == Vector2.ZERO:
		_parry_aim_dir = Vector2.RIGHT if mouseRight else Vector2.LEFT
	AudioManager.play_sfx("ui_hover", 0.06)
	_spawn_parry_visuals()


func _spawn_parry_visuals() -> void:
	_clear_parry_visuals()
	var base_ang := _parry_aim_dir.angle()
	var arc := Line2D.new()
	arc.width = 3.2
	arc.default_color = Color(0.42, 0.96, 1.0, 0.95)
	arc.z_index = 10
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	grad.colors = PackedColorArray([Color(0.35, 0.95, 1.0, 0.25), Color(1.0, 0.92, 0.42, 1.0), Color(0.35, 0.95, 1.0, 0.25)])
	arc.gradient = grad
	var pts := PackedVector2Array()
	for i in range(13):
		var a := base_ang + lerpf(-1.15, 1.15, float(i) / 12.0)
		pts.append(Vector2.RIGHT.rotated(a) * 18.0)
	arc.points = pts
	add_child(arc)
	_parry_arc = arc

	var glow := Sprite2D.new()
	glow.texture = Juice.get_glow_tex()
	glow.material = Juice.get_add_mat()
	glow.modulate = Color(0.55, 0.96, 1.0, 0.55)
	glow.scale = Vector2(0.36, 0.36)
	glow.position = _parry_aim_dir * 13.0
	glow.z_index = 9
	add_child(glow)
	_parry_glow = glow


func _clear_parry_visuals() -> void:
	if is_instance_valid(_parry_arc):
		_parry_arc.queue_free()
	_parry_arc = null
	if is_instance_valid(_parry_glow):
		_parry_glow.queue_free()
	_parry_glow = null


func parry_reflect_bullet(bn: Node2D, call_success: bool = true) -> bool:
	if not is_instance_valid(bn) or bool(bn.get("_has_hit")):
		return false
	bn.set("_has_hit", true)
	bn.remove_from_group("EnemyBullets")
	var world := get_tree().current_scene
	var aim_to := (get_global_mouse_position() - bn.global_position).normalized()
	if aim_to == Vector2.ZERO:
		aim_to = _parry_aim_dir
	if world and PARRY_BULLET_SCN:
		var rb := PARRY_BULLET_SCN.instantiate() as Node2D
		rb.global_position = bn.global_position
		rb.rotation = aim_to.angle()
		var spd_val = bn.get("speed")
		rb.set("speed", maxf(float(spd_val if spd_val != null else 180.0) * 2.2, 420.0))
		rb.set("attackDamage", maxi(8, GlobalScript.attack_damage * 2))
		rb.set("bypass_shield", true)
		rb.set("bonus_pierce", 1)
		rb.set("bolt_style", "parry")
		rb.set("bolt_color", Color(1.0, 0.90, 0.32))
		world.add_child(rb)
	var hit_pos := bn.global_position
	bn.queue_free()
	if call_success:
		_on_parry_success(hit_pos)
	return true


func _check_parry_projectiles() -> void:
	var arc_center := global_position + _parry_aim_dir * 14.0
	var reflected_any := false
	var first_hit_pos := global_position
	for b in get_tree().get_nodes_in_group("EnemyBullets"):
		if not is_instance_valid(b) or not (b is Node2D):
			continue
		if bool(b.get("_has_hit")):
			continue
		var bn := b as Node2D
		if bn.global_position.distance_to(arc_center) <= 32.0 or bn.global_position.distance_to(global_position) <= 28.0:
			var hit_pos := bn.global_position
			if parry_reflect_bullet(bn, false) and not reflected_any:
				first_hit_pos = hit_pos
				reflected_any = true
	if reflected_any:
		_on_parry_success(first_hit_pos)


func filter_incoming_attack(attack: Attack) -> Attack:
	if _is_dead:
		return null
	if _parry_active_timer > 0.0 or _parry_invuln > 0.0:
		if _parry_active_timer > 0.0:
			var hit_pos := attack.attack_position if attack.attack_position != Vector2.ZERO else global_position
			_on_parry_success(hit_pos)
			for e in get_tree().get_nodes_in_group("Enemies"):
				if is_instance_valid(e) and e is Node2D:
					var en := e as Node2D
					var target_pos := en.global_position
					var hb_node := en.get_node_or_null("HitboxComponent/HitBox")
					if hb_node is Node2D:
						target_pos = (hb_node as Node2D).global_position
					else:
						var hc_node := en.get_node_or_null("HitboxComponent")
						if hc_node is Node2D:
							target_pos = (hc_node as Node2D).global_position
					if target_pos.distance_to(global_position) <= 64.0:
						if en.has_method("apply_parry_stun"):
							en.apply_parry_stun(global_position, 1.1)
		return null
	if _spawn_grace_timer > 0.0 or _hurt_invuln_timer > 0.0 or isDashing:
		return null
	return attack


func _on_parry_success(hit_pos: Vector2) -> void:
	_parry_active_timer = 0.0
	var eff_cd := PARRY_COOLDOWN * GlobalScript.get_cooldown_mult()
	_parry_cd = minf(0.15, eff_cd)
	_parry_invuln = 0.25
	_clear_parry_visuals()
	GlobalScript.set_parry_ratio(1.0 - _parry_cd / maxf(0.01, eff_cd))
	GlobalScript.run_parries += 1
	var combo_gain := 2 if GlobalScript.has_synergy("immortal_vanguard") else 1
	GlobalScript.add_combo(combo_gain)
	GlobalScript.add_pilot_xp(15)
	GlobalScript.report_bounty_progress("parry_master", 1)

	canDash = true
	cooldownTimer.stop()
	GlobalScript.set_dash_ratio(1.0)

	if is_instance_valid(_parry_gauntlet):
		_parry_gauntlet.color = Color(1.0, 0.96, 0.45, 1.0)
		var gtw := _parry_gauntlet.create_tween()
		gtw.tween_property(_parry_gauntlet, "color", Color(0.35, 0.92, 1.0, 0.95), 0.25)

	AudioManager.play_sfx("shield_deflect", 0.04)
	Juice.hitstop(0.055)
	Juice.shake(0.22)
	var world := get_tree().current_scene
	if world:
		Juice.ring(world, hit_pos, Color(1.0, 0.88, 0.28, 0.95), 26.0, 0.28, 2.0)
		Juice.energy_burst(world, hit_pos, Color(0.42, 0.96, 1.0, 0.95), _parry_aim_dir, 8)
		Juice.damage_number(world, global_position + Vector2(0, -20), "PARRY!", {"color": Color(1.0, 0.92, 0.32)})

	if GlobalScript.has_synergy("immortal_vanguard"):
		if world:
			Juice.ring(world, global_position, Color(1.0, 0.42, 0.85, 0.92), 72.0, 0.32, 2.4)
		for e in get_tree().get_nodes_in_group("Enemies"):
			if not (is_instance_valid(e) and e is Node2D and e.visible and not ("isDead" in e and e.isDead) and not ("isDying" in e and e.isDying)):
				continue
			var en := e as Node2D
			if en.global_position.distance_to(global_position) <= 72.0:
				var ehb := en.get_node_or_null("HitboxComponent") as HitboxComponent
				if ehb:
					var satk := Attack.new()
					satk.attack_damage = float(6 + GlobalScript.attack_damage)
					satk.is_aoe = true
					ehb.damage(satk)

	var cap_stacks := GlobalScript.get_relic("kinetic_capacitor")
	if cap_stacks > 0:
		var max_hp := float(GlobalScript.get_max_health())
		if _parry_heal_cd <= 0.0 and health_component and health_component.health < max_hp:
			_parry_heal_cd = maxf(4.0, 10.0 - 2.0 * float(cap_stacks - 1))
			health_component.health = minf(max_hp, health_component.health + 1.0)
			GlobalScript.set_player_health(health_component.health)
			if world:
				Juice.damage_number(world, global_position + Vector2(0, -30), "+1 HP", {"color": Color(0.35, 1.0, 0.65)})
		var zapped := 0
		for e in get_tree().get_nodes_in_group("Enemies"):
			if zapped >= 2:
				break
			if not (is_instance_valid(e) and e is Node2D and e.visible and not ("isDead" in e and e.isDead) and not ("isDying" in e and e.isDying)):
				continue
			var en := e as Node2D
			if en.global_position.distance_to(global_position) <= 145.0:
				var ehb := en.get_node_or_null("HitboxComponent") as HitboxComponent
				if ehb:
					var latk := Attack.new()
					latk.attack_damage = float(maxi(6, GlobalScript.attack_damage * 2))
					latk.is_aoe = true
					latk.attack_position = global_position
					ehb.damage(latk)
					zapped += 1
					if world:
						Juice.lightning_arc(world, global_position, en.global_position, Color(0.45, 0.96, 1.0))


func trigger_second_wind_revive(new_hp: float) -> void:
	GlobalScript.second_wind_ready = false
	GlobalScript.set_player_health(int(new_hp))
	_hurt_invuln_timer = maxf(_hurt_invuln_timer, 1.6)
	var col := $PlayerHitboxComponent/CollisionShape2D
	if is_instance_valid(col):
		col.set_deferred("disabled", true)
	AudioManager.play_sfx("relic_claim", 0.02)
	Juice.hitstop(0.08)
	Juice.shake(0.35)
	Juice.pop($Sprite, 1.35, 0.28)
	Juice.flash($Sprite, Color(1.0, 0.92, 0.32, 1.0), 0.35)
	var world := get_tree().current_scene
	if world:
		Juice.ring(world, global_position, Color(1.0, 0.88, 0.28, 0.95), 90.0, 0.42, 2.8)
		Juice.damage_number(world, global_position + Vector2(0, -24), "AEGIS DEFIANCE!", {"color": Color(1.0, 0.90, 0.28), "scale": 1.35})
	for e in get_tree().get_nodes_in_group("Enemies"):
		if is_instance_valid(e) and e is Node2D and (e as Node2D).global_position.distance_to(global_position) <= 95.0:
			if e.has_method("apply_parry_stun"):
				e.apply_parry_stun(global_position, 1.4)


func trigger_ragdoll_death() -> void:
	if _is_dead:
		return
	_is_dead = true
	GlobalScript.modal_ui_open = true
	_parry_active_timer = 0.0
	_clear_parry_visuals()
	var gold_info: Dictionary = GlobalScript.lose_run_gold()
	Juice.cancel_hitstop()
	Juice.zoom_override = true
	Engine.time_scale = 0.22

	$Sprite.visible = false
	if _jetpack_fx:
		_jetpack_fx.emitting = false
	if _wall_slide_fx:
		_wall_slide_fx.emitting = false
	if is_instance_valid(_overhead_hud):
		_overhead_hud.visible = false
	if has_node("Hitbox"):
		$Hitbox.set_deferred("disabled", true)
	if has_node("PlayerHitboxComponent/CollisionShape2D"):
		$PlayerHitboxComponent/CollisionShape2D.set_deferred("disabled", true)
	if has_node("weapon"):
		$weapon.visible = false
		$weapon.set_process(false)
		$weapon.set_physics_process(false)

	var world := get_tree().current_scene
	if world:
		Juice.play_fx(world, "death_burst", global_position, {"scale": 0.75, "ignore_time_scale": true})
		Juice.play_fx(world, "fire_sparks", global_position, {"scale": 0.65, "color": Color(1.0, 0.35, 0.35), "ignore_time_scale": true})
		call_deferred("_spawn_ragdoll", world)
		_show_you_died_overlay(world, gold_info)

	var cam := get_node_or_null("Camera2D") as Camera2D
	if cam:
		var ctw := cam.create_tween()
		ctw.set_ignore_time_scale(true)
		ctw.tween_property(cam, "zoom", cam.zoom * 1.28, 1.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	AudioManager.play_sfx("player_death", 0.0)
	AudioManager.stop_all_music()
	Juice.shake(0.35)


func _spawn_ragdoll(world: Node) -> void:
	var tex := $Sprite.texture as Texture2D
	if not tex:
		return
	var fw: int = tex.get_width() / maxi(1, int($Sprite.hframes))
	var fh: int = tex.get_height() / maxi(1, int($Sprite.vframes))
	var fx: int = (int($Sprite.frame) % maxi(1, int($Sprite.hframes))) * fw
	var fy: int = (int($Sprite.frame) / maxi(1, int($Sprite.hframes))) * fh
	var spr_scale: Vector2 = $Sprite.scale
	var split_y: int = int(fh * 0.56)

	var pmat := PhysicsMaterial.new()
	pmat.bounce = 0.28
	pmat.friction = 0.7

	# Upper helmet + torso RigidBody2D
	var upper := RigidBody2D.new()
	upper.collision_layer = 0
	upper.collision_mask = 12
	upper.physics_material_override = pmat
	upper.global_position = global_position + Vector2(0, -5)
	upper.linear_velocity = velocity * 0.55 + Vector2(randf_range(-65, 65), -145.0)
	upper.angular_velocity = randf_range(-8.0, 8.0)
	var uspr := Sprite2D.new()
	uspr.texture = tex
	uspr.scale = spr_scale
	uspr.region_enabled = true
	uspr.region_rect = Rect2(fx, fy, fw, split_y)
	uspr.flip_h = $Sprite.flip_h
	upper.add_child(uspr)
	var ucol := CollisionShape2D.new()
	var ucir := CircleShape2D.new()
	ucir.radius = 5.0
	ucol.shape = ucir
	upper.add_child(ucol)
	world.add_child(upper)

	# Lower boots + suit legs RigidBody2D
	var lower := RigidBody2D.new()
	lower.collision_layer = 0
	lower.collision_mask = 12
	lower.physics_material_override = pmat
	lower.global_position = global_position + Vector2(0, 4)
	lower.linear_velocity = velocity * 0.45 + Vector2(randf_range(-40, 40), -95.0)
	lower.angular_velocity = randf_range(-5.0, 5.0)
	var lspr := Sprite2D.new()
	lspr.texture = tex
	lspr.scale = spr_scale
	lspr.region_enabled = true
	lspr.region_rect = Rect2(fx, fy + split_y, fw, fh - split_y)
	lspr.flip_h = $Sprite.flip_h
	lower.add_child(lspr)
	var lcol := CollisionShape2D.new()
	var lbox := RectangleShape2D.new()
	lbox.size = Vector2(7, 6)
	lcol.shape = lbox
	lower.add_child(lcol)
	world.add_child(lower)

	var joint := PinJoint2D.new()
	joint.node_a = upper.get_path()
	joint.node_b = lower.get_path()
	joint.global_position = global_position
	joint.softness = 0.4
	world.add_child(joint)

	if has_node("weapon") and $weapon.texture:
		var gun := RigidBody2D.new()
		gun.collision_layer = 0
		gun.collision_mask = 12
		gun.physics_material_override = pmat
		gun.global_position = global_position + Vector2(4, -2)
		gun.linear_velocity = Vector2(randf_range(-90, 90), -160.0)
		gun.angular_velocity = randf_range(-14.0, 14.0)
		var gspr := Sprite2D.new()
		gspr.texture = $weapon.texture
		gun.add_child(gspr)
		var gcol := CollisionShape2D.new()
		var gbox := RectangleShape2D.new()
		gbox.size = Vector2(12, 5)
		gcol.shape = gbox
		gun.add_child(gcol)
		world.add_child(gun)


func _show_you_died_overlay(world: Node, gold_info: Dictionary = {"lost": 0, "salvaged": 0}) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 95
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	world.add_child(layer)

	var tint := ColorRect.new()
	tint.set_anchors_preset(Control.PRESET_FULL_RECT)
	tint.color = Color(0.75, 0.12, 0.12, 0.35)
	layer.add_child(tint)
	var ttw := tint.create_tween()
	ttw.set_ignore_time_scale(true)
	ttw.tween_property(tint, "color", Color(0.04, 0.05, 0.09, 0.68), 0.7)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(center)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 6)
	center.add_child(vbox)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(315, 0)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.03, 0.04, 0.09, 0.92)
	st.set_border_width_all(1)
	st.border_color = Color(0.88, 0.22, 0.28, 0.85)
	st.set_corner_radius_all(5)
	st.content_margin_left = 10
	st.content_margin_right = 10
	st.content_margin_top = 8
	st.content_margin_bottom = 8
	card.add_theme_stylebox_override("panel", st)
	vbox.add_child(card)

	var inner := VBoxContainer.new()
	inner.add_theme_constant_override("separation", 5)
	card.add_child(inner)

	var lbl := Label.new()
	var lost_gold: int = int(gold_info.get("lost", 0))
	var salvaged_gold: int = int(gold_info.get("salvaged", 0))
	lbl.text = "SIGNAL LOST // RUN DEBRIEF"
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_override("font", load("res://Assets/UI/Fonts/SciFiDisplay.tres"))
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", Color(0.96, 0.24, 0.28, 0.0))
	lbl.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.95))
	lbl.add_theme_constant_override("outline_size", 2)
	inner.add_child(lbl)

	var ltw := lbl.create_tween()
	ltw.set_ignore_time_scale(true)
	ltw.tween_property(lbl, "theme_override_colors/font_color", Color(0.96, 0.26, 0.30, 1.0), 0.45)

	var stats_grid := GridContainer.new()
	stats_grid.columns = 2
	stats_grid.add_theme_constant_override("h_separation", 18)
	stats_grid.add_theme_constant_override("v_separation", 2)
	inner.add_child(stats_grid)

	var stat_items: Array[Array] = [
		["SECTORS CLEARED: %d" % Randomizer.rooms_cleared, Color(0.55, 0.92, 1.0)],
		["HOSTILES SLAIN: %d" % GlobalScript.run_kills, Color(1.0, 0.55, 0.48)],
		["BEST COMBO: x%d" % GlobalScript.run_max_combo, Color(1.0, 0.85, 0.32)],
		["PARRIES: %d  |  BOUNTIES: %d" % [GlobalScript.run_parries, GlobalScript.run_bounties_done], Color(0.45, 1.0, 0.68)],
		["GOLD SALVAGED: +%dG (LOST %dG)" % [salvaged_gold, lost_gold], Color(1.0, 0.88, 0.28)],
		["XP GAINED: +%d XP" % GlobalScript.run_xp_gained, Color(0.82, 0.62, 1.0)],
	]
	for item in stat_items:
		var sl := Label.new()
		sl.text = str(item[0])
		sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sl.add_theme_font_size_override("font_size", 7)
		sl.add_theme_color_override("font_color", item[1])
		stats_grid.add_child(sl)

	# Live Pilot Rank progress bar
	var xp_row := HBoxContainer.new()
	xp_row.add_theme_constant_override("separation", 6)
	inner.add_child(xp_row)

	var lv_lbl := Label.new()
	lv_lbl.text = "PILOT LV.%d" % GlobalScript.pilot_level
	lv_lbl.add_theme_font_size_override("font_size", 7)
	lv_lbl.add_theme_color_override("font_color", Color(0.86, 0.65, 1.0))
	xp_row.add_child(lv_lbl)

	var xp_bar := ProgressBar.new()
	xp_bar.custom_minimum_size = Vector2(0, 6)
	xp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	xp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	xp_bar.max_value = float(GlobalScript.get_xp_for_next_level())
	xp_bar.value = float(GlobalScript.pilot_xp)
	xp_bar.show_percentage = false
	var xp_fill := StyleBoxFlat.new()
	xp_fill.bg_color = Color(0.75, 0.45, 1.0)
	xp_fill.set_corner_radius_all(2)
	xp_bar.add_theme_stylebox_override("fill", xp_fill)
	xp_row.add_child(xp_bar)

	var xp_txt := Label.new()
	xp_txt.text = "%d / %d XP" % [GlobalScript.pilot_xp, GlobalScript.get_xp_for_next_level()]
	xp_txt.add_theme_font_size_override("font_size", 7)
	xp_txt.add_theme_color_override("font_color", Color(0.76, 0.84, 0.94))
	xp_row.add_child(xp_txt)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 12)
	btn_row.modulate.a = 0.0
	vbox.add_child(btn_row)

	var retry_btn := _make_death_btn("RETRY RUN", Color(0.22, 0.75, 0.95))
	var hub_btn := _make_death_btn("RETURN TO HUB", Color(0.85, 0.88, 0.96))
	retry_btn.disabled = true
	hub_btn.disabled = true
	retry_btn.pressed.connect(func():
		retry_btn.disabled = true
		hub_btn.disabled = true
		SceneTransition.redeploy_run()
	)
	btn_row.add_child(retry_btn)

	hub_btn.pressed.connect(func():
		retry_btn.disabled = true
		hub_btn.disabled = true
		Engine.time_scale = 1.0
		Juice.zoom_override = false
		Juice.camera_override = false
		GlobalScript.modal_ui_open = false
		GlobalScript.reset_stats()
		Randomizer.reset_run()
		SceneTransition.switch()
		await get_tree().create_timer(0.45, true, false, true).timeout
		if is_inside_tree():
			get_tree().change_scene_to_file("res://Scenes/Hub.tscn")
			SceneTransition.end()
	)
	btn_row.add_child(hub_btn)

	var btw := btn_row.create_tween()
	btw.set_ignore_time_scale(true)
	btw.tween_interval(1.1)
	btw.tween_callback(func():
		if is_instance_valid(retry_btn):
			retry_btn.disabled = false
		if is_instance_valid(hub_btn):
			hub_btn.disabled = false
	)
	btw.tween_property(btn_row, "modulate:a", 1.0, 0.35)


func _make_death_btn(text: String, accent: Color) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = Vector2(104, 22)
	btn.add_theme_font_size_override("font_size", 9)
	btn.add_theme_color_override("font_color", accent)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.09, 0.16, 0.92)
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.border_width_top = 1
	sb.border_width_bottom = 1
	sb.border_color = accent
	sb.set_corner_radius_all(3)
	btn.add_theme_stylebox_override("normal", sb)
	var sb_h := sb.duplicate() as StyleBoxFlat
	sb_h.bg_color = Color(0.12, 0.18, 0.30, 0.98)
	btn.add_theme_stylebox_override("hover", sb_h)
	btn.add_theme_stylebox_override("pressed", sb_h)
	return btn


func _on_dashDurationTimer_timeout() -> void:
	isDashing = false
	$Sprite.modulate = _rest_suit_color
	if _jetpack_fx:
		_jetpack_fx.emitting = false
	if _wall_slide_fx:
		_wall_slide_fx.emitting = false
	Juice.squash($Sprite, _base_sprite_scale, 0.16, 0.16)
	if is_instance_valid($PlayerHitboxComponent/CollisionShape2D) and not _is_dead and _hurt_invuln_timer <= 0.0:
		$PlayerHitboxComponent/CollisionShape2D.disabled = false


func _on_cooldownTimer_timeout() -> void:
	canDash = true
	GlobalScript.set_dash_ratio(1.0)
	Juice.ring(get_tree().current_scene, global_position, Color(0.4, 0.95, 1.0, 0.55), 14.0, 0.22, 1.2)


func _process(_delta: float) -> void:
	if _is_dead or _drop_in_active or GlobalScript.modal_ui_open or SceneTransition.is_transitioning:
		return
	var mx: float = get_global_mouse_position().x
	mouseRight = mx >= $Sprite.global_position.x
	if has_node("weapon"):
		$weapon.flip_v = not mouseRight
	_update_visual_state()


func _update_visual_state() -> void:
	if _is_dead:
		_play_anim("death")
		return

	var input_dir: float = xinput()
	if is_wall_sliding:
		var wn := get_wall_normal().x
		$Sprite.flip_h = wn > 0.0 if absf(wn) > 0.05 else (not mouseRight)
	else:
		$Sprite.flip_h = not mouseRight
	var rv := $Sprite.get_node_or_null("RelicVisuals") as Node2D
	if rv:
		rv.scale.x = -1.0 if $Sprite.flip_h else 1.0

	var next_anim: String = "idle"
	if _hurt_pose_timer > 0.0:
		next_anim = "hurt"
	elif isDashing:
		next_anim = "dash"
	elif is_wall_sliding:
		next_anim = "wall_slide"
	elif not is_on_floor():
		if velocity.y < 0.0:
			next_anim = "double_jump" if isDoubleJump else "jump"
		else:
			next_anim = "fall"
	elif absf(input_dir) > 0.05:
		var moving_same_as_aim: bool = (input_dir > 0.0 and mouseRight) or (input_dir < 0.0 and not mouseRight)
		next_anim = "run" if moving_same_as_aim else "run_back"
	else:
		next_anim = "idle"

	_play_anim(next_anim)


func _play_anim(anim_name: String) -> void:
	if anim_name == _current_anim:
		return
	_current_anim = anim_name
	if has_node("AnimationPlayer") and $AnimationPlayer.has_animation(anim_name):
		$AnimationPlayer.play(anim_name)


func _physics_process(delta: float) -> void:
	if _is_dead or _drop_in_active:
		return
	if GlobalScript.modal_ui_open or SceneTransition.is_transitioning:
		isDashing = false
		dashDurationTimer.stop()
		$Sprite.modulate = _rest_suit_color
		is_wall_sliding = false
		_wants_platform_drop = false
		if _drop_through_timer > 0.0:
			_drop_through_timer = 0.0
			set_collision_mask_value(4, true)
		_parry_active_timer = 0.0
		_clear_parry_visuals()
		if _jetpack_fx:
			_jetpack_fx.emitting = false
		if _wall_slide_fx:
			_wall_slide_fx.emitting = false
		velocity.x = move_toward(velocity.x, 0.0, DECELERATION * delta)
		if not is_on_floor():
			velocity.y += GRAVITY * delta
		move_and_slide()
		_play_anim("idle")
		return
	if _drop_through_timer > 0.0:
		_drop_through_timer -= delta
		if _drop_through_timer <= 0.0:
			set_collision_mask_value(4, true)
	if _spawn_grace_timer > 0.0:
		_spawn_grace_timer = maxf(0.0, _spawn_grace_timer - delta)
	if _hurt_pose_timer > 0.0:
		_hurt_pose_timer = maxf(0.0, _hurt_pose_timer - delta)
	if _hurt_invuln_timer > 0.0:
		_hurt_invuln_timer -= delta
		$Sprite.visible = int(_hurt_invuln_timer * 18.0) % 2 == 0
	else:
		$Sprite.visible = true
	var hcol := get_node_or_null("PlayerHitboxComponent/CollisionShape2D") as CollisionShape2D
	if hcol:
		var should_disable := _hurt_invuln_timer > 0.0 or isDashing or _is_dead
		if hcol.disabled != should_disable:
			hcol.disabled = should_disable

	if _parry_invuln > 0.0:
		_parry_invuln = maxf(0.0, _parry_invuln - delta)
	if _parry_heal_cd > 0.0:
		_parry_heal_cd = maxf(0.0, _parry_heal_cd - delta)
	var cd_mult := GlobalScript.get_cooldown_mult()
	var cur_parry_ratio := 1.0
	if _parry_cd > 0.0:
		_parry_cd = maxf(0.0, _parry_cd - delta)
		cur_parry_ratio = 1.0 - _parry_cd / (PARRY_COOLDOWN * cd_mult)
		GlobalScript.set_parry_ratio(cur_parry_ratio)
	else:
		GlobalScript.set_parry_ratio(1.0)
	if Input.is_action_just_pressed("parry") and _parry_cd <= 0.0:
		_trigger_parry()
	if _parry_active_timer > 0.0:
		_parry_active_timer = maxf(0.0, _parry_active_timer - delta)
		_check_parry_projectiles()
		if _parry_active_timer <= 0.0:
			_clear_parry_visuals()

	var eff_dash_cd := dashCooldown * cd_mult
	var cur_dash_ratio := 1.0
	if not canDash and eff_dash_cd > 0.0:
		cur_dash_ratio = clampf(1.0 - cooldownTimer.time_left / eff_dash_cd, 0.0, 1.0)
		GlobalScript.set_dash_ratio(cur_dash_ratio)
	else:
		GlobalScript.set_dash_ratio(1.0)

	if cur_dash_ratio >= 0.999 and _dash_ratio_vis < 0.999:
		_dash_ready_flash = 0.30
	elif _dash_ready_flash > 0.0:
		_dash_ready_flash = maxf(0.0, _dash_ready_flash - delta)
	_dash_ratio_vis = cur_dash_ratio

	if cur_parry_ratio >= 0.999 and _parry_ratio_vis < 0.999:
		_parry_ready_flash = 0.25
	elif _parry_ready_flash > 0.0:
		_parry_ready_flash = maxf(0.0, _parry_ready_flash - delta)
	_parry_ratio_vis = cur_parry_ratio

	var d_target := 1.0 if (cur_dash_ratio < 0.999 or _dash_ready_flash > 0.0) else 0.0
	var p_target := 1.0 if (cur_parry_ratio < 0.999 or _parry_ready_flash > 0.0) else 0.0
	_dash_hud_alpha = move_toward(_dash_hud_alpha, d_target, delta * (12.0 if d_target > _dash_hud_alpha else 5.0))
	_parry_hud_alpha = move_toward(_parry_hud_alpha, p_target, delta * (12.0 if p_target > _parry_hud_alpha else 5.0))
	if is_instance_valid(_overhead_hud) and (_dash_hud_alpha > 0.005 or _parry_hud_alpha > 0.005):
		_overhead_hud.queue_redraw()

	var input_dir: float = xinput()
	dashAttack()
	if _wants_platform_drop:
		_wants_platform_drop = false
		if is_on_floor() and not isDashing:
			_trigger_platform_drop()
	if isDashing:
		velocity.y = 0.0
		if not is_on_floor():
			_coyote_timer = maxf(0.0, _coyote_timer - delta)
	else:
		xaccelerate(input_dir, delta)
		jump(delta)
		wall_slide(delta)

	if not is_on_floor():
		_last_air_vy = velocity.y

	if _jetpack_fx:
		_jetpack_fx.position = Vector2(-5.0 if mouseRight else 5.0, 2.0)
		if isDashing:
			_jetpack_fx.color_ramp = _dash_grad
			_jetpack_fx.direction = Vector2(-signf(velocity.x) if velocity.x != 0.0 else (-1.0 if mouseRight else 1.0), 0.12)
			_jetpack_fx.emitting = true
		elif isDoubleJump and velocity.y < 0.0:
			_jetpack_fx.color_ramp = _jump_grad
			_jetpack_fx.direction = Vector2(0, 1)
			_jetpack_fx.emitting = true
		else:
			_jetpack_fx.emitting = false

	if isDashing:
		_dash_img_timer -= delta
		if _dash_img_timer <= 0.0:
			_dash_img_timer = 0.025
			Juice.afterimage(get_tree().current_scene, $Sprite, Color(_trail_color.r, _trail_color.g, _trail_color.b, 0.55), 0.22)

	move_and_slide()

	if is_on_floor() and _was_in_air:
		Juice.squash($Sprite, _base_sprite_scale, 0.14, 0.16)
		if _last_air_vy > 110.0:
			var land_db := clampf((_last_air_vy - 110.0) / 300.0 * 4.0 - 2.0, -3.0, 2.0)
			AudioManager.play_sfx("land", 0.08, land_db)
			Juice.landing_dust(get_tree().current_scene, global_position + Vector2(0, 8), Color(0.84, 0.90, 0.98, 0.72), clampf(_last_air_vy / 280.0, 0.65, 1.45))
		_last_air_vy = 0.0
	_was_in_air = not is_on_floor()

	if is_on_floor() and _current_anim in ["run", "run_back"] and has_node("Sprite"):
		var f: int = $Sprite.frame
		if f != _last_step_frame:
			_last_step_frame = f
			if (f % 8) == 1 or (f % 8) == 4:
				AudioManager.play_sfx("footstep", 0.14)
	else:
		_last_step_frame = -1

	_update_relic_visual_animations(delta)

	if _wall_slide_fx:
		if is_wall_sliding:
			var wn := get_wall_normal().x
			var wall_sign := -signf(wn) if absf(wn) > 0.05 else (1.0 if mouseRight else -1.0)
			_wall_slide_fx.position = Vector2(wall_sign * 6.0, 0.0)
			_wall_slide_fx.direction = Vector2(-wall_sign * 0.75, -0.85)
			_wall_slide_fx.emitting = true
		else:
			_wall_slide_fx.emitting = false


func dashAttack() -> void:
	if Input.is_action_just_pressed("dash") and canDash and not isDashing:
		AudioManager.play_sfx("jetpack_dash")
		isDashing = true
		is_wall_sliding = false
		_dash_img_timer = 0.0
		$Sprite.modulate = Color(0.55, 0.94, 1.0)
		Juice.stretch($Sprite, _base_sprite_scale, 0.22, 0.16)
		$PlayerHitboxComponent/CollisionShape2D.set_deferred("disabled", true)
		emit_signal("dashingSignal")
		var dash_dir: float = xinput()
		if dash_dir == 0.0:
			dash_dir = 1.0 if mouseRight else -1.0
		velocity.x = dash_dir * dashSpeed
		velocity.y = 0.0

		dashDurationTimer.wait_time = dashDuration
		dashDurationTimer.start()

		canDash = false
		cooldownTimer.wait_time = dashCooldown * GlobalScript.get_cooldown_mult()
		cooldownTimer.start()
		_try_dash_nova()


func _try_dash_nova() -> void:
	var stacks := GlobalScript.get_relic("dash_nova")
	if stacks <= 0:
		return
	var radius := 56.0 + 8.0 * float(stacks - 1)
	var dmg := 4.0 + 2.0 * float(stacks)
	var world := get_tree().current_scene
	if world:
		Juice.shake(0.16)
		Juice.ring(world, global_position, Color(0.32, 0.96, 1.0, 0.92), radius, 0.28, 2.2)
		Juice.energy_burst(world, global_position, Color(0.35, 0.96, 1.0, 0.95), Vector2.UP, 12)
		Juice.play_fx(world, "warped_charged", global_position, {"scale": 0.65, "color": Color(0.35, 0.95, 1.0)})
	for e in get_tree().get_nodes_in_group("Enemies"):
		if not (e is Node2D) or not e.visible:
			continue
		if ("isDead" in e and e.isDead) or ("isDying" in e and e.isDying):
			continue
		if global_position.distance_to((e as Node2D).global_position) <= radius:
			var hb := e.get_node_or_null("HitboxComponent") as HitboxComponent
			if hb:
				var atk := Attack.new()
				atk.attack_damage = dmg
				atk.is_aoe = true
				hb.damage(atk)
	for brk in get_tree().get_nodes_in_group("breakable"):
		if not (brk is Node2D) or not is_instance_valid(brk):
			continue
		if global_position.distance_to((brk as Node2D).global_position) <= radius + 8.0:
			var bhb := brk.get_node_or_null("HitboxComponent") as HitboxComponent
			if bhb:
				var batk := Attack.new()
				batk.attack_damage = dmg
				batk.is_aoe = true
				bhb.damage(batk)


func xaccelerate(direction: float, delta: float) -> void:
	if isDashing:
		return
	if _wall_jump_lock_timer > 0.0:
		_wall_jump_lock_timer = maxf(0.0, _wall_jump_lock_timer - delta)
		# Preserve horizontal kick-off impulse briefly so holding into the same wall can't glue back instantly
		velocity.x += direction * ACCELERATION * 0.28 * delta
		return
	var frenzy_mult := 1.22 if GlobalScript.frenzy_timer > 0.0 else 1.0
	var spd_mult: float = (1.0 + 0.18 * float(GlobalScript.get_relic("speed"))) * GlobalScript.get_perm_speed_mult() * GlobalScript.get_weapon_move_mult() * frenzy_mult
	var eff_max: float = MAX_SPEED * spd_mult
	velocity.x += direction * ACCELERATION * spd_mult * delta
	if absf(velocity.x) > eff_max:
		velocity.x = signf(velocity.x) * eff_max
	if direction == 0.0:
		var friction: float = minf(DECELERATION * delta, absf(velocity.x))
		velocity.x -= signf(velocity.x) * friction


func xinput() -> float:
	return Input.get_action_strength("move_right") - Input.get_action_strength("move_left")


func jump(delta: float) -> void:
	velocity.y += GRAVITY * delta
	if is_on_floor():
		_coyote_timer = 0.10
		_air_jumps_left = 1 + GlobalScript.get_bonus_air_jumps()
		_wall_jumps_left = MAX_WALL_JUMPS_PER_AIR
		_last_wall_normal_x = 0.0
		_wall_slide_time = 0.0
		isJumping = false
		isDoubleJump = false
		isFalling = false
	else:
		_coyote_timer = maxf(0.0, _coyote_timer - delta)

	if Input.is_action_just_pressed("jump"):
		_jump_buffer_timer = 0.10
	else:
		_jump_buffer_timer = maxf(0.0, _jump_buffer_timer - delta)

	if Input.is_action_just_released("jump") and velocity.y < -80.0:
		velocity.y *= 0.55

	if _jump_buffer_timer > 0.0:
		var wn_raw := get_wall_normal().x if is_on_wall() else 0.0
		var wn_sign := signf(wn_raw)
		var can_wall_kick := (
			is_on_wall()
			and not is_on_floor()
			and _wall_jumps_left > 0
			and absf(wn_raw) > 0.05
			and (_last_wall_normal_x == 0.0 or wn_sign != _last_wall_normal_x)
			and (Input.is_action_pressed("move_left") or Input.is_action_pressed("move_right"))
		)
		if _coyote_timer > 0.0:
			_jump_buffer_timer = 0.0
			_coyote_timer = 0.0
			AudioManager.play_sfx("jump", 0.05)
			isJumping = true
			isDoubleJump = false
			isFalling = false
			_air_jumps_left = 1 + GlobalScript.get_bonus_air_jumps()
			velocity.y = JUMP_VELOCITY
		elif can_wall_kick:
			_jump_buffer_timer = 0.0
			_wall_jumps_left -= 1
			_last_wall_normal_x = wn_sign
			_wall_jump_lock_timer = 0.14
			AudioManager.play_sfx("wall_kick", 0.05)
			isJumping = true
			isDoubleJump = false
			is_wall_sliding = false
			velocity.y = JUMP_VELOCITY * 0.94
			velocity.x = wn_sign * WALL_JUMP_PUSH
			var world := get_tree().current_scene
			if world:
				Juice.dust_puff(world, global_position + Vector2(-wn_sign * 5.0, 2.0), Color(0.82, 0.86, 0.92, 0.8), Vector2(wn_sign, -0.45), 4)
		elif _air_jumps_left > 0:
			_jump_buffer_timer = 0.0
			AudioManager.play_sfx("jetpack", 0.05)
			_air_jumps_left -= 1
			isDoubleJump = true
			isJumping = false
			velocity.y = JUMP_VELOCITY
	elif not is_on_floor() and velocity.y >= 0.0:
		isFalling = true
		isJumping = false
		isDoubleJump = false


func wall_slide(delta: float) -> void:
	var wn := get_wall_normal().x
	var pushing_wall := (wn > 0.1 and Input.is_action_pressed("move_left")) or (wn < -0.1 and Input.is_action_pressed("move_right"))
	if is_on_wall() and not is_on_floor() and velocity.y >= 0.0 and pushing_wall and _wall_jump_lock_timer <= 0.0:
		is_wall_sliding = true
		isFalling = false
		isDoubleJump = false
		_wall_slide_time += delta
		# Boots gradually lose traction if sliding continuously or after wall-kicks are spent
		var slip_cap := WALL_SLIDE_FRICTION + (_wall_slide_time * 55.0) + (45.0 if _wall_jumps_left <= 0 else 0.0)
		velocity.y += WALL_SLIDE_FRICTION * delta
		velocity.y = minf(velocity.y, minf(slip_cap, 240.0))
	else:
		is_wall_sliding = false
		if is_on_floor():
			_wall_slide_time = 0.0


var _drop_through_timer: float = 0.0
var _wants_platform_drop: bool = false

func _input(event: InputEvent) -> void:
	if _is_dead or GlobalScript.modal_ui_open or SceneTransition.is_transitioning:
		return
	if event.is_action_pressed("down"):
		_wants_platform_drop = true


func _trigger_platform_drop() -> void:
	var space := get_world_2d().direct_space_state
	if not space:
		return
	var hit_one_way := false
	for x_off in [-5.0, 0.0, 5.0]:
		var from_p := global_position + Vector2(x_off, 4.0)
		var to_p := global_position + Vector2(x_off, 14.0)
		var q_solid := PhysicsRayQueryParameters2D.create(from_p, to_p, 4)
		q_solid.collide_with_areas = false
		if not space.intersect_ray(q_solid).is_empty():
			return
		var q_plat := PhysicsRayQueryParameters2D.create(from_p, to_p, 8)
		q_plat.collide_with_areas = false
		if not space.intersect_ray(q_plat).is_empty():
			hit_one_way = true
	if not hit_one_way:
		return
	_drop_through_timer = 0.22
	set_collision_mask_value(4, false)
	position.y += 2.0
	velocity.y = maxf(velocity.y, 70.0)
