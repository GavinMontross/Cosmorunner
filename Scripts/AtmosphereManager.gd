extends Node
## Automatically upgrades every CosmoRunner level with:
## 1) 5 distinct multi-layer Cave Parallax biomes + seamless space Hub (with solid void-proof backdrop)
## 2) Merged rectangular LightOccluder2Ds (<40 per room) + 1 shadowed WeaponFlashlight (fast FPS)
## 3) Annatar-inspired inverse-distance additive volumetric halos
## 4) Crisp pixel-aligned WoodPlatform bridges on Layer 4 (OneWayPlatforms)
## 5) Proximity pop-in enemy spawning

const BIOMES := {
	"water_cave": {
		"layers": [
			"res://Assets/NewCaveAssets/BackgroundCave/01 bg.png",
			"res://Assets/NewCaveAssets/BackgroundCave/02 bg2.png",
			"res://Assets/NewCaveAssets/BackgroundCave/03 water.png",
			"res://Assets/NewCaveAssets/BackgroundCave/04 rocksback.png",
			"res://Assets/NewCaveAssets/BackgroundCave/05 rocksfront.png",
		],
		"scale": Vector2(2.0, 2.0),
		"bg_fill": Color(0.03, 0.05, 0.09, 1.0),
		"ambient": Color(0.58, 0.66, 0.80, 1.0),
		"tile_tint": Color(0.88, 0.96, 1.05, 1.0),
	},
	"crystal_indigo": {
		"layers": [
			"res://Assets/NewCaveAssets/CrystalCave/PNG/background 1/Plan 1.png",
			"res://Assets/NewCaveAssets/CrystalCave/PNG/background 1/Plan 2.png",
			"res://Assets/NewCaveAssets/CrystalCave/PNG/background 1/Plan 3.png",
			"res://Assets/NewCaveAssets/CrystalCave/PNG/background 1/Plan 4.png",
			"res://Assets/NewCaveAssets/CrystalCave/PNG/background 1/Plan 5.png",
		],
		"scale": Vector2(1.0, 1.0),
		"bg_fill": Color(0.03, 0.03, 0.08, 1.0),
		"ambient": Color(0.62, 0.62, 0.82, 1.0),
		"tile_tint": Color(0.92, 0.94, 1.08, 1.0),
	},
	"crystal_emerald": {
		"layers": [
			"res://Assets/NewCaveAssets/CrystalCave/PNG/background 2/Plan 1.png",
			"res://Assets/NewCaveAssets/CrystalCave/PNG/background 2/Plan 2.png",
			"res://Assets/NewCaveAssets/CrystalCave/PNG/background 2/Plan 3.png",
			"res://Assets/NewCaveAssets/CrystalCave/PNG/background 2/Plan 4.png",
		],
		"scale": Vector2(1.0, 1.0),
		"bg_fill": Color(0.02, 0.06, 0.06, 1.0),
		"ambient": Color(0.58, 0.74, 0.70, 1.0),
		"tile_tint": Color(0.88, 1.04, 0.94, 1.0),
	},
	"crystal_amethyst": {
		"layers": [
			"res://Assets/NewCaveAssets/CrystalCave/PNG/background 3/Plan 1.png",
			"res://Assets/NewCaveAssets/CrystalCave/PNG/background 3/Plan 2.png",
			"res://Assets/NewCaveAssets/CrystalCave/PNG/background 3/Plan 3.png",
			"res://Assets/NewCaveAssets/CrystalCave/PNG/background 3/Plan 4.png",
		],
		"scale": Vector2(1.0, 1.0),
		"bg_fill": Color(0.05, 0.02, 0.08, 1.0),
		"ambient": Color(0.68, 0.58, 0.80, 1.0),
		"tile_tint": Color(1.02, 0.88, 1.08, 1.0),
	},
	"crystal_crimson": {
		"layers": [
			"res://Assets/NewCaveAssets/CrystalCave/PNG/background 4/Plan 1.png",
			"res://Assets/NewCaveAssets/CrystalCave/PNG/background 4/Plan 2.png",
			"res://Assets/NewCaveAssets/CrystalCave/PNG/background 4/Plan 3.png",
			"res://Assets/NewCaveAssets/CrystalCave/PNG/background 4/Plan 4.png",
			"res://Assets/NewCaveAssets/CrystalCave/PNG/background 4/Plan 5.png",
		],
		"scale": Vector2(1.0, 1.0),
		"bg_fill": Color(0.07, 0.02, 0.04, 1.0),
		"ambient": Color(0.76, 0.58, 0.60, 1.0),
		"tile_tint": Color(1.08, 0.90, 0.88, 1.0),
	},
	"nebula_void": {
		"layers": [
			"res://Assets/NewSpaceBGs/Large 1024x1024/Blue Nebula/Blue_Nebula_04-1024x1024.png",
			"res://Assets/NewSpaceBGs/Large 1024x1024/Starfields/Starfield_01-1024x1024.png",
		],
		"scale": Vector2(0.5, 0.5),
		"bg_fill": Color(0.02, 0.03, 0.08, 1.0),
		"ambient": Color(0.64, 0.74, 0.92, 1.0),
		"tile_tint": Color(0.86, 0.94, 1.12, 1.0),
		"scroll_speed": 10.0,
	},
	"nebula_toxic": {
		"layers": [
			"res://Assets/NewSpaceBGs/Large 1024x1024/Green Nebula/Green_Nebula_03-1024x1024.png",
			"res://Assets/NewSpaceBGs/Large 1024x1024/Starfields/Starfield_02-1024x1024.png",
		],
		"scale": Vector2(0.5, 0.5),
		"bg_fill": Color(0.02, 0.06, 0.05, 1.0),
		"ambient": Color(0.60, 0.78, 0.68, 1.0),
		"tile_tint": Color(0.86, 1.06, 0.92, 1.0),
		"scroll_speed": 12.0,
	},
	"nebula_astral": {
		"layers": [
			"res://Assets/NewSpaceBGs/Large 1024x1024/Purple Nebula/Purple_Nebula_01-1024x1024.png",
			"res://Assets/NewSpaceBGs/Large 1024x1024/Starfields/Starfield_02-1024x1024.png",
		],
		"scale": Vector2(0.5, 0.5),
		"bg_fill": Color(0.05, 0.02, 0.09, 1.0),
		"ambient": Color(0.72, 0.60, 0.86, 1.0),
		"tile_tint": Color(1.04, 0.88, 1.12, 1.0),
		"scroll_speed": 14.0,
	},
	"deep_ruins": {
		"layers": [
			"res://Assets/CaveBackgrounds & Stuff/cave_background.png",
			"res://Assets/CaveBackgrounds & Stuff/awesomeCavePixelArt.png",
		],
		"scale": Vector2(1.0, 1.0),
		"bg_fill": Color(0.05, 0.04, 0.03, 1.0),
		"ambient": Color(0.74, 0.66, 0.58, 1.0),
		"tile_tint": Color(1.06, 0.96, 0.86, 1.0),
	},
	"verdant_plains": {
		"layers": [
			"res://Assets/HighForest/Legacy-Fantasy - High Forest 2.3/Background/Background.png",
			"res://Assets/NewPlanet_Tiles/Tiles/Assets/Background_2.png",
		],
		"scale": Vector2(1.0, 1.0),
		"bg_fill": Color(0.05, 0.11, 0.08, 1.0),
		"ambient": Color(0.84, 0.90, 0.82, 1.0),
		"tile_tint": Color(1.0, 1.0, 1.0, 1.0),
	},
	"verdant_twilight": {
		"layers": [
			"res://Assets/HighForest/Legacy-Fantasy - High Forest 2.3/Background/Background.png",
			"res://Assets/NewPlanet_Tiles/Tiles/Assets/Background_2.png",
		],
		"scale": Vector2(1.0, 1.0),
		"bg_fill": Color(0.10, 0.07, 0.12, 1.0),
		"ambient": Color(0.95, 0.78, 0.65, 1.0),
		"tile_tint": Color(1.06, 0.88, 0.76, 1.0),
	},
	"verdant_caverns": {
		"layers": [
			"res://Assets/NewCaveAssets/CrystalCave/PNG/background 2/Plan 1.png",
			"res://Assets/NewCaveAssets/CrystalCave/PNG/background 2/Plan 2.png",
		],
		"scale": Vector2(1.0, 1.0),
		"bg_fill": Color(0.03, 0.04, 0.04, 1.0),
		"ambient": Color(0.60, 0.66, 0.62, 1.0),
		"tile_tint": Color(0.95, 0.96, 0.92, 1.0),
	},
	"foozle_lab": {
		"layers": [
			"res://Assets/NewSpaceBGs/Large 1024x1024/Blue Nebula/Blue_Nebula_04-1024x1024.png",
			"res://Assets/NewSpaceBGs/Large 1024x1024/Starfields/Starfield_02-1024x1024.png",
		],
		"scale": Vector2(0.5, 0.5),
		"bg_fill": Color(0.03, 0.05, 0.09, 1.0),
		"ambient": Color(0.74, 0.86, 0.95, 1.0),
		"tile_tint": Color(1.0, 1.0, 1.0, 1.0),
		"scroll_speed": 10.0,
	},
	"foozle_reactor": {
		"layers": [
			"res://Assets/NewSpaceBGs/Large 1024x1024/Purple Nebula/Purple_Nebula_01-1024x1024.png",
			"res://Assets/NewSpaceBGs/Large 1024x1024/Starfields/Starfield_02-1024x1024.png",
		],
		"scale": Vector2(0.5, 0.5),
		"bg_fill": Color(0.05, 0.03, 0.08, 1.0),
		"ambient": Color(0.78, 0.72, 0.88, 1.0),
		"tile_tint": Color(1.04, 0.96, 1.08, 1.0),
		"scroll_speed": 14.0,
	},
	"hub_space": {
		"layers": [
			"res://Assets/NewSpaceBGs/Large 1024x1024/Blue Nebula/Blue_Nebula_02-1024x1024.png",
			"res://Assets/NewSpaceBGs/Large 1024x1024/Starfields/Starfield_02-1024x1024.png",
		],
		"scale": Vector2(0.5, 0.5),
		"bg_fill": Color(0.015, 0.02, 0.05, 1.0),
		"ambient": Color(0.76, 0.80, 0.94, 1.0),
		"tile_tint": Color(1.0, 1.0, 1.0, 1.0),
		"scroll_speed": 18.0,
	},
	"abyssal_grotto": {
		"layers": [
			"res://Assets/Expansion/CaveParallax/layer_0.png",
			"res://Assets/Expansion/CaveParallax/layer_1.png",
			"res://Assets/Expansion/CaveParallax/layer_2.png",
			"res://Assets/Expansion/CaveParallax/layer_3.png",
			"res://Assets/Expansion/CaveParallax/layer_4.png",
			"res://Assets/Expansion/CaveParallax/layer_5.png",
			"res://Assets/Expansion/CaveParallax/layer_6.png",
		],
		"scale": Vector2(1.0, 1.0),
		"bg_fill": Color(0.03, 0.05, 0.09, 1.0),
		"ambient": Color(0.62, 0.70, 0.82, 1.0),
		"tile_tint": Color(0.86, 0.94, 1.02, 1.0),
		"layer_modulate": Color(0.58, 0.68, 0.82, 1.0),
	},
	"jungle_canopy": {
		"layers": [
			"res://Assets/Expansion/Jungle/Parallax/plx-1.png",
			"res://Assets/Expansion/Jungle/Parallax/plx-2.png",
			"res://Assets/Expansion/Jungle/Parallax/plx-3.png",
			"res://Assets/Expansion/Jungle/Parallax/plx-4.png",
			"res://Assets/Expansion/Jungle/Parallax/plx-5.png",
		],
		"scale": Vector2(1.4, 1.4),
		"bg_fill": Color(0.06, 0.16, 0.14, 1.0),
		"ambient": Color(0.84, 0.94, 0.86, 1.0),
		"tile_tint": Color(1.0, 1.0, 1.0, 1.0),
	},
	"desert_dunes": {
		"layers": [
			"res://Assets/Expansion/Desert/Parallax/bg_sky.png",
			"res://Assets/Expansion/Desert/Parallax/bg_mountains.png",
			"res://Assets/Expansion/Desert/Parallax/bg_ruins.png",
		],
		"scale": Vector2(1.25, 1.25),
		"bg_fill": Color(0.18, 0.12, 0.16, 1.0),
		"ambient": Color(0.95, 0.86, 0.76, 1.0),
		"tile_tint": Color(1.0, 0.98, 0.94, 1.0),
	},
	"central_city": {
		"layers": [
			"res://Assets/Expansion/City/Parallax/bg_base.png",
			"res://Assets/Expansion/City/Parallax/bg_props.png",
			"res://Assets/Expansion/City/Parallax/bg_mid_fog.png",
			"res://Assets/Expansion/City/Parallax/bg_front_fog.png",
		],
		"scale": Vector2(1.0, 1.0),
		"bg_fill": Color(0.08, 0.03, 0.16, 1.0),
		"ambient": Color(0.76, 0.68, 0.94, 1.0),
		"tile_tint": Color(1.0, 0.96, 1.06, 1.0),
	},
	"volcanic_core": {
		"layers": [
			"res://Assets/Expansion/CaveParallax/layer_0.png",
			"res://Assets/Expansion/CaveParallax/layer_1.png",
			"res://Assets/Expansion/CaveParallax/layer_2.png",
			"res://Assets/Expansion/CaveParallax/layer_3.png",
			"res://Assets/Expansion/CaveParallax/layer_4.png",
			"res://Assets/Expansion/CaveParallax/layer_5.png",
		],
		"scale": Vector2(1.0, 1.0),
		"bg_fill": Color(0.14, 0.03, 0.02, 1.0),
		"ambient": Color(0.90, 0.64, 0.54, 1.0),
		"tile_tint": Color(1.04, 0.96, 0.92, 1.0),
		"layer_modulate": Color(0.95, 0.34, 0.22, 0.92),
	},
	"cryo_glacier": {
		"layers": [
			"res://Assets/Expansion/CaveParallax/layer_0.png",
			"res://Assets/Expansion/CaveParallax/layer_1.png",
			"res://Assets/Expansion/CaveParallax/layer_2.png",
			"res://Assets/Expansion/CaveParallax/layer_3.png",
			"res://Assets/Expansion/CaveParallax/layer_4.png",
			"res://Assets/Expansion/CaveParallax/layer_5.png",
		],
		"scale": Vector2(1.0, 1.0),
		"bg_fill": Color(0.04, 0.10, 0.18, 1.0),
		"ambient": Color(0.74, 0.88, 1.0, 1.0),
		"tile_tint": Color(1.0, 1.02, 1.06, 1.0),
		"layer_modulate": Color(0.46, 0.76, 0.98, 0.92),
	},
	"dark_castle": {
		"layers": [
			"res://Assets/Expansion/CaveParallax/layer_0.png",
			"res://Assets/Expansion/CaveParallax/layer_1.png",
			"res://Assets/Expansion/CaveParallax/layer_2.png",
			"res://Assets/Expansion/CaveParallax/layer_3.png",
			"res://Assets/Expansion/CaveParallax/layer_4.png",
			"res://Assets/Expansion/CaveParallax/layer_5.png",
		],
		"scale": Vector2(1.0, 1.0),
		"bg_fill": Color(0.06, 0.03, 0.10, 1.0),
		"ambient": Color(0.72, 0.62, 0.84, 1.0),
		"tile_tint": Color(1.0, 0.96, 1.04, 1.0),
		"layer_modulate": Color(0.50, 0.34, 0.68, 0.95),
	},
	"shadow_crypt": {
		"layers": [
			"res://Assets/Expansion/CaveParallax/layer_0.png",
			"res://Assets/Expansion/CaveParallax/layer_1.png",
			"res://Assets/Expansion/CaveParallax/layer_2.png",
			"res://Assets/Expansion/CaveParallax/layer_3.png",
			"res://Assets/Expansion/CaveParallax/layer_4.png",
			"res://Assets/Expansion/CaveParallax/layer_5.png",
		],
		"scale": Vector2(1.0, 1.0),
		"bg_fill": Color(0.08, 0.02, 0.05, 1.0),
		"ambient": Color(0.74, 0.58, 0.66, 1.0),
		"tile_tint": Color(0.96, 0.86, 0.94, 1.0),
		"layer_modulate": Color(0.58, 0.24, 0.38, 0.94),
	},
	"cursed_swamp": {
		"layers": [
			"res://Assets/Expansion/CaveParallax/layer_0.png",
			"res://Assets/Expansion/CaveParallax/layer_1.png",
			"res://Assets/Expansion/CaveParallax/layer_2.png",
			"res://Assets/Expansion/CaveParallax/layer_3.png",
			"res://Assets/Expansion/CaveParallax/layer_4.png",
			"res://Assets/Expansion/CaveParallax/layer_5.png",
		],
		"scale": Vector2(1.0, 1.0),
		"bg_fill": Color(0.04, 0.09, 0.07, 1.0),
		"ambient": Color(0.72, 0.84, 0.74, 1.0),
		"tile_tint": Color(0.98, 1.02, 0.96, 1.0),
		"layer_modulate": Color(0.32, 0.58, 0.44, 0.92),
	},
}

const LEVEL_BIOMES := {
	"Level1": "crystal_emerald", "Level 1": "crystal_emerald",
	"Level2": "water_cave", "Level 2": "water_cave",
	"Level3": "crystal_indigo", "Level 3": "crystal_indigo",
	"Level4": "crystal_amethyst", "Level 4": "crystal_amethyst",
	"Level5": "crystal_amethyst", "Level 5": "crystal_amethyst",
	"Level6": "crystal_crimson", "Level 6": "crystal_crimson",
	"Level7": "crystal_emerald", "Level 7": "crystal_emerald",
	"Level8": "crystal_indigo", "Level 8": "crystal_indigo",
	"Level9": "crystal_indigo", "Level 9": "crystal_indigo",
	"Level10": "crystal_crimson", "Level 10": "crystal_crimson",
	"Level11": "water_cave", "Level 11": "water_cave",
	"Level12": "crystal_crimson", "Level 12": "crystal_crimson",
	"Level13": "crystal_amethyst", "Level 13": "crystal_amethyst",
	"Level14": "crystal_emerald", "Level 14": "crystal_emerald",
	"Hub": "hub_space",
}

const SPAWN_RADIUS: float = 175.0
const ROOM_ENTRY_SPAWN_DELAY: float = 0.85
const BOSS_ENTRY_SPAWN_DELAY: float = 1.0
const WAVE_STAGGER_STEP: float = 0.08

var _last_scene: Node = null
var _flicker_lights: Array[Dictionary] = []
var _dormant_enemies: Array[Node2D] = []
var _spawn_markers: Dictionary = {}
var _scroll_pbg: ParallaxBackground = null
var _scroll_speed: float = 0.0
var _time: float = 0.0
var _room_entry_delay: float = 0.0
var _spawn_session_id: int = 0


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color(0.015, 0.018, 0.045, 1.0))


func _process(delta: float) -> void:
	var cur := get_tree().current_scene
	if cur and (not is_instance_valid(_last_scene) or cur != _last_scene):
		_last_scene = cur
		_spawn_session_id += 1
		_room_entry_delay = 0.0
		_flicker_lights.clear()
		_dormant_enemies.clear()
		_spawn_markers.clear()
		_scroll_pbg = null
		_scroll_speed = 0.0
		call_deferred("_enhance_scene", cur)

	if is_instance_valid(_scroll_pbg) and _scroll_speed > 0.0:
		_scroll_pbg.scroll_base_offset.x -= _scroll_speed * delta

	_time += delta
	for i in range(_flicker_lights.size() - 1, -1, -1):
		var entry: Dictionary = _flicker_lights[i]
		var raw_light = entry.get("light")
		if not is_instance_valid(raw_light):
			_flicker_lights.remove_at(i)
			continue
		var pl := raw_light as PointLight2D
		var base_e: float = entry["energy"]
		var phase: float = entry["phase"]
		pl.energy = base_e + sin(_time * 8.5 + phase) * 0.05 + cos(_time * 16.0 + phase) * 0.03

	if _room_entry_delay > 0.0 and not SceneTransition.is_transitioning and not get_tree().paused:
		_room_entry_delay = maxf(0.0, _room_entry_delay - delta)
	_check_dormant_enemies()
	for eid in _spawn_markers.keys():
		var m = _spawn_markers[eid]
		if is_instance_valid(m):
			var base_y: float = float(m.get_meta("base_y", m.position.y))
			var base_sc: float = float(m.get_meta("base_scale", 1.0))
			m.position.y = base_y + sin(_time * 4.2 + float(eid % 7)) * 3.0
			var pulse := 0.85 + 0.2 * sin(_time * 6.0)
			m.scale = Vector2(base_sc * pulse, base_sc * pulse)


func _enhance_scene(scene: Node) -> void:
	if not is_instance_valid(scene):
		return
	var s_name := scene.name
	if not (s_name.begins_with("Level") or s_name == "Hub" or s_name == "ProceduralLevel"):
		AudioManager.set_planet_ambience("")
		return

	var biome_key: String = scene.get("biome_key") if "biome_key" in scene else LEVEL_BIOMES.get(s_name, "crystal_indigo")
	var biome: Dictionary = BIOMES.get(biome_key, BIOMES["crystal_indigo"])
	AudioManager.set_planet_ambience(biome_key)

	_setup_cave_parallax(scene, biome)
	_setup_world_env(scene, biome)
	_setup_lighting_and_shadows(scene, biome)
	_fit_camera_to_room(scene, s_name)
	_setup_proximity_spawns(scene)


func _fit_camera_to_room(scene: Node, s_name: String) -> void:
	if s_name == "Hub":
		return
	var cam := scene.find_child("Camera2D", true, false) as Camera2D
	if not cam:
		return
	var tm: TileMap = scene.get_node_or_null("TileMap") as TileMap
	if not tm:
		var tms := scene.find_children("*", "TileMap", true, false)
		if not tms.is_empty():
			tm = tms[0] as TileMap
	if not tm or tm.get_used_cells(0).is_empty():
		return
	var used: Rect2i = tm.get_used_rect()
	var ts := Vector2(tm.tile_set.tile_size) * tm.scale if tm.tile_set else Vector2(16, 16)
	var x0 := tm.position.x + float(used.position.x) * ts.x
	var y0 := tm.position.y + float(used.position.y) * ts.y
	var x1 := tm.position.x + float(used.end.x) * ts.x
	var y1 := tm.position.y + float(used.end.y) * ts.y

	var inset_l := int(round(x0 + 12.0))
	var inset_t := int(round(y0 + 12.0))
	var inset_r := int(round(x1 - 12.0))
	var inset_b := int(round(y1 - 12.0))

	if cam.limit_left <= -1000000 or cam.limit_left < inset_l:
		cam.limit_left = inset_l
	if cam.limit_top <= -1000000 or cam.limit_top < inset_t:
		cam.limit_top = inset_t
	if cam.limit_right >= 1000000 or cam.limit_right > inset_r:
		cam.limit_right = inset_r
	if cam.limit_bottom >= 1000000 or cam.limit_bottom > inset_b:
		cam.limit_bottom = inset_b

	var inner_w := float(cam.limit_right - cam.limit_left)
	var inner_h := float(cam.limit_bottom - cam.limit_top)
	if inner_w > 1.0 and inner_h > 1.0:
		var req_zoom := maxf(1.0, maxf(480.0 / inner_w, 270.0 / inner_h))
		if req_zoom > cam.zoom.x + 0.001 or req_zoom > cam.zoom.y + 0.001:
			cam.zoom = Vector2(req_zoom, req_zoom)
			Juice.set_base_zoom(cam.zoom)
	cam.limit_smoothed = false
	cam.reset_smoothing()
	cam.force_update_scroll()


func _setup_cave_parallax(scene: Node, biome: Dictionary) -> void:
	if scene.find_child("CosmoParallax", false, false):
		return

	for child in scene.get_children():
		if child is TextureRect:
			(child as TextureRect).visible = false
		elif child is ParallaxBackground:
			(child as ParallaxBackground).visible = false
		elif child is Sprite2D:
			var sn := child.name.to_lower()
			if child.z_index < 0 or "bg" in sn or "back" in sn or "space" in sn:
				(child as Sprite2D).visible = false

	var pbg := ParallaxBackground.new()
	pbg.name = "CosmoParallax"
	pbg.layer = -100
	pbg.scroll_ignore_camera_zoom = true

	# Solid biome-tinted backdrop prevents bare void / seam gaps regardless of room height
	var base_layer := CanvasLayer.new()
	base_layer.layer = -101
	var fill := ColorRect.new()
	fill.set_anchors_preset(Control.PRESET_FULL_RECT)
	fill.color = biome.get("bg_fill", Color(0.02, 0.03, 0.06, 1.0))
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	base_layer.add_child(fill)
	scene.add_child(base_layer)

	var layers: Array = biome["layers"]
	var scl: Vector2 = biome["scale"]
	var speeds: Array[Vector2] = [
		Vector2(0.03, 0.015),
		Vector2(0.07, 0.035),
		Vector2(0.12, 0.06),
		Vector2(0.18, 0.09),
		Vector2(0.25, 0.12),
		Vector2(0.33, 0.16),
		Vector2(0.42, 0.20),
	]
	var layer_mod: Color = biome.get("layer_modulate", Color.WHITE)
	for i in layers.size():
		var tex := load(layers[i]) as Texture2D
		if not tex:
			continue
		var tex_size := tex.get_size()
		var reps_x := maxi(1, int(ceil(512.0 / maxf(1.0, tex_size.x * scl.x))))
		var reps_y := maxi(1, int(ceil(300.0 / maxf(1.0, tex_size.y * scl.y))))
		var reg_w := tex_size.x * float(reps_x)
		var reg_h := tex_size.y * float(reps_y)

		var layer := ParallaxLayer.new()
		layer.motion_scale = speeds[mini(i, speeds.size() - 1)]
		layer.motion_mirroring = Vector2(reg_w * scl.x, reg_h * scl.y)
		var spr := Sprite2D.new()
		spr.texture = tex
		spr.centered = false
		spr.scale = scl
		spr.modulate = layer_mod
		spr.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		spr.region_enabled = true
		spr.region_rect = Rect2(0.0, 0.0, reg_w, reg_h)
		if i > 0 and biome.has("scroll_speed"):
			spr.material = Juice.get_add_mat()
		layer.add_child(spr)
		pbg.add_child(layer)

	if biome.has("scroll_speed"):
		_scroll_pbg = pbg
		_scroll_speed = float(biome["scroll_speed"])

	scene.add_child(pbg)


func _setup_world_env(scene: Node, biome: Dictionary) -> void:
	if not scene.find_child("CosmoWorldEnv", false, false):
		var we := WorldEnvironment.new()
		we.name = "CosmoWorldEnv"
		var env := Environment.new()
		env.background_mode = Environment.BG_CANVAS
		env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
		env.glow_enabled = true
		env.glow_intensity = 0.45
		env.glow_bloom = 0.0
		env.glow_hdr_threshold = 1.15
		we.environment = env
		scene.add_child(we)

	for dl in scene.find_children("*", "DirectionalLight2D", true, false):
		(dl as DirectionalLight2D).energy = 0.0

	if not scene.find_child("CosmoDarkness", false, false):
		var cm := CanvasModulate.new()
		cm.name = "CosmoDarkness"
		cm.color = biome["ambient"]
		scene.add_child(cm)


func _setup_lighting_and_shadows(scene: Node, biome: Dictionary) -> void:
	var glow_tex := Juice.get_glow_tex()
	var tile_tint: Color = biome["tile_tint"]
	for tm_node in scene.find_children("*", "TileMap", true, false):
		var tm := tm_node as TileMap
		if tm:
			tm.modulate = tile_tint
			_build_merged_tilemap_occluders(tm)
			_upgrade_platforms(tm)

	# Keep static lanterns/crystals unshadowed (no multi-shadow GPU bottleneck); reserve PCF5 shadows for WeaponFlashlight only
	for pl_node in scene.find_children("*", "PointLight2D", true, false):
		var pl := pl_node as PointLight2D
		if not pl or pl.name == "LevelPass":
			continue

		pl.range_layer_min = 0
		pl.shadow_enabled = false
		var parent := pl.get_parent()
		var is_lantern := parent != null and parent.name.begins_with("Lantern")
		var is_lab_fixture := parent != null and parent.name.begins_with("LabFixture")
		if is_lantern:
			pl.position = Vector2(0, 2)
			pl.scale = Vector2.ONE
			pl.texture = glow_tex
			pl.texture_scale = 1.35
			pl.blend_mode = Light2D.BLEND_MODE_ADD
			pl.color = Color(1.0, 0.74, 0.44, 1.0)
			pl.energy = 0.95
			_add_volumetric_halo(parent, Vector2(0, 2), Color(1.0, 0.68, 0.30, 0.34), 0.78)
		elif is_lab_fixture:
			pl.texture = glow_tex
			pl.texture_scale = 1.25
			pl.blend_mode = Light2D.BLEND_MODE_ADD
			pl.color = Color(0.58, 0.94, 1.0)
			pl.energy = minf(pl.energy, 0.85)
			_add_volumetric_halo(parent, Vector2(0, 6), Color(0.38, 0.92, 1.0, 0.26), 0.65)
		else:
			if pl.texture == null:
				pl.texture = glow_tex
			pl.blend_mode = Light2D.BLEND_MODE_ADD
			pl.energy = minf(pl.energy, 0.78)
			if "Crystal" in pl.name:
				_add_volumetric_halo(pl, Vector2.ZERO, Color(pl.color.r, pl.color.g, pl.color.b, 0.26), 0.55)

		_flicker_lights.append({"light": pl, "energy": pl.energy, "phase": randf() * TAU})

	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player and not player.find_child("PlayerShadowLight", false, false):
		var aura := PointLight2D.new()
		aura.name = "PlayerShadowLight"
		aura.range_layer_min = 0
		aura.texture = glow_tex
		aura.blend_mode = Light2D.BLEND_MODE_ADD
		aura.color = Color(0.78, 0.9, 1.0, 1.0)
		aura.energy = 0.85
		aura.texture_scale = 1.15
		aura.shadow_enabled = false
		player.add_child(aura)

		var weapon := player.get_node_or_null("weapon") as Node2D
		if not weapon:
			weapon = player.find_child("weapon", true, false) as Node2D
		if weapon and not weapon.find_child("WeaponFlashlight", true, false):
			var muzzle := weapon.get_node_or_null("muzzle") as Node2D
			var host: Node2D = muzzle if muzzle else weapon
			var cone := PointLight2D.new()
			cone.name = "WeaponFlashlight"
			cone.range_layer_min = 0
			cone.texture = Juice.get_cone_tex()
			if not muzzle:
				cone.position = Vector2(18, 0)
			cone.offset = Vector2(56, 0)
			cone.blend_mode = Light2D.BLEND_MODE_ADD
			cone.color = Color(0.98, 0.98, 0.9, 1.0)
			cone.energy = 1.15
			cone.texture_scale = 1.25
			cone.shadow_enabled = true
			cone.shadow_filter = Light2D.SHADOW_FILTER_PCF5
			cone.shadow_filter_smooth = 1.4
			cone.shadow_color = Color(0.0, 0.0, 0.05, 0.72)
			host.add_child(cone)

			var beam := Sprite2D.new()
			beam.name = "FlashlightBeamHaze"
			beam.texture = Juice.get_cone_tex()
			beam.material = Juice.get_add_mat()
			beam.modulate = Color(0.92, 0.95, 1.0, 0.14)
			beam.offset = Vector2(56, 0)
			beam.scale = Vector2(1.25, 1.25)
			beam.z_index = -1
			if not muzzle:
				beam.position = Vector2(18, 0)
			host.add_child(beam)


func prepare_enemy_dormant(enemy: Node2D) -> void:
	if not is_instance_valid(enemy):
		return
	enemy.visible = false
	enemy.set_meta("spawning_in", true)
	enemy.set_physics_process(false)
	enemy.set_process(false)
	for col in enemy.find_children("*", "CollisionShape2D", true, false):
		var c := col as CollisionShape2D
		if not Engine.is_in_physics_frame():
			c.disabled = true
		c.set_deferred("disabled", true)


func _setup_proximity_spawns(scene: Node) -> void:
	if not (scene.name.begins_with("Level") or scene.name == "ProceduralLevel"):
		return
	_room_entry_delay = BOSS_ENTRY_SPAWN_DELAY if Randomizer.is_boss_room else ROOM_ENTRY_SPAWN_DELAY
	for enemy_node in get_tree().get_nodes_in_group("Enemies"):
		var enemy := enemy_node as Node2D
		if not is_instance_valid(enemy):
			continue
		if ("isDead" in enemy and enemy.isDead) or ("isDying" in enemy and enemy.isDying):
			continue
		prepare_enemy_dormant(enemy)
		if not _dormant_enemies.has(enemy):
			_dormant_enemies.append(enemy)
		if not _spawn_markers.has(enemy.get_instance_id()):
			_spawn_indicator(scene, enemy)


func _spawn_indicator(scene: Node, enemy: Node2D) -> void:
	var is_boss := enemy.is_in_group("boss")
	var is_elite := bool(enemy.get_meta("is_elite", false))
	var base_sc := 1.7 if is_boss else (1.22 if is_elite else 1.0)
	var outer_col := Color(1.0, 0.22, 0.34, 0.95) if is_boss else (Color(1.0, 0.52, 0.22, 0.95) if is_elite else Color(1.0, 0.32, 0.48, 0.9))
	var halo_col := Color(1.0, 0.24, 0.42, 0.65) if is_boss else (Color(1.0, 0.52, 0.22, 0.52) if is_elite else Color(1.0, 0.32, 0.48, 0.45))

	var m := Node2D.new()
	m.position = enemy.global_position
	m.scale = Vector2(base_sc, base_sc)
	m.z_index = 6
	m.set_meta("base_y", enemy.global_position.y)
	m.set_meta("base_scale", base_sc)

	var halo := Sprite2D.new()
	halo.texture = Juice.get_glow_tex()
	halo.material = Juice.get_add_mat()
	halo.modulate = halo_col
	halo.scale = Vector2(0.55, 0.55) if is_boss else Vector2(0.28, 0.28)
	m.add_child(halo)

	var outer := Polygon2D.new()
	outer.color = outer_col
	outer.polygon = PackedVector2Array([Vector2(0, -6), Vector2(5, 0), Vector2(0, 6), Vector2(-5, 0)])
	m.add_child(outer)

	var inner := Polygon2D.new()
	inner.color = Color(1.0, 0.92, 0.95, 0.95)
	inner.polygon = PackedVector2Array([Vector2(0, -3), Vector2(2.5, 0), Vector2(0, 3), Vector2(-2.5, 0)])
	m.add_child(inner)

	scene.add_child(m)
	_spawn_markers[enemy.get_instance_id()] = m


func _check_dormant_enemies() -> void:
	if _dormant_enemies.is_empty() or SceneTransition.is_transitioning or _room_entry_delay > 0.0:
		return
	var raw_player := get_tree().get_first_node_in_group("player")
	if not is_instance_valid(raw_player):
		return
	var player := raw_player as Node2D
	var to_wake: Array[Node2D] = []
	for i in range(_dormant_enemies.size() - 1, -1, -1):
		var raw_enemy = _dormant_enemies[i]
		if not is_instance_valid(raw_enemy):
			_dormant_enemies.remove_at(i)
			continue
		var enemy := raw_enemy as Node2D
		if enemy.is_in_group("boss") or enemy.global_position.distance_to(player.global_position) <= SPAWN_RADIUS:
			_dormant_enemies.remove_at(i)
			to_wake.append(enemy)
	for wave_idx in range(to_wake.size()):
		_activate_enemy(to_wake[wave_idx], float(wave_idx) * WAVE_STAGGER_STEP, _spawn_session_id)


func wake_enemy(enemy: Node2D) -> void:
	if not is_instance_valid(enemy) or SceneTransition.is_transitioning or _room_entry_delay > 0.0:
		return
	var idx := _dormant_enemies.find(enemy)
	if idx >= 0:
		_dormant_enemies.remove_at(idx)
		_activate_enemy(enemy, 0.0, _spawn_session_id)


func _activate_enemy(enemy: Node2D, stagger_delay: float = 0.0, session: int = -1) -> void:
	if not is_instance_valid(enemy):
		return
	var my_session := _spawn_session_id if session < 0 else session
	if stagger_delay > 0.0:
		await get_tree().create_timer(stagger_delay).timeout
		if my_session != _spawn_session_id or not is_instance_valid(enemy) or not enemy.is_inside_tree():
			return
	var eid := enemy.get_instance_id()
	if _spawn_markers.has(eid):
		var mk = _spawn_markers[eid]
		_spawn_markers.erase(eid)
		if is_instance_valid(mk):
			mk.queue_free()
	var is_boss := enemy.is_in_group("boss")
	var world := get_tree().current_scene
	if world:
		if is_boss:
			Juice.ring(world, enemy.global_position, Color(1.0, 0.28, 0.44, 0.92), 36.0, 0.42, 2.2)
			Juice.play_fx(world, "spawn_portal", enemy.global_position, {"scale": 0.95})
			Juice.shake(0.14)
		else:
			Juice.ring(world, enemy.global_position, Color(0.95, 0.45, 1.0, 0.85), 22.0, 0.3, 1.5)
			Juice.play_fx(world, "spawn_portal", enemy.global_position, {"scale": 0.55})
	enemy.visible = true
	var target_scale := enemy.scale
	enemy.scale = target_scale * 0.15
	var tw := enemy.create_tween()
	tw.tween_property(enemy, "scale", target_scale, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await get_tree().create_timer(0.32).timeout
	if my_session != _spawn_session_id or not is_instance_valid(enemy) or not enemy.is_inside_tree() or ("isDead" in enemy and enemy.isDead):
		return
	for col in enemy.find_children("*", "CollisionShape2D", true, false):
		(col as CollisionShape2D).disabled = false
	enemy.set_physics_process(true)
	enemy.set_process(true)
	if enemy.has_meta("spawning_in"):
		enemy.remove_meta("spawning_in")


func _add_volumetric_halo(parent: Node, pos: Vector2, col: Color, scl: float) -> void:
	if parent.find_child("VolumetricHalo", false, false):
		return
	var halo := Sprite2D.new()
	halo.name = "VolumetricHalo"
	halo.texture = Juice.get_glow_tex()
	halo.material = Juice.get_add_mat()
	halo.modulate = col
	halo.position = pos
	halo.scale = Vector2(scl, scl)
	halo.z_index = -1
	parent.add_child(halo)


func _upgrade_platforms(tm: TileMap) -> void:
	if not tm or not tm.tile_set or tm.tile_set.get_physics_layers_count() <= 0 or tm.get_layers_count() <= 0:
		return
	var tex_l := load("res://Assets/NewCaveAssets/DeepCave/DeepCave-CubeAssets/SingleTile/WoodPlatform-LeftEnd.png") as Texture2D
	var tex_c := load("res://Assets/NewCaveAssets/DeepCave/DeepCave-CubeAssets/SingleTile/WoodPlatform-Center.png") as Texture2D
	var tex_r := load("res://Assets/NewCaveAssets/DeepCave/DeepCave-CubeAssets/SingleTile/WoodPlatform-RightEnd.png") as Texture2D
	if not tex_l or not tex_c or not tex_r:
		return

	var plat_cells: Array[Vector2i] = []
	for cell in tm.get_used_cells(0):
		var td := tm.get_cell_tile_data(0, cell)
		if td and td.get_collision_polygons_count(0) > 0 and td.is_collision_polygon_one_way(0, 0):
			plat_cells.append(cell)
	if plat_cells.is_empty():
		return

	var holder := Node2D.new()
	holder.name = "CrispPlatforms"
	tm.add_child(holder)

	var by_y := {}
	for c in plat_cells:
		tm.erase_cell(0, c)
		if not by_y.has(c.y):
			by_y[c.y] = []
		by_y[c.y].append(c.x)

	for y in by_y.keys():
		var xs: Array = by_y[y]
		xs.sort()
		var i := 0
		while i < xs.size():
			var start_x: int = xs[i]
			var end_x: int = start_x
			while i + 1 < xs.size() and xs[i + 1] == end_x + 1:
				i += 1
				end_x = xs[i]
			i += 1

			var count: int = end_x - start_x + 1
			var sb := StaticBody2D.new()
			# Layer 4 (OneWayPlatforms = bit 8) so bullets (mask 4) pass freely while Player/Enemies (mask 12) stand on it
			sb.collision_layer = 8
			var col := CollisionShape2D.new()
			var rect := RectangleShape2D.new()
			rect.size = Vector2(float(count) * 16.0, 4.0)
			col.shape = rect
			col.one_way_collision = true
			col.one_way_collision_margin = 4.0
			# Top edge of 4px box aligns flush with top of 16x16 tile (-8.0) -> center = -6.0
			var mid_local := tm.map_to_local(Vector2i(start_x, y)) + Vector2(float(count - 1) * 8.0, -6.0)
			col.position = mid_local
			sb.add_child(col)
			holder.add_child(sb)

			var bname := str(tm.get_parent().get("biome_key")) if tm.get_parent() else ""
			var top_left := tm.map_to_local(Vector2i(start_x, y)) + Vector2(-8.0, -8.0)
			if bname in ["foozle_lab", "foozle_reactor"]:
				var lab_plat := load("res://Assets/SciFiLab/Foozle_2DT0001_Science_Fiction_Labs_Tileset/Tileset/platform_moving.png") as Texture2D
				if lab_plat:
					for x in range(start_x, end_x + 1):
						var pspr := Sprite2D.new()
						pspr.texture = lab_plat
						pspr.region_enabled = true
						pspr.region_rect = Rect2(0, 32, 32, 16)
						pspr.scale = Vector2(0.5, 0.5)
						pspr.offset = Vector2(0, -4)
						pspr.position = tm.map_to_local(Vector2i(x, y))
						holder.add_child(pspr)
				var trim := ColorRect.new()
				trim.position = top_left
				trim.size = Vector2(float(count) * 16.0, 1.5)
				trim.color = Color(0.32, 0.94, 1.0, 0.85)
				holder.add_child(trim)
			elif bname == "desert_dunes":
				var bl := load("res://Assets/Expansion/Desert/bridge9.png") as Texture2D
				var bc := load("res://Assets/Expansion/Desert/bridge3.png") as Texture2D
				var br := load("res://Assets/Expansion/Desert/bridge8.png") as Texture2D
				for x in range(start_x, end_x + 1):
					var spr := Sprite2D.new()
					spr.texture = bl if x == start_x else (br if x == end_x else bc)
					spr.position = tm.map_to_local(Vector2i(x, y))
					holder.add_child(spr)
			elif bname == "central_city":
				var ctex := load("res://Assets/Expansion/City/Tiles.png") as Texture2D
				if ctex:
					for x in range(start_x, end_x + 1):
						var spr := Sprite2D.new()
						spr.texture = ctex
						spr.region_enabled = true
						spr.region_rect = Rect2(16, 0, 16, 16)
						spr.position = tm.map_to_local(Vector2i(x, y))
						holder.add_child(spr)
				var trim := ColorRect.new()
				trim.position = top_left
				trim.size = Vector2(float(count) * 16.0, 1.5)
				trim.color = Color(0.92, 0.38, 1.0, 0.85)
				holder.add_child(trim)
			elif bname == "jungle_canopy":
				var jtex := load("res://Assets/Expansion/Jungle/jungle_tileset.png") as Texture2D
				if jtex:
					for x in range(start_x, end_x + 1):
						var spr := Sprite2D.new()
						spr.texture = jtex
						spr.region_enabled = true
						spr.region_rect = Rect2(32, 224, 16, 16)
						spr.position = tm.map_to_local(Vector2i(x, y))
						holder.add_child(spr)
			elif bname == "volcanic_core":
				var ftex := load("res://Assets/Expansion/StarterTiles/FireSet.png") as Texture2D
				if ftex:
					for x in range(start_x, end_x + 1):
						var spr := Sprite2D.new()
						spr.texture = ftex
						spr.region_enabled = true
						spr.region_rect = Rect2(48, 0, 16, 8)
						spr.offset = Vector2(0, -4)
						spr.position = tm.map_to_local(Vector2i(x, y))
						holder.add_child(spr)
				var trim := ColorRect.new()
				trim.position = top_left
				trim.size = Vector2(float(count) * 16.0, 1.5)
				trim.color = Color(1.0, 0.44, 0.16, 0.82)
				holder.add_child(trim)
			elif bname == "cryo_glacier":
				var itex := load("res://Assets/Expansion/StarterTiles/IceSet.png") as Texture2D
				if itex:
					for x in range(start_x, end_x + 1):
						var spr := Sprite2D.new()
						spr.texture = itex
						spr.region_enabled = true
						spr.region_rect = Rect2(0, 0, 16, 8)
						spr.offset = Vector2(0, -4)
						spr.position = tm.map_to_local(Vector2i(x, y))
						holder.add_child(spr)
				var trim := ColorRect.new()
				trim.position = top_left
				trim.size = Vector2(float(count) * 16.0, 1.5)
				trim.color = Color(0.72, 0.96, 1.0, 0.85)
				holder.add_child(trim)
			elif bname in ["dark_castle", "shadow_crypt"]:
				var dtex := load("res://Assets/Expansion/StarterTiles/DarkCastle.png") as Texture2D
				if dtex:
					for x in range(start_x, end_x + 1):
						var spr := Sprite2D.new()
						spr.texture = dtex
						spr.region_enabled = true
						spr.region_rect = Rect2(64, 64, 16, 8)
						spr.offset = Vector2(0, -4)
						spr.position = tm.map_to_local(Vector2i(x, y))
						holder.add_child(spr)
				var trim := ColorRect.new()
				trim.position = top_left
				trim.size = Vector2(float(count) * 16.0, 1.5)
				trim.color = Color(0.96, 0.34, 0.48, 0.76) if bname == "shadow_crypt" else Color(0.74, 0.42, 0.96, 0.72)
				holder.add_child(trim)
			elif bname == "cursed_swamp":
				var sl := load("res://Assets/Expansion/Swamp/Log_1_16x16.png") as Texture2D
				var sc := load("res://Assets/Expansion/Swamp/Log_2_16x16.png") as Texture2D
				var sr := load("res://Assets/Expansion/Swamp/Log_3_16x16.png") as Texture2D
				for x in range(start_x, end_x + 1):
					var spr := Sprite2D.new()
					spr.texture = sl if x == start_x else (sr if x == end_x else sc)
					spr.position = tm.map_to_local(Vector2i(x, y))
					holder.add_child(spr)
			else:
				for x in range(start_x, end_x + 1):
					var spr := Sprite2D.new()
					spr.texture = tex_l if x == start_x else (tex_r if x == end_x else tex_c)
					spr.scale = Vector2(0.5, 0.5)
					# Top wood row (y=12 in 32x32 centered at 16) aligns flush with tile top (-8.0) when offset.y = -12.0
					spr.offset = Vector2(0, -12)
					spr.position = tm.map_to_local(Vector2i(x, y))
					holder.add_child(spr)


func _build_merged_tilemap_occluders(tm: TileMap) -> void:
	if not tm or not tm.tile_set:
		return
	if tm.tile_set.get_physics_layers_count() <= 0 or tm.get_layers_count() <= 0:
		return

	var solid_set := {}
	for cell in tm.get_used_cells(0):
		var td := tm.get_cell_tile_data(0, cell)
		if td and td.get_collision_polygons_count(0) > 0 and not td.is_collision_polygon_one_way(0, 0):
			solid_set[cell] = true

	if solid_set.is_empty():
		return

	# Keep only exposed boundary tiles (skip 4-neighbor interior rock) to minimize occluder count on tall rooms
	var solid_by_row := {}
	for cell in solid_set.keys():
		var c := cell as Vector2i
		if solid_set.has(c + Vector2i(1, 0)) and solid_set.has(c + Vector2i(-1, 0)) and solid_set.has(c + Vector2i(0, 1)) and solid_set.has(c + Vector2i(0, -1)):
			continue
		if not solid_by_row.has(c.y):
			solid_by_row[c.y] = []
		solid_by_row[c.y].append(c.x)

	if solid_by_row.is_empty():
		return

	var rows: Array = solid_by_row.keys()
	rows.sort()

	# Pass 1: horizontal runs per row -> [{y, x0, x1}]
	var active_spans := {} # "x0:x1" -> {x0, x1, y0, y1}
	var finished_rects: Array[Dictionary] = []
	for y in rows:
		var xs: Array = solid_by_row[y]
		xs.sort()
		var row_keys := {}
		var i := 0
		while i < xs.size():
			var start_x: int = xs[i]
			var end_x: int = start_x
			while i + 1 < xs.size() and xs[i + 1] == end_x + 1:
				i += 1
				end_x = xs[i]
			i += 1
			var k := "%d:%d" % [start_x, end_x]
			row_keys[k] = true
			if active_spans.has(k) and int(active_spans[k]["y1"]) == int(y) - 1:
				active_spans[k]["y1"] = int(y)
			else:
				if active_spans.has(k):
					finished_rects.append(active_spans[k])
				active_spans[k] = {"x0": start_x, "x1": end_x, "y0": int(y), "y1": int(y)}

		# Flush spans that did not continue onto this row
		var stale: Array[String] = []
		for k in active_spans.keys():
			if not row_keys.has(k) and int(active_spans[k]["y1"]) < int(y):
				finished_rects.append(active_spans[k])
				stale.append(k)
		for k in stale:
			active_spans.erase(k)

	for r in active_spans.values():
		finished_rects.append(r)

	finished_rects.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var area_a: int = (int(a["x1"]) - int(a["x0"]) + 1) * (int(a["y1"]) - int(a["y0"]) + 1)
		var area_b: int = (int(b["x1"]) - int(b["x0"]) + 1) * (int(b["y1"]) - int(b["y0"]) + 1)
		return area_a > area_b
	)

	var occ_holder := Node2D.new()
	occ_holder.name = "TileLightOccluders"
	tm.add_child(occ_holder)

	var tile_size := Vector2(tm.tile_set.tile_size)
	var occ_count := 0
	for rect in finished_rects:
		var x0: int = rect["x0"]
		var x1: int = rect["x1"]
		var y0: int = rect["y0"]
		var y1: int = rect["y1"]
		var cols := x1 - x0 + 1
		var rows_cnt := y1 - y0 + 1
		var half_w := float(cols) * tile_size.x * 0.5 - 2.0
		var half_h := float(rows_cnt) * tile_size.y * 0.5 - 2.0
		var poly := OccluderPolygon2D.new()
		poly.polygon = PackedVector2Array([
			Vector2(-half_w, -half_h),
			Vector2(half_w, -half_h),
			Vector2(half_w, half_h),
			Vector2(-half_w, half_h),
		])
		var lo := LightOccluder2D.new()
		lo.occluder = poly
		lo.position = tm.map_to_local(Vector2i(x0, y0)) + Vector2(float(cols - 1) * tile_size.x * 0.5, float(rows_cnt - 1) * tile_size.y * 0.5)
		occ_holder.add_child(lo)
		occ_count += 1
		if occ_count >= 128:
			return
