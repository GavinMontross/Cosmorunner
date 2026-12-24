extends Node
## Consolidated AudioManager autoload:
## - Separate "Music" and "SFX" buses routed to "Master"
## - 12-channel SFX pool + procedural 16-bit PCM AudioStreamWAV synth foley/UI
## - Coin combo pitch escalation, music crossfading & ducking
## - Automatic BaseButton hover/click wiring + looping planet ambience

const SFX_CONFIG := {
	"hurt": {"path": "res://Assets/Sounds/MJGrunt.mp3", "db": -8.0, "pitch": 1.0},
	"gun": {"path": "res://Assets/Sounds/RPGEssentials/12_Player_Movement_SFX/56_Attack_03.wav", "db": -1.0, "pitch": 1.4},
	"jetpack": {"path": "res://Assets/Sounds/HalftoneSFX/HALFTONE SFX Pack LITE/Gameplay/3. Movement/Jump_12.wav", "db": -27.5, "pitch": 1.0},
	"jetpack_dash": {"path": "res://Assets/Sounds/HalftoneSFX/HALFTONE SFX Pack LITE/Gameplay/4. Impact/Blast_3.wav", "db": -24.5, "pitch": 1.0},
	"jump": {"path": "res://Assets/Sounds/HalftoneSFX/HALFTONE SFX Pack LITE/Gameplay/3. Movement/Jump_2.wav", "db": -26.0, "pitch": 1.0},
	"footstep": {"path": "res://Assets/Sounds/HalftoneSFX/HALFTONE SFX Pack LITE/Gameplay/3. Movement/Steps_1.wav", "db": -33.0, "pitch": 1.0},
	"land": {"path": "res://Assets/Sounds/RPGEssentials/12_Player_Movement_SFX/45_Landing_01.wav", "db": -4.0, "pitch": 1.0},
	"enemy_hit": {"path": "res://Assets/Sounds/HalftoneSFX/HALFTONE SFX Pack LITE/Gameplay/4. Impact/Hit_2.wav", "db": -26.5, "pitch": 1.0},
	"crit_hit": {"path": "res://Assets/Sounds/HalftoneSFX/HALFTONE SFX Pack LITE/Gameplay/4. Impact/Slash_1.wav", "db": -21.5, "pitch": 1.0},
	"shield_deflect": {"path": "res://Assets/Sounds/RPGEssentials/10_Battle_SFX/39_Block_03.wav", "db": -2.0, "pitch": 1.0},
	"crate_break": {"path": "res://Assets/Sounds/RPGEssentials/8_Atk_Magic_SFX/30_Earth_02.wav", "db": -12.0, "pitch": 1.0},
	"coin_pickup": {"path": "res://Assets/Sounds/HalftoneSFX/HALFTONE SFX Pack LITE/Gameplay/5. Collectibles/Collectibles_2.wav", "db": -26.0, "pitch": 1.0},
	"chest_open": {"path": "res://Assets/Sounds/RPGEssentials/10_UI_Menu_SFX/079_Buy_sell_01.wav", "db": -6.0, "pitch": 1.0},
	"relic_claim": {"path": "res://Assets/Sounds/HalftoneSFX/HALFTONE SFX Pack LITE/Gameplay/6. Bullets & Powerups/Powerup_4.wav", "db": -23.5, "pitch": 1.0},
	"portal_unlock": {"path": "res://Assets/Sounds/RPGEssentials/12_Player_Movement_SFX/88_Teleport_02.wav", "db": -2.0, "pitch": 1.0},
	"player_death": {"path": "res://Assets/Sounds/HalftoneSFX/HALFTONE SFX Pack LITE/Gameplay/2. Loose/Loose_3.wav", "db": -20.0, "pitch": 1.0},
	"bat_attack": {"path": "res://Assets/Sounds/RPGEssentials/10_Battle_SFX/03_Claw_03.wav", "db": -5.0, "pitch": 1.0},
	"golem_attack": {"path": "res://Assets/Sounds/HalftoneSFX/HALFTONE SFX Pack LITE/Gameplay/4. Impact/Blast_8.wav", "db": -25.5, "pitch": 1.0},
	"skull_attack": {"path": "res://Assets/Sounds/RPGEssentials/8_Atk_Magic_SFX/04_Fire_explosion_04_medium.wav", "db": -7.0, "pitch": 1.0},
	"slime_attack": {"path": "res://Assets/Sounds/HalftoneSFX/HALFTONE SFX Pack LITE/Gameplay/3. Movement/Bounce_2.wav", "db": -26.5, "pitch": 1.0},
	"ui_hover": {"path": "res://Assets/Sounds/HalftoneSFX/HALFTONE SFX Pack LITE/UI/1. Buttons/Button_3.wav", "db": -28.0, "pitch": 1.0},
	"ui_click": {"path": "res://Assets/Sounds/HalftoneSFX/HALFTONE SFX Pack LITE/UI/1. Buttons/Button_1.wav", "db": -22.0, "pitch": 1.0},
	"ui_error": {"path": "res://Assets/Sounds/RPGEssentials/10_UI_Menu_SFX/033_Denied_03.wav", "db": -9.0, "pitch": 1.0},
	"lightning": {"path": "res://Assets/Sounds/RPGEssentials/8_Atk_Magic_SFX/18_Thunder_02.wav", "db": -4.0, "pitch": 1.1},
	"explosion": {"path": "res://Assets/Sounds/HalftoneSFX/HALFTONE SFX Pack LITE/Gameplay/4. Impact/Blast_11.wav", "db": -24.0, "pitch": 1.0},
	"enemy_death": {"path": "res://Assets/Sounds/RPGEssentials/10_Battle_SFX/69_Enemy_death_01.wav", "db": -4.0, "pitch": 1.05},
	"pause_open": {"path": "res://Assets/Sounds/RPGEssentials/10_UI_Menu_SFX/092_Pause_04.wav", "db": -13.0, "pitch": 1.0},
	"pause_close": {"path": "res://Assets/Sounds/RPGEssentials/10_UI_Menu_SFX/098_Unpause_04.wav", "db": -8.0, "pitch": 1.0},
}

const SFX_MIN_GAP_MS := {
	"enemy_hit": 45,
	"crit_hit": 45,
	"coin_pickup": 45,
	"explosion": 65,
	"lightning": 65,
	"footstep": 75,
	"crate_break": 50,
	"gun": 30,
}
const DEFAULT_SFX_GAP_MS := 25

const POOL_SIZE := 12
const SAMPLE_RATE := 22050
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


func _build_synth_streams() -> void:
	# 1. ui_hover: 45ms clean high-tech blip (880Hz -> 1120Hz)
	var phase := 0.0
	if not _streams.has("ui_hover"):
		var n_hover := int(SAMPLE_RATE * 0.045)
		var s_hover := PackedFloat32Array()
		s_hover.resize(n_hover)
		phase = 0.0
		for i in n_hover:
			var t := float(i) / float(n_hover)
			var freq := lerpf(880.0, 1120.0, t)
			phase += TAU * freq / float(SAMPLE_RATE)
			var env := sin(PI * t) * (1.0 - t * 0.35)
			s_hover[i] = (sin(phase) * 0.7 + (2.0 * absf(fmod(phase / TAU, 1.0) * 2.0 - 1.0) - 1.0) * 0.3) * env * 0.65
		_streams["ui_hover"] = _make_wav(s_hover)

	# 2. ui_click: 65ms tactile confirm (520Hz -> 780Hz)
	if not _streams.has("ui_click"):
		var n_click := int(SAMPLE_RATE * 0.065)
		var s_click := PackedFloat32Array()
		s_click.resize(n_click)
		phase = 0.0
		for i in n_click:
			var t := float(i) / float(n_click)
			var freq := lerpf(520.0, 780.0, minf(t * 2.0, 1.0))
			phase += TAU * freq / float(SAMPLE_RATE)
			var env := pow(1.0 - t, 1.8)
			s_click[i] = sin(phase) * env * 0.75
		_streams["ui_click"] = _make_wav(s_click)

	# 3. ui_error: 140ms double-buzz (165Hz -> 130Hz)
	if not _streams.has("ui_error"):
		var n_err := int(SAMPLE_RATE * 0.140)
		var s_err := PackedFloat32Array()
		s_err.resize(n_err)
		phase = 0.0
		for i in n_err:
			var t := float(i) / float(n_err)
			var freq := 165.0 if t < 0.48 else 130.0
			phase += TAU * freq / float(SAMPLE_RATE)
			var pulse_gate := 1.0 if (t < 0.42 or t > 0.52) else 0.1
			var saw := 2.0 * fmod(phase / TAU, 1.0) - 1.0
			var env := (1.0 - t) * pulse_gate
			s_err[i] = (saw * 0.55 + sin(phase) * 0.45) * env * 0.65
		_streams["ui_error"] = _make_wav(s_err)

	# 4. coin_pickup: 110ms metallic chime (1318Hz + 1975Hz)
	if not _streams.has("coin_pickup"):
		var n_coin := int(SAMPLE_RATE * 0.110)
		var s_coin := PackedFloat32Array()
		s_coin.resize(n_coin)
		for i in n_coin:
			var t := float(i) / float(n_coin)
			var sec := float(i) / float(SAMPLE_RATE)
			var env := exp(-t * 5.2) * minf(t * 20.0, 1.0)
			s_coin[i] = (sin(TAU * 1318.5 * sec) * 0.6 + sin(TAU * 1975.5 * sec) * 0.4) * env * 0.8
		_streams["coin_pickup"] = _make_wav(s_coin)

	# 5. chest_open: 260ms mechanical latch + rising shimmer
	if not _streams.has("chest_open"):
		var n_chest := int(SAMPLE_RATE * 0.260)
		var s_chest := PackedFloat32Array()
		s_chest.resize(n_chest)
		phase = 0.0
		for i in n_chest:
			var t := float(i) / float(n_chest)
			var sec := float(i) / float(SAMPLE_RATE)
			var latch := (randf() * 2.0 - 1.0) * exp(-t * 28.0) * 0.7
			var freq := lerpf(320.0, 960.0, t)
			phase += TAU * freq / float(SAMPLE_RATE)
			var shimmer := (sin(phase) * 0.65 + sin(TAU * freq * 1.5 * sec) * 0.35) * sin(PI * t) * 0.6
			s_chest[i] = clampf(latch + shimmer, -1.0, 1.0)
		_streams["chest_open"] = _make_wav(s_chest)

	# 6. relic_claim: 320ms 4-note sci-fi arpeggio (523 -> 659 -> 784 -> 1046Hz)
	if not _streams.has("relic_claim"):
		var n_rel := int(SAMPLE_RATE * 0.320)
		var s_rel := PackedFloat32Array()
		s_rel.resize(n_rel)
		var notes := [523.25, 659.25, 783.99, 1046.5]
		for i in n_rel:
			var t := float(i) / float(n_rel)
			var sec := float(i) / float(SAMPLE_RATE)
			var note_idx := mini(int(t * 4.0), 3)
			var local_t := fmod(t * 4.0, 1.0)
			var freq: float = notes[note_idx]
			var env := exp(-local_t * 2.5) * (1.0 - t * 0.35)
			s_rel[i] = (sin(TAU * freq * sec) * 0.7 + sin(TAU * freq * 2.0 * sec) * 0.3) * env * 0.75
		_streams["relic_claim"] = _make_wav(s_rel)

	# 7. portal_unlock: 360ms resonant sci-fi warp gate chime
	if not _streams.has("portal_unlock"):
		var n_port := int(SAMPLE_RATE * 0.360)
		var s_port := PackedFloat32Array()
		s_port.resize(n_port)
		for i in n_port:
			var t := float(i) / float(n_port)
			var sec := float(i) / float(SAMPLE_RATE)
			var env := sin(PI * t) * (1.0 - t * 0.2)
			s_port[i] = (sin(TAU * 440.0 * sec) + sin(TAU * 659.25 * sec) * 0.75 + sin(TAU * 880.0 * sec) * 0.5) * 0.36 * env
		_streams["portal_unlock"] = _make_wav(s_port)

	# 7b. gun: 85ms crisp sci-fi pulse blaster
	if not _streams.has("gun"):
		var n_gun := int(SAMPLE_RATE * 0.085)
		var s_gun := PackedFloat32Array()
		s_gun.resize(n_gun)
		phase = 0.0
		var sub_phase := 0.0
		for i in n_gun:
			var t := float(i) / float(n_gun)
			var freq := lerpf(1180.0, 220.0, pow(t, 0.55))
			var sub_f := lerpf(185.0, 72.0, t)
			phase += TAU * freq / float(SAMPLE_RATE)
			sub_phase += TAU * sub_f / float(SAMPLE_RATE)
			var click := (randf() * 2.0 - 1.0) * exp(-t * 32.0) * 0.45
			var env := exp(-t * 5.8)
			s_gun[i] = clampf((sin(phase) * 0.65 + sin(sub_phase) * 0.35) * env + click, -1.0, 1.0)
		_streams["gun"] = _make_wav(s_gun)

	# 7c. jetpack: 160ms compressed plasma-thruster burst
	if not _streams.has("jetpack"):
		var n_jet := int(SAMPLE_RATE * 0.160)
		var s_jet := PackedFloat32Array()
		s_jet.resize(n_jet)
		var jet_lp := 0.0
		for i in n_jet:
			var t := float(i) / float(n_jet)
			var sec := float(i) / float(SAMPLE_RATE)
			jet_lp = lerpf(jet_lp, randf() * 2.0 - 1.0, 0.22)
			var env := sin(PI * t)
			s_jet[i] = clampf((jet_lp * 0.72 + sin(TAU * 112.0 * sec) * 0.28) * env * 0.85, -1.0, 1.0)
		_streams["jetpack"] = _make_wav(s_jet)

	# 7d. jetpack_dash: 180ms sweeping hyper-boost whoosh
	if not _streams.has("jetpack_dash"):
		var n_dash := int(SAMPLE_RATE * 0.180)
		var s_dash := PackedFloat32Array()
		s_dash.resize(n_dash)
		phase = 0.0
		var dash_lp := 0.0
		for i in n_dash:
			var t := float(i) / float(n_dash)
			var freq := lerpf(220.0, 680.0, t * 2.0) if t < 0.45 else lerpf(680.0, 190.0, (t - 0.45) / 0.55)
			phase += TAU * freq / float(SAMPLE_RATE)
			dash_lp = lerpf(dash_lp, randf() * 2.0 - 1.0, 0.32)
			var env := exp(-t * 3.8) * minf(t * 16.0, 1.0)
			s_dash[i] = clampf((sin(phase) * 0.48 + dash_lp * 0.52) * env * 0.9, -1.0, 1.0)
		_streams["jetpack_dash"] = _make_wav(s_dash)

	# 7e. jump: 110ms springy EVA-boot boost
	if not _streams.has("jump"):
		var n_jmp := int(SAMPLE_RATE * 0.110)
		var s_jmp := PackedFloat32Array()
		s_jmp.resize(n_jmp)
		phase = 0.0
		for i in n_jmp:
			var t := float(i) / float(n_jmp)
			var freq := lerpf(240.0, 580.0, pow(t, 0.7))
			phase += TAU * freq / float(SAMPLE_RATE)
			var puff := (randf() * 2.0 - 1.0) * exp(-t * 18.0) * 0.25
			s_jmp[i] = clampf(sin(phase) * exp(-t * 4.5) * 0.78 + puff, -1.0, 1.0)
		_streams["jump"] = _make_wav(s_jmp)

	# 7f. bat_attack: 130ms sharp sonic wing-swoop
	if not _streams.has("bat_attack"):
		var n_bat := int(SAMPLE_RATE * 0.130)
		var s_bat := PackedFloat32Array()
		s_bat.resize(n_bat)
		phase = 0.0
		var bat_lp := 0.0
		for i in n_bat:
			var t := float(i) / float(n_bat)
			var freq := lerpf(640.0, 300.0, t)
			phase += TAU * freq / float(SAMPLE_RATE)
			bat_lp = lerpf(bat_lp, randf() * 2.0 - 1.0, 0.35)
			var env := sin(PI * t)
			s_bat[i] = clampf((bat_lp * 0.65 + sin(phase) * 0.35) * env * 0.8, -1.0, 1.0)
		_streams["bat_attack"] = _make_wav(s_bat)

	# 7g. golem_attack: 220ms heavy seismic rock slam
	if not _streams.has("golem_attack"):
		var n_gol := int(SAMPLE_RATE * 0.220)
		var s_gol := PackedFloat32Array()
		s_gol.resize(n_gol)
		phase = 0.0
		var gol_lp := 0.0
		for i in n_gol:
			var t := float(i) / float(n_gol)
			var freq := lerpf(135.0, 42.0, pow(t, 0.6))
			phase += TAU * freq / float(SAMPLE_RATE)
			gol_lp = lerpf(gol_lp, randf() * 2.0 - 1.0, 0.25)
			var env := exp(-t * 4.2)
			s_gol[i] = clampf((sin(phase) * 0.7 + gol_lp * 0.45) * env, -1.0, 1.0)
		_streams["golem_attack"] = _make_wav(s_gol)

	# 7h. skull_attack: 170ms eerie arcane flame cast
	if not _streams.has("skull_attack"):
		var n_sku := int(SAMPLE_RATE * 0.170)
		var s_sku := PackedFloat32Array()
		s_sku.resize(n_sku)
		phase = 0.0
		var sku_lp := 0.0
		for i in n_sku:
			var t := float(i) / float(n_sku)
			var freq := lerpf(540.0, 280.0, t)
			phase += TAU * freq / float(SAMPLE_RATE)
			sku_lp = lerpf(sku_lp, randf() * 2.0 - 1.0, 0.38)
			var env := sin(PI * t) * (1.0 - t * 0.25)
			s_sku[i] = clampf((sin(phase) * 0.55 + sin(phase * 1.49) * 0.25 + sku_lp * 0.35) * env * 0.8, -1.0, 1.0)
		_streams["skull_attack"] = _make_wav(s_sku)

	# 7i. slime_attack: 115ms wet elastic bounce/squelch
	if not _streams.has("slime_attack"):
		var n_sli := int(SAMPLE_RATE * 0.115)
		var s_sli := PackedFloat32Array()
		s_sli.resize(n_sli)
		phase = 0.0
		for i in n_sli:
			var t := float(i) / float(n_sli)
			var freq := lerpf(210.0, 540.0, t * 2.0) if t < 0.4 else lerpf(540.0, 310.0, (t - 0.4) / 0.6)
			phase += TAU * freq / float(SAMPLE_RATE)
			var env := exp(-t * 4.5) * minf(t * 18.0, 1.0)
			s_sli[i] = sin(phase) * env * 0.82
		_streams["slime_attack"] = _make_wav(s_sli)

	# 7j. player_death: 750ms dramatic suit power-down
	if not _streams.has("player_death"):
		var n_die := int(SAMPLE_RATE * 0.750)
		var s_die := PackedFloat32Array()
		s_die.resize(n_die)
		phase = 0.0
		var die_lp := 0.0
		for i in n_die:
			var t := float(i) / float(n_die)
			var freq := lerpf(420.0, 52.0, pow(t, 0.75))
			phase += TAU * freq / float(SAMPLE_RATE)
			die_lp = lerpf(die_lp, randf() * 2.0 - 1.0, 0.20)
			var env := exp(-t * 2.6)
			s_die[i] = clampf((sin(phase) * 0.65 + die_lp * 0.35) * env * 0.85, -1.0, 1.0)
		_streams["player_death"] = _make_wav(s_die)

	# 8. shield_deflect: 120ms FM metallic ricochet ping (1480Hz -> 920Hz)
	if not _streams.has("shield_deflect"):
		var n_shd := int(SAMPLE_RATE * 0.120)
		var s_shd := PackedFloat32Array()
		s_shd.resize(n_shd)
		phase = 0.0
		for i in n_shd:
			var t := float(i) / float(n_shd)
			var sec := float(i) / float(SAMPLE_RATE)
			var freq := lerpf(1480.0, 920.0, t)
			var mod := sin(TAU * 370.0 * sec) * 2.2 * (1.0 - t)
			phase += TAU * freq / float(SAMPLE_RATE)
			var env := exp(-t * 6.5)
			s_shd[i] = sin(phase + mod) * env * 0.85
		_streams["shield_deflect"] = _make_wav(s_shd)

	# 9. crit_hit: 95ms crisp high-impact slash/snap
	if not _streams.has("crit_hit"):
		var n_crit := int(SAMPLE_RATE * 0.095)
		var s_crit := PackedFloat32Array()
		s_crit.resize(n_crit)
		phase = 0.0
		for i in n_crit:
			var t := float(i) / float(n_crit)
			var freq := lerpf(1240.0, 310.0, t)
			phase += TAU * freq / float(SAMPLE_RATE)
			var snap := (randf() * 2.0 - 1.0) * exp(-t * 18.0) * 0.55
			s_crit[i] = clampf(snap + sin(phase) * exp(-t * 8.0) * 0.7, -1.0, 1.0)
		_streams["crit_hit"] = _make_wav(s_crit)

	# 10. footstep: 32ms soft filtered noise tap
	var lp := 0.0
	if not _streams.has("footstep"):
		var n_step := int(SAMPLE_RATE * 0.032)
		var s_step := PackedFloat32Array()
		s_step.resize(n_step)
		lp = 0.0
		for i in n_step:
			var t := float(i) / float(n_step)
			lp = lerpf(lp, randf() * 2.0 - 1.0, 0.25)
			var env := sin(PI * t) * (1.0 - t)
			s_step[i] = lp * env * 0.8
		_streams["footstep"] = _make_wav(s_step)

	# 11. land: 55ms soft weighted boot thud (140Hz -> 55Hz)
	if not _streams.has("land"):
		var n_land := int(SAMPLE_RATE * 0.055)
		var s_land := PackedFloat32Array()
		s_land.resize(n_land)
		phase = 0.0
		lp = 0.0
		for i in n_land:
			var t := float(i) / float(n_land)
			var freq := lerpf(140.0, 55.0, t)
			phase += TAU * freq / float(SAMPLE_RATE)
			lp = lerpf(lp, randf() * 2.0 - 1.0, 0.18)
			var env := exp(-t * 7.5)
			s_land[i] = (sin(phase) * 0.75 + lp * 0.25) * env * 0.85
		_streams["land"] = _make_wav(s_land)

	# 12. enemy_hit: 45ms snappy punch/thwack
	if not _streams.has("enemy_hit"):
		var n_ehit := int(SAMPLE_RATE * 0.045)
		var s_ehit := PackedFloat32Array()
		s_ehit.resize(n_ehit)
		phase = 0.0
		for i in n_ehit:
			var t := float(i) / float(n_ehit)
			var freq := lerpf(320.0, 110.0, t)
			phase += TAU * freq / float(SAMPLE_RATE)
			var pop := (randf() * 2.0 - 1.0) * exp(-t * 22.0) * 0.45
			s_ehit[i] = clampf((sin(phase) * exp(-t * 10.0) * 0.7) + pop, -1.0, 1.0)
		_streams["enemy_hit"] = _make_wav(s_ehit)

	# 13. crate_break: 110ms woody crunch/splinter burst
	if not _streams.has("crate_break"):
		var n_brk := int(SAMPLE_RATE * 0.110)
		var s_brk := PackedFloat32Array()
		s_brk.resize(n_brk)
		lp = 0.0
		for i in n_brk:
			var t := float(i) / float(n_brk)
			var sec := float(i) / float(SAMPLE_RATE)
			lp = lerpf(lp, randf() * 2.0 - 1.0, 0.45)
			var thump := sin(TAU * lerpf(210.0, 75.0, t) * sec) * exp(-t * 11.0) * 0.55
			var crack := lp * exp(-t * 9.0) * 0.65
			s_brk[i] = clampf(thump + crack, -1.0, 1.0)
		_streams["crate_break"] = _make_wav(s_brk)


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
