extends Node
## Consolidated AudioManager autoload:
## - Separate "Music" and "SFX" buses routed to "Master"
## - 12-channel SFX pool + procedural 16-bit PCM AudioStreamWAV synth foley/UI
## - Coin combo pitch escalation, music crossfading & ducking
## - Automatic BaseButton hover/click wiring + looping planet ambience

const SFX_CONFIG := {
	"hurt": {"path": "res://Assets/Sounds/MJGrunt.mp3", "db": -8.0, "pitch": 1.0},
	"gun": {"path": "", "db": -5.5, "pitch": 1.0},
	"gun_pulse": {"path": "", "db": -5.5, "pitch": 1.0},
	"gun_scatter": {"path": "", "db": -4.0, "pitch": 1.0},
	"gun_rail": {"path": "", "db": -3.5, "pitch": 1.0},
	"gun_smg": {"path": "", "db": -6.5, "pitch": 1.0},
	"blaster_impact": {"path": "", "db": -7.5, "pitch": 1.0},
	"jetpack": {"path": "", "db": -6.5, "pitch": 1.0},
	"jetpack_dash": {"path": "", "db": -5.0, "pitch": 1.0},
	"jump": {"path": "", "db": -5.5, "pitch": 1.0},
	"wall_kick": {"path": "", "db": -5.0, "pitch": 1.0},
	"footstep": {"path": "", "db": -13.5, "pitch": 1.0},
	"land": {"path": "res://Assets/Sounds/RPGEssentials/12_Player_Movement_SFX/45_Landing_01.wav", "db": -5.5, "pitch": 0.92},
	"enemy_hit": {"path": "", "db": -6.5, "pitch": 1.0},
	"crit_hit": {"path": "", "db": -4.5, "pitch": 1.0},
	"shield_deflect": {"path": "res://Assets/Sounds/RPGEssentials/10_Battle_SFX/39_Block_03.wav", "db": -3.5, "pitch": 1.08},
	"crate_break": {"path": "res://Assets/Sounds/RPGEssentials/8_Atk_Magic_SFX/30_Earth_02.wav", "db": -12.0, "pitch": 1.0},
	"coin_pickup": {"path": "", "db": -9.5, "pitch": 1.0},
	"chest_open": {"path": "res://Assets/Sounds/RPGEssentials/10_UI_Menu_SFX/079_Buy_sell_01.wav", "db": -6.5, "pitch": 0.94},
	"chest_lock": {"path": "", "db": -5.5, "pitch": 1.0},
	"relic_claim": {"path": "", "db": -6.0, "pitch": 1.0},
	"portal_unlock": {"path": "res://Assets/Sounds/RPGEssentials/12_Player_Movement_SFX/88_Teleport_02.wav", "db": -3.0, "pitch": 0.96},
	"player_death": {"path": "", "db": -4.5, "pitch": 1.0},
	"drop_launch": {"path": "", "db": -5.0, "pitch": 1.0},
	"drop_impact": {"path": "", "db": -3.0, "pitch": 1.0},
	"bat_attack": {"path": "res://Assets/Sounds/RPGEssentials/10_Battle_SFX/03_Claw_03.wav", "db": -5.5, "pitch": 0.95},
	"golem_attack": {"path": "", "db": -4.5, "pitch": 1.0},
	"skull_attack": {"path": "res://Assets/Sounds/RPGEssentials/8_Atk_Magic_SFX/04_Fire_explosion_04_medium.wav", "db": -7.5, "pitch": 0.96},
	"slime_attack": {"path": "", "db": -7.0, "pitch": 1.0},
	"ui_hover": {"path": "", "db": -14.0, "pitch": 1.0},
	"ui_click": {"path": "", "db": -10.0, "pitch": 1.0},
	"ui_error": {"path": "res://Assets/Sounds/RPGEssentials/10_UI_Menu_SFX/033_Denied_03.wav", "db": -9.0, "pitch": 0.95},
	"lightning": {"path": "res://Assets/Sounds/RPGEssentials/8_Atk_Magic_SFX/18_Thunder_02.wav", "db": -4.5, "pitch": 1.05},
	"explosion": {"path": "", "db": -4.5, "pitch": 1.0},
	"enemy_death": {"path": "res://Assets/Sounds/RPGEssentials/10_Battle_SFX/69_Enemy_death_01.wav", "db": -4.5, "pitch": 0.96},
	"pause_open": {"path": "res://Assets/Sounds/RPGEssentials/10_UI_Menu_SFX/092_Pause_04.wav", "db": -13.0, "pitch": 0.96},
	"pause_close": {"path": "res://Assets/Sounds/RPGEssentials/10_UI_Menu_SFX/098_Unpause_04.wav", "db": -8.5, "pitch": 0.96},
}

const SFX_MIN_GAP_MS := {
	"enemy_hit": 40,
	"crit_hit": 45,
	"blaster_impact": 42,
	"coin_pickup": 45,
	"explosion": 65,
	"lightning": 65,
	"footstep": 85,
	"crate_break": 50,
	"gun": 28,
	"gun_pulse": 28,
	"gun_scatter": 45,
	"gun_rail": 60,
	"gun_smg": 24,
}
const DEFAULT_SFX_GAP_MS := 25

const POOL_SIZE := 14
const SAMPLE_RATE := 32000
const MAIN_MUSIC_DB := -22.4
const BOSS_MUSIC_DB := -17.5
const AMBIENCE_DB := -24.0

var _streams: Dictionary = {}
var _pool: Array[AudioStreamPlayer] = []
var _pool_idx: int = 0
var _main_music: AudioStreamPlayer
var _boss_music: AudioStreamPlayer
var _ambience_player: AudioStreamPlayer
var _ambience_streams: Dictionary = {}
var _current_ambience_cat: String = ""

var _music_tween: Tween
var _duck_tween: Tween
var _duck_offset_db: float = 0.0
var _main_base_db: float = MAIN_MUSIC_DB
var _boss_base_db: float = BOSS_MUSIC_DB
var _coin_combo: int = 0
var _coin_last_ms: int = 0
var _last_sfx_ms: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_buses()

	for key in SFX_CONFIG.keys():
		var cfg: Dictionary = SFX_CONFIG[key]
		var p: String = str(cfg.get("path", ""))
		if p != "" and ResourceLoader.exists(p):
			var st := load(p) as AudioStream
			if st:
				_streams[key] = st

	_build_synth_streams()
	_build_ambience_streams()

	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_pool.append(p)

	_main_music = AudioStreamPlayer.new()
	_main_music.bus = "Music"
	_main_music.stream = load("res://Assets/Sounds/John Tasoulas - Odyssey.mp3")
	if _main_music.stream is AudioStreamMP3:
		(_main_music.stream as AudioStreamMP3).loop = true
	_main_music.volume_db = MAIN_MUSIC_DB
	add_child(_main_music)

	_boss_music = AudioStreamPlayer.new()
	_boss_music.bus = "Music"
	_boss_music.stream = load("res://Assets/Sounds/the-final-boss-battle-158700.mp3")
	if _boss_music.stream is AudioStreamMP3:
		(_boss_music.stream as AudioStreamMP3).loop = true
	_boss_music.volume_db = BOSS_MUSIC_DB
	add_child(_boss_music)

	_ambience_player = AudioStreamPlayer.new()
	_ambience_player.bus = "SFX"
	_ambience_player.volume_db = AMBIENCE_DB
	add_child(_ambience_player)

	if not get_tree().node_added.is_connected(_on_tree_node_added):
		get_tree().node_added.connect(_on_tree_node_added)
	_wire_buttons_recursive(get_tree().root)


func _setup_buses() -> void:
	for bus_name in ["Music", "SFX"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			AudioServer.add_bus()
			var idx := AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, "Master")
	var sfx_idx := AudioServer.get_bus_index("SFX")
	if sfx_idx != -1:
		AudioServer.set_bus_volume_db(sfx_idx, 0.0)
		_ensure_limiter(sfx_idx, -3.0, -8.0)
	_ensure_limiter(0, -1.5, -4.0)


func _ensure_limiter(bus_idx: int, ceiling_db: float, threshold_db: float) -> void:
	if bus_idx < 0:
		return
	for i in AudioServer.get_bus_effect_count(bus_idx):
		if AudioServer.get_bus_effect(bus_idx, i) is AudioEffectLimiter:
			return
	var limiter := AudioEffectLimiter.new()
	limiter.ceiling_db = ceiling_db
	limiter.threshold_db = threshold_db
	limiter.soft_clip_db = 2.0
	AudioServer.add_bus_effect(bus_idx, limiter)


func _on_tree_node_added(node: Node) -> void:
	if node is BaseButton:
		_wire_button(node as BaseButton)


func _wire_buttons_recursive(node: Node) -> void:
	if node is BaseButton:
		_wire_button(node as BaseButton)
	for c in node.get_children():
		_wire_buttons_recursive(c)


func _wire_button(btn: BaseButton) -> void:
	if not is_instance_valid(btn):
		return
	var on_hover := _on_ui_hover
	var on_press := _on_ui_press
	if not btn.mouse_entered.is_connected(on_hover):
		btn.mouse_entered.connect(on_hover)
	if not btn.pressed.is_connected(on_press):
		btn.pressed.connect(on_press)


func _on_ui_hover() -> void:
	play_sfx("ui_hover", 0.03)


func _on_ui_press() -> void:
	play_sfx("ui_click", 0.02)


func play_sfx(key: String, pitch_jitter: float = 0.04, db_offset: float = 0.0, pitch_mult: float = 1.0) -> void:
	if not _streams.has(key) or _pool.is_empty():
		return
	var now_ms := Time.get_ticks_msec()
	var min_gap: int = int(SFX_MIN_GAP_MS.get(key, DEFAULT_SFX_GAP_MS))
	var prev_ms: int = int(_last_sfx_ms.get(key, -1000))
	if now_ms - prev_ms < min_gap:
		return
	_last_sfx_ms[key] = now_ms
	var cfg: Dictionary = SFX_CONFIG[key]
	var p: AudioStreamPlayer = _pool[_pool_idx]
	_pool_idx = (_pool_idx + 1) % POOL_SIZE
	p.stream = _streams[key]
	p.volume_db = float(cfg["db"]) + db_offset
	var base_p: float = float(cfg["pitch"]) * pitch_mult
	p.pitch_scale = base_p + randf_range(-pitch_jitter, pitch_jitter) if pitch_jitter > 0.0 else base_p
	p.play()


func play_coin_pickup() -> void:
	if not _streams.has("coin_pickup") or _pool.is_empty():
		return
	var now_ms := Time.get_ticks_msec()
	var prev_ms: int = int(_last_sfx_ms.get("coin_pickup", -1000))
	if now_ms - prev_ms < int(SFX_MIN_GAP_MS.get("coin_pickup", DEFAULT_SFX_GAP_MS)):
		return
	_last_sfx_ms["coin_pickup"] = now_ms
	if now_ms - _coin_last_ms <= 650:
		_coin_combo = mini(_coin_combo + 1, 12)
	else:
		_coin_combo = 0
	_coin_last_ms = now_ms
	var cfg: Dictionary = SFX_CONFIG["coin_pickup"]
	var p: AudioStreamPlayer = _pool[_pool_idx]
	_pool_idx = (_pool_idx + 1) % POOL_SIZE
	p.stream = _streams["coin_pickup"]
	p.volume_db = float(cfg["db"])
	p.pitch_scale = float(cfg["pitch"]) + float(_coin_combo) * 0.04 + randf_range(-0.015, 0.015)
	p.play()


func play_main_music() -> void:
	_crossfade_music(_main_music, MAIN_MUSIC_DB, _boss_music)


func play_boss_music() -> void:
	_crossfade_music(_boss_music, BOSS_MUSIC_DB, _main_music)


func stop_all_music() -> void:
	if _music_tween and _music_tween.is_valid():
		_music_tween.kill()
	if _duck_tween and _duck_tween.is_valid():
		_duck_tween.kill()
	_duck_offset_db = 0.0
	_main_base_db = MAIN_MUSIC_DB
	_boss_base_db = BOSS_MUSIC_DB
	for m in [_main_music, _boss_music]:
		if m and m.playing:
			m.stop()


func duck_music(db_drop: float = -4.0, duration: float = 0.6) -> void:
	if _duck_tween and _duck_tween.is_valid():
		_duck_tween.kill()
	_duck_offset_db = db_drop
	_apply_music_duck()
	_duck_tween = create_tween()
	_duck_tween.tween_method(func(v: float) -> void:
		_duck_offset_db = v
		_apply_music_duck()
	, db_drop, 0.0, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _apply_music_duck() -> void:
	if _main_music and _main_music.playing:
		_main_music.volume_db = _main_base_db + _duck_offset_db
	if _boss_music and _boss_music.playing:
		_boss_music.volume_db = _boss_base_db + _duck_offset_db


func _set_music_base_db(player: AudioStreamPlayer, db: float) -> void:
	if player == _main_music:
		_main_base_db = db
	elif player == _boss_music:
		_boss_base_db = db
	_apply_music_duck()


func _get_music_base_db(player: AudioStreamPlayer) -> float:
	if player == _main_music:
		return _main_base_db
	if player == _boss_music:
		return _boss_base_db
	return player.volume_db


func _crossfade_music(target: AudioStreamPlayer, target_db: float, other: AudioStreamPlayer) -> void:
	if not target:
		return
	if target.playing and (not other or not other.playing):
		if _music_tween and _music_tween.is_valid():
			_music_tween.kill()
		_set_music_base_db(target, target_db)
		return
	if _music_tween and _music_tween.is_valid():
		_music_tween.kill()
	_music_tween = create_tween().set_parallel(true)
	if not target.playing:
		target.volume_db = -50.0 + _duck_offset_db
		target.play()
		_set_music_base_db(target, -50.0)
	var start_target_db := _get_music_base_db(target)
	_music_tween.tween_method(func(v: float) -> void:
		if is_instance_valid(target):
			_set_music_base_db(target, v)
	, start_target_db, target_db, 0.45)
	if other and other.playing:
		var start_other_db := _get_music_base_db(other)
		_music_tween.tween_method(func(v: float) -> void:
			if is_instance_valid(other):
				_set_music_base_db(other, v)
		, start_other_db, -50.0, 0.45)
		_music_tween.chain().tween_callback(func() -> void:
			if is_instance_valid(other):
				other.stop()
		)


func set_planet_ambience(biome_key: String) -> void:
	var cat := ""
	if biome_key == "":
		cat = ""
	elif biome_key == "hub_space":
		cat = "hub"
	elif biome_key in ["verdant_plains", "verdant_twilight", "jungle_canopy", "cursed_swamp", "desert_dunes"]:
		cat = "forest"
	elif biome_key in ["foozle_lab", "foozle_reactor", "central_city"]:
		cat = "lab"
	else:
		cat = "cavern"

	if cat == _current_ambience_cat:
		return
	_current_ambience_cat = cat
	if not _ambience_player:
		return
	if cat == "" or not _ambience_streams.has(cat):
		if _ambience_player.playing:
			_ambience_player.stop()
		return
	_ambience_player.stream = _ambience_streams[cat]
	_ambience_player.volume_db = AMBIENCE_DB
	_ambience_player.play()


func _make_wav(samples: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = samples.size()
	var buf := PackedByteArray()
	buf.resize(samples.size() * 2)
	for i in samples.size():
		var s := clampf(samples[i], -1.0, 1.0)
		var v := int(round(s * 32767.0))
		buf.encode_s16(i * 2, v)
	wav.data = buf
	return wav


func _soft_sat(x: float, drive: float = 1.6) -> float:
	return tanh(x * drive) / tanh(drive)


func _build_star_wars_blaster(dur: float, f_hi: float, f_lo: float, sub_hi: float, sub_lo: float, decay_rate: float, noise_amt: float, drive: float) -> AudioStreamWAV:
	# Ben Burtt tensioned steel guy-wire dispersion chirp + sub muzzle punch + electrical crack + plasma sizzle
	var n := int(SAMPLE_RATE * dur)
	var s := PackedFloat32Array()
	s.resize(n)
	var ph1 := 0.0
	var ph2 := 0.0
	var ph3 := 0.0
	var ph_sub := 0.0
	var lp_n := 0.0
	var hp_prev := 0.0
	for i in n:
		var t := float(i) / float(n)
		var sec := float(i) / float(SAMPLE_RATE)
		# Exponentially decaying frequency sweep mimics dispersive wave velocity along a struck tensioned cable
		var exp_k := exp(-sec * decay_rate)
		var f := f_lo + (f_hi - f_lo) * exp_k
		ph1 += TAU * f / float(SAMPLE_RATE)
		ph2 += TAU * (f * 2.09) / float(SAMPLE_RATE)
		ph3 += TAU * (f * 3.17) / float(SAMPLE_RATE)
		var sub_f := lerpf(sub_hi, sub_lo, pow(t, 0.55))
		ph_sub += TAU * sub_f / float(SAMPLE_RATE)

		# Metallic guy-wire FM bite
		var fm := sin(ph2) * 0.55 * exp(-t * 5.0)
		var wire := (sin(ph1 + fm) * 0.62 + sin(ph2) * 0.24 + sin(ph3) * 0.14) * exp(-t * 4.8)

		# Punchy sub-bass muzzle thump
		var sub_punch := sin(ph_sub) * exp(-t * 11.5) * 0.68

		# Sharp electrical crack + hot sizzle tail
		var wn := randf() * 2.0 - 1.0
		var hp := wn - hp_prev * 0.86
		hp_prev = wn
		lp_n = lerpf(lp_n, wn, 0.28)
		var crack := hp * exp(-t * 42.0) * (0.55 + noise_amt * 0.4)
		var sizzle := (hp * 0.65 + lp_n * 0.35) * exp(-t * 6.5) * noise_amt

		var raw := wire * 0.72 + sub_punch + crack + sizzle
		var attack := minf(sec * 600.0, 1.0)
		s[i] = _soft_sat(raw * attack, drive)
	return _make_wav(s)


func _build_synth_streams() -> void:
	var phase := 0.0
	var lp := 0.0
	var hp_prev := 0.0

	# 1. ui_hover: 22ms crisp dry tactical console relay tick (zero arcade bleep)
	if not _streams.has("ui_hover"):
		var n := int(SAMPLE_RATE * 0.022)
		var s := PackedFloat32Array()
		s.resize(n)
		hp_prev = 0.0
		for i in n:
			var t := float(i) / float(n)
			var sec := float(i) / float(SAMPLE_RATE)
			var wn := randf() * 2.0 - 1.0
			var hp := wn - hp_prev * 0.78
			hp_prev = wn
			var click := hp * exp(-t * 14.0) * 0.55
			var body := sin(TAU * 620.0 * sec) * exp(-t * 18.0) * 0.25
			s[i] = clampf(click + body, -1.0, 1.0)
		_streams["ui_hover"] = _make_wav(s)

	# 2. ui_click: 38ms weighted mechanical switch detent
	if not _streams.has("ui_click"):
		var n := int(SAMPLE_RATE * 0.038)
		var s := PackedFloat32Array()
		s.resize(n)
		hp_prev = 0.0
		for i in n:
			var t := float(i) / float(n)
			var sec := float(i) / float(SAMPLE_RATE)
			var wn := randf() * 2.0 - 1.0
			var hp := wn - hp_prev * 0.72
			hp_prev = wn
			var snap := hp * exp(-t * 18.0) * 0.62
			var thud := sin(TAU * lerpf(240.0, 115.0, t) * sec) * exp(-t * 12.0) * 0.45
			s[i] = _soft_sat(snap + thud, 1.3)
		_streams["ui_click"] = _make_wav(s)

	# 3. ui_error: 140ms grounded low console deny buzzer
	if not _streams.has("ui_error"):
		var n := int(SAMPLE_RATE * 0.140)
		var s := PackedFloat32Array()
		s.resize(n)
		phase = 0.0
		for i in n:
			var t := float(i) / float(n)
			var freq := 142.0 if t < 0.48 else 112.0
			phase += TAU * freq / float(SAMPLE_RATE)
			var gate := 1.0 if (t < 0.42 or t > 0.52) else 0.08
			var saw := 2.0 * fmod(phase / TAU, 1.0) - 1.0
			s[i] = _soft_sat((saw * 0.45 + sin(phase) * 0.55) * (1.0 - t) * gate * 0.7, 1.4)
		_streams["ui_error"] = _make_wav(s)

	# 4. coin_pickup: 78ms tactile tungsten credit-chit metallic clink (no Mario coin)
	if not _streams.has("coin_pickup"):
		var n := int(SAMPLE_RATE * 0.078)
		var s := PackedFloat32Array()
		s.resize(n)
		hp_prev = 0.0
		for i in n:
			var t := float(i) / float(n)
			var sec := float(i) / float(SAMPLE_RATE)
			var wn := randf() * 2.0 - 1.0
			var hp := wn - hp_prev * 0.85
			hp_prev = wn
			var tap := hp * exp(-t * 28.0) * 0.42
			var clink := (sin(TAU * 2180.0 * sec) * 0.52 + sin(TAU * 3490.0 * sec) * 0.34 + sin(TAU * 5120.0 * sec) * 0.14) * exp(-t * 8.5)
			s[i] = clampf((tap + clink * 0.65) * minf(t * 40.0, 1.0), -1.0, 1.0)
		_streams["coin_pickup"] = _make_wav(s)

	# 5. chest_lock: 210ms heavy magnetic vault deadbolt slam
	if not _streams.has("chest_lock"):
		var n := int(SAMPLE_RATE * 0.210)
		var s := PackedFloat32Array()
		s.resize(n)
		phase = 0.0
		lp = 0.0
		for i in n:
			var t := float(i) / float(n)
			var sec := float(i) / float(SAMPLE_RATE)
			var f := lerpf(195.0, 62.0, pow(t, 0.55))
			phase += TAU * f / float(SAMPLE_RATE)
			lp = lerpf(lp, randf() * 2.0 - 1.0, 0.30)
			var slam := (sin(phase) * 0.65 + lp * 0.55) * exp(-t * 9.0)
			var metal := (sin(TAU * 840.0 * sec) * 0.5 + sin(TAU * 1310.0 * sec) * 0.35) * exp(-t * 14.0) * 0.45
			var latch2 := sin(TAU * 420.0 * sec) * exp(-absf(t - 0.34) * 38.0) * 0.55
			s[i] = _soft_sat(slam + metal + latch2, 1.7)
		_streams["chest_lock"] = _make_wav(s)

	# 6. relic_claim: 260ms mechanical module lock-in + resonant suit power-up hum
	if not _streams.has("relic_claim"):
		var n := int(SAMPLE_RATE * 0.260)
		var s := PackedFloat32Array()
		s.resize(n)
		phase = 0.0
		hp_prev = 0.0
		for i in n:
			var t := float(i) / float(n)
			var sec := float(i) / float(SAMPLE_RATE)
			var wn := randf() * 2.0 - 1.0
			var hp := wn - hp_prev * 0.80
			hp_prev = wn
			var latch := hp * exp(-t * 26.0) * 0.55
			var f := lerpf(220.0, 440.0, pow(t, 0.65))
			phase += TAU * f / float(SAMPLE_RATE)
			var chord := (sin(phase) * 0.55 + sin(phase * 1.5) * 0.30 + sin(phase * 2.0) * 0.15) * sin(PI * t) * 0.72
			s[i] = _soft_sat(latch + chord, 1.35)
		_streams["relic_claim"] = _make_wav(s)

	# 7. Star Wars Ben Burtt Blasters (per-weapon distinct dispersion & punch)
	_streams["gun_pulse"] = _build_star_wars_blaster(0.145, 2450.0, 185.0, 185.0, 48.0, 26.0, 0.22, 1.75)
	_streams["gun"] = _streams["gun_pulse"]
	_streams["gun_scatter"] = _build_star_wars_blaster(0.210, 1480.0, 105.0, 155.0, 34.0, 17.5, 0.44, 2.25)
	_streams["gun_rail"] = _build_star_wars_blaster(0.275, 3150.0, 230.0, 178.0, 30.0, 14.0, 0.36, 2.10)
	_streams["gun_smg"] = _build_star_wars_blaster(0.105, 2820.0, 275.0, 215.0, 68.0, 34.0, 0.18, 1.65)

	# 8. blaster_impact: 115ms Star Wars plasma wall-hit crack + molten rock sizzle + faint ricochet
	if not _streams.has("blaster_impact"):
		var n := int(SAMPLE_RATE * 0.115)
		var s := PackedFloat32Array()
		s.resize(n)
		phase = 0.0
		hp_prev = 0.0
		lp = 0.0
		for i in n:
			var t := float(i) / float(n)
			var wn := randf() * 2.0 - 1.0
			var hp := wn - hp_prev * 0.88
			hp_prev = wn
			lp = lerpf(lp, wn, 0.22)
			var rf := lerpf(1850.0, 720.0, pow(t, 0.6))
			phase += TAU * rf / float(SAMPLE_RATE)
			var crack := hp * exp(-t * 36.0) * 0.85
			var sizzle := hp * exp(-t * 6.8) * 0.34
			var ricochet := sin(phase) * exp(-t * 9.5) * 0.28
			var thud := lp * exp(-t * 16.0) * 0.45
			s[i] = _soft_sat(crack + sizzle + ricochet + thud, 1.8)
		_streams["blaster_impact"] = _make_wav(s)

	# 9. jump: 90ms GROUNDED heavy EVA boot push-off (dry gravel scuff + low hydraulic thump, ZERO Mario pitch-up!)
	if not _streams.has("jump"):
		var n := int(SAMPLE_RATE * 0.090)
		var s := PackedFloat32Array()
		s.resize(n)
		phase = 0.0
		lp = 0.0
		var lp2 := 0.0
		for i in n:
			var t := float(i) / float(n)
			var f := lerpf(104.0, 46.0, pow(t, 0.65))
			phase += TAU * f / float(SAMPLE_RATE)
			var wn := randf() * 2.0 - 1.0
			lp = lerpf(lp, wn, 0.36)
			lp2 = lerpf(lp2, wn, 0.10)
			var scuff := (lp - lp2) * exp(-t * 10.5) * 0.95
			var thump := sin(phase) * exp(-t * 11.0) * 0.72
			var gear := lp2 * exp(-t * 7.0) * 0.35
			s[i] = _soft_sat((scuff + thump + gear) * minf(t * 45.0, 1.0), 1.55)
		_streams["jump"] = _make_wav(s)

	# 10. wall_kick: 105ms magnetic boot scrape + crisp kinetic push-off thud
	if not _streams.has("wall_kick"):
		var n := int(SAMPLE_RATE * 0.105)
		var s := PackedFloat32Array()
		s.resize(n)
		phase = 0.0
		lp = 0.0
		hp_prev = 0.0
		for i in n:
			var t := float(i) / float(n)
			var f := lerpf(142.0, 56.0, pow(t, 0.55))
			phase += TAU * f / float(SAMPLE_RATE)
			var wn := randf() * 2.0 - 1.0
			var hp := wn - hp_prev * 0.75
			hp_prev = wn
			lp = lerpf(lp, wn, 0.25)
			var scrape := hp * exp(-t * 12.0) * 0.62
			var kick := (sin(phase) * 0.78 + lp * 0.42) * exp(-t * 10.0)
			s[i] = _soft_sat((scrape + kick) * minf(t * 50.0, 1.0), 1.65)
		_streams["wall_kick"] = _make_wav(s)

	# 11. jetpack: 185ms pressurized compressed-gas thruster burst (valve pop + jet hiss + low ignition thump)
	if not _streams.has("jetpack"):
		var n := int(SAMPLE_RATE * 0.185)
		var s := PackedFloat32Array()
		s.resize(n)
		phase = 0.0
		lp = 0.0
		hp_prev = 0.0
		for i in n:
			var t := float(i) / float(n)
			var f := lerpf(118.0, 58.0, t)
			phase += TAU * f / float(SAMPLE_RATE)
			var wn := randf() * 2.0 - 1.0
			var hp := wn - hp_prev * 0.74
			hp_prev = wn
			lp = lerpf(lp, wn, 0.18)
			var valve := hp * exp(-t * 34.0) * 0.65
			var roar := (hp * 0.52 + lp * 0.48) * sin(PI * pow(t, 0.7)) * 0.78
			var ign := sin(phase) * exp(-t * 8.5) * 0.52
			s[i] = _soft_sat(valve + roar + ign, 1.55)
		_streams["jetpack"] = _make_wav(s)

	# 12. jetpack_dash: 215ms heavy tactical booster afterburner ignition
	if not _streams.has("jetpack_dash"):
		var n := int(SAMPLE_RATE * 0.215)
		var s := PackedFloat32Array()
		s.resize(n)
		phase = 0.0
		lp = 0.0
		hp_prev = 0.0
		for i in n:
			var t := float(i) / float(n)
			var f := lerpf(145.0, 42.0, pow(t, 0.55))
			phase += TAU * f / float(SAMPLE_RATE)
			var wn := randf() * 2.0 - 1.0
			var hp := wn - hp_prev * 0.70
			hp_prev = wn
			lp = lerpf(lp, wn, 0.26)
			var boom := sin(phase) * exp(-t * 7.5) * 0.78
			var jet := (hp * 0.45 + lp * 0.65) * exp(-t * 3.8) * minf(t * 28.0, 1.0) * 0.85
			s[i] = _soft_sat(boom + jet, 1.85)
		_streams["jetpack_dash"] = _make_wav(s)

	# 13. footstep: 32ms dry gritty armored boot tap
	if not _streams.has("footstep"):
		var n := int(SAMPLE_RATE * 0.032)
		var s := PackedFloat32Array()
		s.resize(n)
		phase = 0.0
		lp = 0.0
		for i in n:
			var t := float(i) / float(n)
			phase += TAU * lerpf(96.0, 50.0, t) / float(SAMPLE_RATE)
			lp = lerpf(lp, randf() * 2.0 - 1.0, 0.34)
			var env := exp(-t * 9.5) * minf(t * 30.0, 1.0)
			s[i] = _soft_sat((lp * 0.72 + sin(phase) * 0.38) * env, 1.3)
		_streams["footstep"] = _make_wav(s)

	# 14. enemy_hit: 62ms gritty plasma sear + weighted armored impact thud
	if not _streams.has("enemy_hit"):
		var n := int(SAMPLE_RATE * 0.062)
		var s := PackedFloat32Array()
		s.resize(n)
		phase = 0.0
		hp_prev = 0.0
		for i in n:
			var t := float(i) / float(n)
			phase += TAU * lerpf(185.0, 58.0, pow(t, 0.6)) / float(SAMPLE_RATE)
			var wn := randf() * 2.0 - 1.0
			var hp := wn - hp_prev * 0.82
			hp_prev = wn
			var thud := sin(phase) * exp(-t * 10.5) * 0.75
			var sear := hp * exp(-t * 16.0) * 0.58
			s[i] = _soft_sat(thud + sear, 1.7)
		_streams["enemy_hit"] = _make_wav(s)

	# 15. crit_hit: 110ms armor-breaching resonant crack + heavy plasma crunch
	if not _streams.has("crit_hit"):
		var n := int(SAMPLE_RATE * 0.110)
		var s := PackedFloat32Array()
		s.resize(n)
		phase = 0.0
		var ph_hi := 0.0
		hp_prev = 0.0
		for i in n:
			var t := float(i) / float(n)
			phase += TAU * lerpf(210.0, 52.0, pow(t, 0.55)) / float(SAMPLE_RATE)
			ph_hi += TAU * lerpf(1520.0, 480.0, t) / float(SAMPLE_RATE)
			var wn := randf() * 2.0 - 1.0
			var hp := wn - hp_prev * 0.85
			hp_prev = wn
			var crunch := hp * exp(-t * 18.0) * 0.78
			var punch := sin(phase) * exp(-t * 8.5) * 0.72
			var ring := sin(ph_hi) * exp(-t * 12.0) * 0.36
			s[i] = _soft_sat(crunch + punch + ring, 2.0)
		_streams["crit_hit"] = _make_wav(s)

	# 16. explosion: 340ms deep grounded seismic plasma detonation
	if not _streams.has("explosion"):
		var n := int(SAMPLE_RATE * 0.340)
		var s := PackedFloat32Array()
		s.resize(n)
		phase = 0.0
		lp = 0.0
		for i in n:
			var t := float(i) / float(n)
			phase += TAU * lerpf(112.0, 24.0, pow(t, 0.5)) / float(SAMPLE_RATE)
			var wn := randf() * 2.0 - 1.0
			lp = lerpf(lp, wn, lerpf(0.35, 0.08, t))
			var sub := sin(phase) * exp(-t * 4.5) * 0.85
			var roar := lp * exp(-t * 3.4) * 0.90
			var crack := wn * exp(-t * 35.0) * 0.65
			s[i] = _soft_sat(sub + roar + crack, 2.15)
		_streams["explosion"] = _make_wav(s)

	# 17. drop_launch: 480ms orbital drop-pod clamp release + thruster ignition roar
	if not _streams.has("drop_launch"):
		var n := int(SAMPLE_RATE * 0.480)
		var s := PackedFloat32Array()
		s.resize(n)
		phase = 0.0
		lp = 0.0
		hp_prev = 0.0
		for i in n:
			var t := float(i) / float(n)
			var sec := float(i) / float(SAMPLE_RATE)
			var f := lerpf(78.0, 265.0, pow(t, 0.85))
			phase += TAU * f / float(SAMPLE_RATE)
			var wn := randf() * 2.0 - 1.0
			var hp := wn - hp_prev * 0.72
			hp_prev = wn
			lp = lerpf(lp, wn, lerpf(0.12, 0.38, t))
			var clamp_clunk := (sin(TAU * 320.0 * sec) + hp * 0.7) * exp(-t * 28.0) * 0.75
			var thruster := (lp * 0.70 + sin(phase) * 0.42 + hp * 0.25) * sin(PI * pow(t, 0.65)) * 0.88
			s[i] = _soft_sat(clamp_clunk + thruster, 1.8)
		_streams["drop_launch"] = _make_wav(s)

	# 18. drop_impact: 420ms massive orbital touchdown slam + debris crunch + steam vent
	if not _streams.has("drop_impact"):
		var n := int(SAMPLE_RATE * 0.420)
		var s := PackedFloat32Array()
		s.resize(n)
		phase = 0.0
		lp = 0.0
		hp_prev = 0.0
		for i in n:
			var t := float(i) / float(n)
			var sec := float(i) / float(SAMPLE_RATE)
			phase += TAU * lerpf(132.0, 26.0, pow(t, 0.48)) / float(SAMPLE_RATE)
			var wn := randf() * 2.0 - 1.0
			var hp := wn - hp_prev * 0.82
			hp_prev = wn
			lp = lerpf(lp, wn, 0.16)
			var boom := sin(phase) * exp(-t * 5.2) * 0.95
			var clang := (sin(TAU * 410.0 * sec) * 0.45 + sin(TAU * 715.0 * sec) * 0.25) * exp(-t * 14.0) * 0.55
			var debris := lp * exp(-t * 5.8) * 0.72
			var steam := hp * maxf(0.0, t - 0.12) * exp(-t * 4.2) * 0.75
			s[i] = _soft_sat(boom + clang + debris + steam, 2.2)
		_streams["drop_impact"] = _make_wav(s)

	# 19. golem_attack: 230ms heavy seismic stone slam
	if not _streams.has("golem_attack"):
		var n := int(SAMPLE_RATE * 0.230)
		var s := PackedFloat32Array()
		s.resize(n)
		phase = 0.0
		lp = 0.0
		for i in n:
			var t := float(i) / float(n)
			phase += TAU * lerpf(128.0, 38.0, pow(t, 0.55)) / float(SAMPLE_RATE)
			lp = lerpf(lp, randf() * 2.0 - 1.0, 0.22)
			s[i] = _soft_sat((sin(phase) * 0.75 + lp * 0.55) * exp(-t * 4.6), 1.9)
		_streams["golem_attack"] = _make_wav(s)

	# 20. slime_attack: 120ms heavy wet organic splatter/lunge (less cartoony bounce)
	if not _streams.has("slime_attack"):
		var n := int(SAMPLE_RATE * 0.120)
		var s := PackedFloat32Array()
		s.resize(n)
		phase = 0.0
		lp = 0.0
		for i in n:
			var t := float(i) / float(n)
			phase += TAU * lerpf(170.0, 78.0, t) / float(SAMPLE_RATE)
			lp = lerpf(lp, randf() * 2.0 - 1.0, 0.30)
			s[i] = _soft_sat((sin(phase) * 0.55 + lp * 0.62) * exp(-t * 6.5) * minf(t * 25.0, 1.0), 1.5)
		_streams["slime_attack"] = _make_wav(s)

	# 21. player_death: 760ms visor crack + gritty suit reactor shutdown + static hiss
	if not _streams.has("player_death"):
		var n := int(SAMPLE_RATE * 0.760)
		var s := PackedFloat32Array()
		s.resize(n)
		phase = 0.0
		lp = 0.0
		hp_prev = 0.0
		for i in n:
			var t := float(i) / float(n)
			phase += TAU * lerpf(240.0, 36.0, pow(t, 0.72)) / float(SAMPLE_RATE)
			var wn := randf() * 2.0 - 1.0
			var hp := wn - hp_prev * 0.84
			hp_prev = wn
			lp = lerpf(lp, wn, 0.16)
			var crack := hp * exp(-t * 32.0) * 0.85
			var groan := (sin(phase) * 0.68 + sin(phase * 1.51) * 0.22 + lp * 0.36) * exp(-t * 2.5)
			var static_hiss := hp * exp(-t * 3.8) * 0.18
			s[i] = _soft_sat(crack + groan + static_hiss, 1.9)
		_streams["player_death"] = _make_wav(s)


func _build_ambience_streams() -> void:
	var n := SAMPLE_RATE * 2
	# Cavern: deep low air + subtle water-drip resonance
	var s_cav := PackedFloat32Array()
	s_cav.resize(n)
	var lp := 0.0
	for i in n:
		var sec := float(i) / float(SAMPLE_RATE)
		lp = lerpf(lp, randf() * 2.0 - 1.0, 0.04)
		var air := lp * 0.45 + sin(TAU * 52.0 * sec) * 0.12
		var drip_t := fmod(sec, 1.0)
		var drip := sin(TAU * lerpf(980.0, 1420.0, minf(drip_t * 12.0, 1.0)) * sec) * exp(-drip_t * 26.0) * 0.25 if sec > 0.7 else 0.0
		s_cav[i] = clampf(air + drip, -1.0, 1.0)
	_ambience_streams["cavern"] = _make_wav(s_cav, true)

	# Forest: gentle outdoor breeze/wind filter
	var s_for := PackedFloat32Array()
	s_for.resize(n)
	lp = 0.0
	for i in n:
		var sec := float(i) / float(SAMPLE_RATE)
		lp = lerpf(lp, randf() * 2.0 - 1.0, 0.07)
		var swell := 0.55 + 0.35 * sin(TAU * 0.5 * sec)
		s_for[i] = clampf(lp * swell * 0.6, -1.0, 1.0)
	_ambience_streams["forest"] = _make_wav(s_for, true)

	# Lab: low starship/reactor hum (65Hz + 130Hz subtle pulse)
	var s_lab := PackedFloat32Array()
	s_lab.resize(n)
	for i in n:
		var sec := float(i) / float(SAMPLE_RATE)
		var pulse := 0.8 + 0.2 * sin(TAU * 1.5 * sec)
		s_lab[i] = (sin(TAU * 65.0 * sec) * 0.55 + sin(TAU * 130.0 * sec) * 0.25) * pulse * 0.5
	_ambience_streams["lab"] = _make_wav(s_lab, true)

	# Hub: soft bridge hum
	var s_hub := PackedFloat32Array()
	s_hub.resize(n)
	for i in n:
		var sec := float(i) / float(SAMPLE_RATE)
		s_hub[i] = (sin(TAU * 58.0 * sec) * 0.45 + sin(TAU * 116.0 * sec) * 0.18) * 0.45
	_ambience_streams["hub"] = _make_wav(s_hub, true)


func _exit_tree() -> void:
	stop_all_music()
	if is_instance_valid(_ambience_player):
		_ambience_player.stop()
		_ambience_player.stream = null
	for p in _pool:
		if is_instance_valid(p):
			p.stop()
			p.stream = null
	if is_instance_valid(_main_music):
		_main_music.stream = null
	if is_instance_valid(_boss_music):
		_boss_music.stream = null
	_streams.clear()
	_ambience_streams.clear()
