extends Node2D
## Procedural Revita-style cave room generator:
## Builds a unique layout, biome, platforming tier structure, mineral veins,
## flush-placed crates/lanterns/crystals/pedestals, and scaled enemy encounters.

const BOSS_ARENAS_BY_PLANET := {
	"cavern_prime": ["boss_cavern_colosseum", "boss_cavern_chasm", "boss_cavern_spire"],
	"verdant_wilds": ["boss_verdant_grove", "boss_verdant_quarry", "boss_verdant_hollow"],
	"foozle_lab": ["boss_lab_reactor", "boss_lab_hangar", "boss_lab_cryovault"],
	"desert_dunes": ["boss_desert_colosseum", "boss_cavern_colosseum"],
	"central_city": ["boss_city_rooftop", "boss_lab_hangar"],
	"volcanic_core": ["boss_volcanic_caldera", "boss_cavern_chasm"],
	"cryo_glacier": ["boss_cryo_glacier", "boss_cavern_spire"],
	"dark_citadel": ["boss_citadel_throne", "boss_verdant_hollow"],
}
const BOSS_SCN_VOID_TITAN := preload("res://Scenes/Enemies/boss.tscn")
const BOSS_SCN_VARIANT := preload("res://Scenes/Enemies/BossVariant.tscn")
const BOSS_SCN_SPIRIT_BOXER := preload("res://Scenes/Enemies/SpiritBoxerBoss.tscn")
const BOSS_SCN_MECHA := preload("res://Scenes/Enemies/MechaStoneBoss.tscn")
const BOSS_SCN_ARMORED_GOLEM := preload("res://Scenes/Enemies/ArmoredGolemBoss.tscn")
const BOSS_SCN_INFERNAL_DEMON := preload("res://Scenes/Enemies/InfernalDemonBoss.tscn")
const SCN_EXPANSION_MOB := preload("res://Scenes/Enemies/ExpansionMob.tscn")
const SCN_STALACTITE := preload("res://Scenes/FallingStalactite.tscn")
const HOT_SPRING_SCRIPT := preload("res://Scripts/HotSpringPool.gd")
const VAULT_HEADER_SCRIPT := preload("res://Scripts/VaultHeader.gd")
const BOSS_VARIANT_TYPES: Array[String] = ["cryo", "solaris", "matriarch", "juggernaut"]

const TILESET_DEFS := {
	"default": {
		"path": "res://Tilesets/Tileset.tres",
		"top_left": Vector2i(15, 23), "top_mid": Vector2i(24, 23), "top_mid_alt": Vector2i(25, 23), "top_right": Vector2i(27, 23),
		"mid_left": Vector2i(27, 20), "center": Vector2i(19, 24), "mid_right": Vector2i(15, 20),
		"bot_left": Vector2i(15, 7), "bot_mid": Vector2i(19, 7), "bot_right": Vector2i(27, 7),
		"oneway": Vector2i(48, 1), "oneway_alt": Vector2i(49, 1),
	},
	"foozle_lab": {
		"path": "res://Tilesets/SciFiLabTileset.tres",
		"top_left": Vector2i(0, 0), "top_mid": Vector2i(2, 0), "top_mid_alt": Vector2i(3, 0), "top_right": Vector2i(7, 0),
		"mid_left": Vector2i(0, 2), "center": Vector2i(3, 3), "mid_right": Vector2i(7, 2),
		"bot_left": Vector2i(0, 7), "bot_mid": Vector2i(2, 7), "bot_right": Vector2i(7, 7),
		"oneway": Vector2i(12, 0), "oneway_alt": Vector2i(13, 0),
	},
	"foozle_reactor": {
		"path": "res://Tilesets/SciFiLabTileset.tres",
		"top_left": Vector2i(0, 0), "top_mid": Vector2i(2, 0), "top_mid_alt": Vector2i(3, 0), "top_right": Vector2i(7, 0),
		"mid_left": Vector2i(0, 2), "center": Vector2i(3, 3), "mid_right": Vector2i(7, 2),
		"bot_left": Vector2i(0, 7), "bot_mid": Vector2i(2, 7), "bot_right": Vector2i(7, 7),
		"oneway": Vector2i(12, 0), "oneway_alt": Vector2i(13, 0),
	},
	"verdant_plains": {
		"path": "res://Tilesets/VerdantTileset.tres",
		"top_left": Vector2i(2, 0), "top_mid": Vector2i(3, 0), "top_mid_alt": Vector2i(3, 0), "top_right": Vector2i(4, 0),
		"mid_left": Vector2i(1, 2), "center": Vector2i(3, 2), "mid_right": Vector2i(5, 2),
		"bot_left": Vector2i(2, 3), "bot_mid": Vector2i(3, 3), "bot_right": Vector2i(4, 3),
		"oneway": Vector2i(14, 3), "oneway_alt": Vector2i(15, 3),
	},
	"verdant_twilight": {
		"path": "res://Tilesets/VerdantTileset.tres",
		"top_left": Vector2i(2, 0), "top_mid": Vector2i(3, 0), "top_mid_alt": Vector2i(3, 0), "top_right": Vector2i(4, 0),
		"mid_left": Vector2i(1, 2), "center": Vector2i(3, 2), "mid_right": Vector2i(5, 2),
		"bot_left": Vector2i(2, 3), "bot_mid": Vector2i(3, 3), "bot_right": Vector2i(4, 3),
		"oneway": Vector2i(14, 3), "oneway_alt": Vector2i(15, 3),
	},
	"verdant_caverns": {
		"path": "res://Tilesets/VerdantCavernsTileset.tres",
		"top_left": Vector2i(0, 6), "top_mid": Vector2i(1, 6), "top_mid_alt": Vector2i(2, 6), "top_right": Vector2i(4, 6),
		"mid_left": Vector2i(0, 7), "center": Vector2i(2, 7), "mid_right": Vector2i(4, 7),
		"bot_left": Vector2i(0, 9), "bot_mid": Vector2i(2, 9), "bot_right": Vector2i(4, 9),
		"oneway": Vector2i(11, 15), "oneway_alt": Vector2i(12, 15),
	},
	"desert_dunes": {
		"path": "res://Tilesets/DesertTileset.tres",
		"top_left": Vector2i(1, 0), "top_mid": Vector2i(2, 0), "top_mid_alt": Vector2i(2, 0), "top_right": Vector2i(3, 0),
		"mid_left": Vector2i(4, 2), "center": Vector2i(4, 2), "mid_right": Vector2i(4, 2),
		"bot_left": Vector2i(1, 3), "bot_mid": Vector2i(2, 3), "bot_right": Vector2i(3, 3),
		"oneway": Vector2i(15, 1), "oneway_alt": Vector2i(15, 1),
	},
	"central_city": {
		"path": "res://Tilesets/CentralCityTileset.tres",
		"top_left": Vector2i(2, 4), "top_mid": Vector2i(3, 4), "top_mid_alt": Vector2i(3, 4), "top_right": Vector2i(4, 4),
		"mid_left": Vector2i(2, 5), "center": Vector2i(3, 5), "mid_right": Vector2i(4, 5),
		"bot_left": Vector2i(2, 6), "bot_mid": Vector2i(3, 6), "bot_right": Vector2i(4, 6),
		"oneway": Vector2i(0, 0), "oneway_alt": Vector2i(1, 0),
	},
	"jungle_canopy": {
		"path": "res://Tilesets/JungleTileset.tres",
		"top_left": Vector2i(4, 2), "top_mid": Vector2i(5, 2), "top_mid_alt": Vector2i(6, 2), "top_right": Vector2i(8, 2),
		"mid_left": Vector2i(4, 4), "center": Vector2i(2, 15), "mid_right": Vector2i(8, 4),
		"bot_left": Vector2i(4, 6), "bot_mid": Vector2i(5, 6), "bot_right": Vector2i(8, 6),
		"oneway": Vector2i(2, 14), "oneway_alt": Vector2i(3, 14),
	},
	"volcanic_core": {
		"path": "res://Tilesets/FireTileset.tres",
		"top_left": Vector2i(3, 3), "top_mid": Vector2i(3, 3), "top_mid_alt": Vector2i(4, 3), "top_right": Vector2i(3, 3),
		"mid_left": Vector2i(3, 2), "center": Vector2i(4, 2), "mid_right": Vector2i(4, 2),
		"bot_left": Vector2i(3, 2), "bot_mid": Vector2i(3, 2), "bot_right": Vector2i(4, 2),
		"oneway": Vector2i(3, 0), "oneway_alt": Vector2i(3, 0),
	},
	"cryo_glacier": {
		"path": "res://Tilesets/IceTileset.tres",
		"top_left": Vector2i(0, 1), "top_mid": Vector2i(1, 1), "top_mid_alt": Vector2i(2, 1), "top_right": Vector2i(3, 1),
		"mid_left": Vector2i(0, 2), "center": Vector2i(1, 2), "mid_right": Vector2i(2, 2),
		"bot_left": Vector2i(0, 4), "bot_mid": Vector2i(2, 4), "bot_right": Vector2i(0, 4),
		"oneway": Vector2i(0, 0), "oneway_alt": Vector2i(1, 0),
	},
	"dark_castle": {
		"path": "res://Tilesets/DarkCastleTileset.tres",
		"top_left": Vector2i(0, 0), "top_mid": Vector2i(4, 4), "top_mid_alt": Vector2i(1, 0), "top_right": Vector2i(0, 0),
		"mid_left": Vector2i(0, 0), "center": Vector2i(0, 4), "mid_right": Vector2i(1, 0),
		"bot_left": Vector2i(0, 4), "bot_mid": Vector2i(1, 4), "bot_right": Vector2i(0, 4),
		"oneway": Vector2i(4, 3), "oneway_alt": Vector2i(2, 4),
	},
	"shadow_crypt": {
		"path": "res://Tilesets/DarkCastleTileset.tres",
		"top_left": Vector2i(0, 0), "top_mid": Vector2i(1, 0), "top_mid_alt": Vector2i(4, 4), "top_right": Vector2i(0, 0),
		"mid_left": Vector2i(0, 4), "center": Vector2i(1, 4), "mid_right": Vector2i(0, 4),
		"bot_left": Vector2i(0, 4), "bot_mid": Vector2i(1, 4), "bot_right": Vector2i(0, 4),
		"oneway": Vector2i(4, 3), "oneway_alt": Vector2i(2, 4),
	},
	"cursed_swamp": {
		"path": "res://Tilesets/SwampTileset.tres",
		"top_left": Vector2i(0, 0), "top_mid": Vector2i(1, 0), "top_mid_alt": Vector2i(2, 0), "top_right": Vector2i(3, 0),
		"mid_left": Vector2i(3, 4), "center": Vector2i(3, 4), "mid_right": Vector2i(3, 4),
		"bot_left": Vector2i(3, 4), "bot_mid": Vector2i(3, 4), "bot_right": Vector2i(3, 4),
		"oneway": Vector2i(0, 4), "oneway_alt": Vector2i(1, 4),
	},
}

var _tile_def: Dictionary = TILESET_DEFS["default"]
var _t_oneway: Vector2i = Vector2i(48, 1)
var _t_oneway_alt: Vector2i = Vector2i(49, 1)
var _solid_grid: Array = []
var _lantern_xs: Array = []

const BIOME_KEYS: Array[String] = [
	"water_cave",
	"crystal_indigo",
	"crystal_emerald",
	"crystal_amethyst",
	"crystal_crimson",
	"nebula_void",
	"nebula_toxic",
	"nebula_astral",
	"deep_ruins",
	"abyssal_grotto",
	"verdant_plains",
	"verdant_caverns",
	"verdant_twilight",
	"jungle_canopy",
	"foozle_lab",
	"foozle_reactor",
	"desert_dunes",
	"central_city",
	"volcanic_core",
	"cryo_glacier",
	"dark_castle",
	"shadow_crypt",
	"cursed_swamp",
]

var biome_key: String = "crystal_indigo"
var room_archetype: String = "bowl"

var _ts_main: TileSet
var _tex_lantern: Texture2D
var _tex_cave_bg: Texture2D
var _scn_player: PackedScene
var _scn_next_level: PackedScene
var _scn_mineral: PackedScene
var _scn_breakable: PackedScene
var _scn_chest: PackedScene
var _scn_slime: PackedScene
var _scn_bat: PackedScene
var _scn_golem: PackedScene
var _scn_skull: PackedScene
var _scn_aegis: PackedScene
var _scn_leaper: PackedScene
var _scn_boar: PackedScene
var _scn_bee: PackedScene
var _scn_snail: PackedScene
var _scn_expansion_mob: PackedScene

var _tm: TileMap
var _lantern_idx: int = 0
var _mineral_idx: int = 0
var _enemy_idx: int = 0
var _occupied_x: Array[float] = []
var _treasure_choice_spots: Array[Vector2] = []
var _treasure_bonus_spot: Vector2 = Vector2.ZERO


func _ready() -> void:
	randomize()
	_load_resources()
	_pick_biome_and_archetype()
	_apply_biome_tileset()
	_generate_room()


func _apply_biome_tileset() -> void:
	_tile_def = TILESET_DEFS.get(biome_key, TILESET_DEFS["default"])
	_ts_main = load(String(_tile_def["path"]))
	_t_oneway = _tile_def["oneway"]
	_t_oneway_alt = _tile_def["oneway_alt"]


func _load_resources() -> void:
	_ts_main = load("res://Tilesets/Tileset.tres")
	_tex_lantern = load("res://Assets/CaveBackgrounds & Stuff/lantern.png")
	_tex_cave_bg = load("res://Assets/CaveBackgrounds & Stuff/awesomeCavePixelArt.png")
	_scn_player = load("res://Scenes/Player/Astronaut.tscn")
	_scn_next_level = load("res://Scenes/next_level.tscn")
	_scn_mineral = load("res://Scenes/Mineral.tscn")
	_scn_breakable = load("res://Scenes/BreakableProp.tscn")
	_scn_chest = load("res://Scenes/UpgradeChest.tscn")
	_scn_slime = load("res://Scenes/Enemies/enemySlime.tscn")
	_scn_bat = load("res://Scenes/Enemies/enemyBat.tscn")
	_scn_golem = load("res://Scenes/Enemies/golem.tscn")
	_scn_skull = load("res://Scenes/Enemies/enemySkull.tscn")
	_scn_aegis = load("res://Scenes/Enemies/aegisGuard.tscn")
	_scn_leaper = load("res://Scenes/Enemies/voidLeaper.tscn")
	_scn_boar = load("res://Scenes/Enemies/Forest/forestBoar.tscn")
	_scn_bee = load("res://Scenes/Enemies/Forest/forestBee.tscn")
	_scn_snail = load("res://Scenes/Enemies/Forest/forestSnail.tscn")
	_scn_expansion_mob = SCN_EXPANSION_MOB


func _pick_biome_and_archetype() -> void:
	var planet_key := GlobalScript.selected_planet
	var planet_def: Dictionary = GlobalScript.PLANET_DEFS.get(planet_key, GlobalScript.PLANET_DEFS["cavern_prime"])
	var planet_biomes: Array = planet_def["biomes"]

	if Randomizer.is_boss_room:
		var arena_list: Array = BOSS_ARENAS_BY_PLANET.get(planet_key, BOSS_ARENAS_BY_PLANET["cavern_prime"])
		var ba_pool := arena_list.filter(func(a: String) -> bool: return a != Randomizer.last_boss_arena)
		if ba_pool.is_empty():
			ba_pool = arena_list
		room_archetype = String(ba_pool.pick_random())
		Randomizer.last_boss_arena = room_archetype

		match room_archetype:
			"boss_verdant_grove", "boss_verdant_hollow":
				if planet_key == "dark_citadel":
					biome_key = "shadow_crypt" if randf() < 0.5 else "dark_castle"
				else:
					biome_key = "jungle_canopy" if randf() < 0.45 else "verdant_plains"
			"boss_verdant_quarry":
				biome_key = "verdant_caverns"
			"boss_lab_reactor":
				biome_key = "foozle_reactor"
			"boss_lab_hangar", "boss_lab_cryovault":
				biome_key = "central_city" if planet_key == "central_city" else "foozle_lab"
			"boss_cavern_colosseum":
				if planet_key == "desert_dunes":
					biome_key = "desert_dunes"
				else:
					biome_key = "crystal_crimson" if randf() < 0.5 else "crystal_amethyst"
			"boss_cavern_chasm":
				if planet_key == "volcanic_core":
					biome_key = "volcanic_core"
				else:
					biome_key = "abyssal_grotto" if randf() < 0.4 else ("water_cave" if randf() < 0.5 else "nebula_void")
			"boss_cavern_spire":
				if planet_key == "cryo_glacier":
					biome_key = "cryo_glacier"
				else:
					biome_key = "nebula_astral" if randf() < 0.5 else "crystal_indigo"
			"boss_desert_colosseum":
				biome_key = "desert_dunes"
			"boss_city_rooftop":
				biome_key = "central_city"
			"boss_volcanic_caldera":
				biome_key = "volcanic_core"
			"boss_cryo_glacier":
				biome_key = "cryo_glacier"
			"boss_citadel_throne":
				biome_key = "dark_castle" if randf() < 0.6 else "shadow_crypt"
			_:
				biome_key = String(planet_biomes.pick_random())
		if not (biome_key in planet_biomes):
			biome_key = String(planet_biomes.pick_random())
		Randomizer.last_biome = biome_key
		return

	if Randomizer.is_treasure_room:
		var t_pool := planet_biomes.filter(func(b: String) -> bool: return b != Randomizer.last_biome)
		if t_pool.is_empty():
			t_pool = planet_biomes
		biome_key = String(t_pool.pick_random())
		Randomizer.last_biome = biome_key
		var vault_layouts: Array[String] = ["vault_dais", "vault_bridges", "vault_shrine", "vault_alcoves"]
		var v_pool := vault_layouts.filter(func(v: String) -> bool: return v != Randomizer.last_treasure_layout)
		room_archetype = String(v_pool.pick_random()) if not v_pool.is_empty() else "vault_dais"
		Randomizer.last_treasure_layout = room_archetype
		return

	if Randomizer.is_hot_spring_room:
		match planet_key:
			"verdant_wilds":
				biome_key = String(["cursed_swamp", "jungle_canopy", "verdant_caverns"].pick_random())
			"foozle_lab":
				biome_key = "foozle_lab"
			"desert_dunes":
				biome_key = "desert_dunes"
			"central_city":
				biome_key = "central_city"
			"volcanic_core":
				biome_key = "volcanic_core"
			"cryo_glacier":
				biome_key = "cryo_glacier"
			"dark_citadel":
				biome_key = "shadow_crypt"
			_:
				biome_key = "water_cave"
		if not (biome_key in planet_biomes):
			biome_key = String(planet_biomes.pick_random())
		Randomizer.last_biome = biome_key
		room_archetype = "hot_spring_sanctuary"
		return

	var b_pool := planet_biomes.filter(func(b: String) -> bool: return b != Randomizer.last_biome)
	if b_pool.is_empty():
		b_pool = planet_biomes
	biome_key = String(b_pool.pick_random())
	Randomizer.last_biome = biome_key

	var archetypes: Array[String] = [
		"bowl", "shaft", "bridges", "vault", "gauntlet", "arena_tiers",
		"canopy_zigzag", "stepped_ravine", "split_keep", "sky_islands", "twin_towers", "sunken_crypt",
	]
	var a_pool := archetypes.filter(func(a: String) -> bool: return a != Randomizer.last_archetype)
	room_archetype = a_pool.pick_random()
	Randomizer.last_archetype = room_archetype


func _generate_room() -> void:
	_occupied_x.clear()
	_treasure_choice_spots.clear()
	_treasure_bonus_spot = Vector2.ZERO
	var w: int = 36
	var h: int = 20
	var player_tile := Vector2(4, 18)
	var exit_tile := Vector2(31, 18)
	var boss_tile := Vector2(24, 15)
	var enemy_spots: Array[Vector3] = []
	var mineral_spots: Array[Vector3] = []

	match room_archetype:
		"vault_dais":
			# Grand stepped central stone dais for the 2 linked free choices + elevated side alcove for bonus chest
			w = 28
			h = 16
			_init_shell(w, h)
			_fill_rect(8, h - 3, 17, h - 3)
			_fill_rect(10, h - 4, 15, h - 4)
			_oneway(19, 23, h - 6)
			_oneway(4, 7, h - 6)
			player_tile = Vector2(4, h - 2)
			exit_tile = Vector2(w - 4, h - 2)
			_treasure_choice_spots = [Vector2(11.0, float(h - 4)), Vector2(14.0, float(h - 4))]
			_treasure_bonus_spot = Vector2(21.0, float(h - 6))
			_place_lanterns(w, [6, 12, 16, 22])

		"vault_bridges":
			# Twin hanging catwalks with choices perched high across the gallery and bonus chest in the central floor bay
			w = 30
			h = 17
			_init_shell(w, h)
			_fill_rect(2, h - 4, 6, h - 3)
			_fill_rect(w - 7, h - 4, w - 3, h - 3)
			_oneway(8, 13, h - 6)
			_oneway(16, 21, h - 6)
			_oneway(12, 17, h - 10)
			player_tile = Vector2(4, h - 4)
			exit_tile = Vector2(w - 4, h - 4)
			_treasure_choice_spots = [Vector2(10.0, float(h - 6)), Vector2(19.0, float(h - 6))]
			_treasure_bonus_spot = Vector2(14.0, float(h - 2))
			_place_lanterns(w, [7, 15, 23])

		"vault_shrine":
			# Asymmetric descending sanctum: raised left entry stepping down into a wide lantern-lit vault floor
			w = 26
			h = 16
			_init_shell(w, h)
			_fill_rect(2, h - 5, 6, h - 3)
			_fill_rect(7, h - 3, 8, h - 3)
			_oneway(10, 16, h - 7)
			_oneway(18, 22, h - 5)
			player_tile = Vector2(4, h - 5)
			exit_tile = Vector2(w - 4, h - 2)
			_treasure_choice_spots = [Vector2(11.0, float(h - 2)), Vector2(15.0, float(h - 2))]
			_treasure_bonus_spot = Vector2(20.0, float(h - 5))
			_place_lanterns(w, [6, 13, 20])

		"vault_alcoves", "treasure_sanctuary":
			# Pillared relic gallery with twin choice bays and a flanking side vault
			w = 30
			h = 16
			_init_shell(w, h)
			_fill_rect(12, 2, 13, 5)
			_fill_rect(17, 2, 18, 5)
			_fill_rect(8, h - 3, 17, h - 3)
			_oneway(4, 7, h - 6)
			_oneway(11, 18, h - 8)
			_oneway(22, 25, h - 6)
			player_tile = Vector2(4, h - 2)
			exit_tile = Vector2(w - 4, h - 2)
			_treasure_choice_spots = [Vector2(10.0, float(h - 3)), Vector2(15.0, float(h - 3))]
			_treasure_bonus_spot = Vector2(21.0, float(h - 2))
			_place_lanterns(w, [6, 10, 15, 22])

		"hot_spring_sanctuary":
			w = 28
			h = 16
			_init_shell(w, h)
			# Raised stone banks flanking a 1-tile recessed thermal basin (x=9..18, floor at y=h-2)
			_fill_rect(2, h - 3, 8, h - 3)
			_fill_rect(19, h - 3, w - 3, h - 3)
			_oneway(4, 7, h - 7)
			_oneway(w - 8, w - 5, h - 7)
			player_tile = Vector2(4, h - 3)
			exit_tile = Vector2(w - 4, h - 3)
			_place_lanterns(w, [6, 11, 16, 21])

		"bowl":
			w = randi_range(34, 40)
			h = randi_range(18, 20)
			_init_shell(w, h)
			var mid := w / 2
			var pw := randi_range(2, 4)
			_fill_rect(mid - pw / 2, h - 6, mid + pw / 2, h - 3)
			var side_y := h - 7
			_oneway(4, mid - pw / 2 - 2, side_y)
			_oneway(mid + pw / 2 + 2, w - 5, side_y)
			_oneway(mid - 5, mid + 5, side_y - 4)
			player_tile = Vector2(4, h - 2)
			exit_tile = Vector2(w - 5, h - 2)
			_place_lanterns(w, [6, mid, w - 7])
			mineral_spots.append(Vector3(mid + 1, side_y - 4, 1))
			enemy_spots.append(Vector3(mid - 5, h - 3, 0))
			enemy_spots.append(Vector3(mid + 5, h - 3, 0))
			enemy_spots.append(Vector3(7, side_y - 2, 2))
			enemy_spots.append(Vector3(w - 8, side_y - 2, 2))
			enemy_spots.append(Vector3(mid, 5, 1))

		"boss_cavern_colosseum":
			w = 44
			h = 20
			_init_shell(w, h)
			var mid := w / 2
			# Open amphitheater floor + tiered one-way bleachers & central dais
			_oneway(mid - 4, mid + 4, h - 5)
			_oneway(4, 11, h - 6)
			_oneway(w - 12, w - 5, h - 6)
			_oneway(10, 16, h - 10)
			_oneway(w - 17, w - 11, h - 10)
			_oneway(mid - 6, mid + 6, h - 12)
			player_tile = Vector2(4, h - 2)
			boss_tile = Vector2(mid + 6, h - 4)
			_place_lanterns(w, [7, 15, mid, w - 16, w - 8])

		"boss_cavern_chasm":
			w = 42
			h = 22
			_init_shell(w, h)
			var mid := w / 2
			# Open cavern floor + twin suspended crystal bridges
			_oneway(4, 12, h - 6)
			_oneway(mid - 5, mid + 5, h - 6)
			_oneway(w - 13, w - 5, h - 6)
			_oneway(9, 16, h - 11)
			_oneway(w - 17, w - 10, h - 11)
			_oneway(mid - 6, mid + 6, h - 14)
			player_tile = Vector2(5, h - 2)
			boss_tile = Vector2(w - 9, h - 4)
			_place_lanterns(w, [6, 14, mid, w - 15, w - 7])

		"boss_cavern_spire":
			w = 38
			h = 24
			_init_shell(w, h)
			var mid := w / 2
			# Suspended upper obsidian spire with open floor & staggered climbing ledges
			_fill_rect(mid - 2, 4, mid + 2, 10)
			_oneway(5, 12, h - 6)
			_oneway(w - 13, w - 6, h - 6)
			_oneway(8, 15, h - 11)
			_oneway(w - 16, w - 9, h - 11)
			_oneway(mid - 6, mid + 6, h - 8)
			player_tile = Vector2(4, h - 2)
			boss_tile = Vector2(w - 8, h - 4)
			_place_lanterns(w, [6, mid, w - 7])

		"boss_verdant_grove":
			w = 44
			h = 20
			_init_shell(w, h)
			var mid := w / 2
			# Ancient Canopy Clearing: open forest floor + canopy branch decks
			_oneway(6, 13, h - 6)
			_oneway(w - 14, w - 7, h - 6)
			_oneway(mid - 4, mid + 4, h - 5)
			_oneway(mid - 8, mid + 8, h - 10)
			player_tile = Vector2(5, h - 2)
			boss_tile = Vector2(w - 9, h - 4)
			_place_lanterns(w, [7, 16, mid, w - 17, w - 8])

		"boss_verdant_quarry":
			w = 42
			h = 22
			_init_shell(w, h)
			var mid := w / 2
			# Terraced Mine Excavation: open floor + multi-tier scaffolding bridges
			_oneway(4, 11, h - 5)
			_oneway(w - 12, w - 5, h - 5)
			_oneway(8, 15, h - 9)
			_oneway(w - 16, w - 9, h - 9)
			_oneway(mid - 6, mid + 6, h - 11)
			_oneway(mid - 4, mid + 4, h - 6)
			player_tile = Vector2(5, h - 2)
			boss_tile = Vector2(mid + 6, h - 4)
			_place_lanterns(w, [6, 14, mid, w - 15, w - 7])

		"boss_verdant_hollow":
			w = 40
			h = 22
			_init_shell(w, h)
			var mid := w / 2
			# Overgrown Ruin Courtyard: overhead broken stone archways & elevated battlements
			_fill_rect(10, 4, 12, h - 10)
			_fill_rect(w - 13, 4, w - 11, h - 10)
			_oneway(4, 10, h - 6)
			_oneway(w - 11, w - 5, h - 6)
			_oneway(13, w - 14, h - 9)
			player_tile = Vector2(4, h - 2)
			boss_tile = Vector2(mid + 4, h - 4)
			_place_lanterns(w, [6, 14, w - 15, w - 7])

		"boss_lab_reactor":
			w = 42
			h = 22
			_init_shell(w, h)
			var mid := w / 2
			# Core Reactor Chamber: overhead suspended reactor core + open floor & catwalks
			_fill_rect(mid - 3, 4, mid + 3, 8)
			_oneway(4, 12, h - 6)
			_oneway(w - 13, w - 5, h - 6)
			_oneway(mid - 6, mid + 6, h - 6)
			_oneway(7, 15, 10)
			_oneway(w - 16, w - 8, 10)
			player_tile = Vector2(4, h - 2)
			boss_tile = Vector2(mid + 6, h - 4)
			_place_lanterns(w, [6, 14, mid, w - 15, w - 7])

		"boss_lab_hangar":
			w = 46
			h = 20
			_init_shell(w, h)
			var mid := w / 2
			# Orbital Testing Bay: completely open runway + 3 staggered hydraulic catwalks
			_oneway(4, 11, h - 6)
			_oneway(w - 12, w - 5, h - 6)
			_oneway(mid - 8, mid + 8, h - 7)
			_oneway(8, 15, h - 11)
			_oneway(w - 16, w - 9, h - 11)
			_oneway(mid - 5, mid + 5, h - 12)
			player_tile = Vector2(4, h - 2)
			boss_tile = Vector2(w - 9, h - 4)
			_place_lanterns(w, [7, 15, mid, w - 16, w - 8])

		"boss_lab_cryovault":
			w = 38
			h = 24
			_init_shell(w, h)
			var mid := w / 2
			# Bio-Containment Spire: open floor + side elevator-shaft decks & central decks
			_oneway(4, 10, h - 6)
			_oneway(w - 11, w - 5, h - 6)
			_oneway(4, 10, h - 12)
			_oneway(w - 11, w - 5, h - 12)
			_oneway(mid - 6, mid + 6, h - 9)
			_oneway(mid - 4, mid + 4, h - 15)
			player_tile = Vector2(4, h - 2)
			boss_tile = Vector2(mid + 4, h - 4)
			_place_lanterns(w, [6, mid, w - 7])

		"boss_desert_colosseum":
			w = 44
			h = 20
			_init_shell(w, h)
			var mid := w / 2
			_oneway(5, 12, h - 6)
			_oneway(w - 13, w - 6, h - 6)
			_oneway(mid - 6, mid + 6, h - 6)
			_oneway(mid - 5, mid + 5, h - 11)
			player_tile = Vector2(4, h - 2)
			boss_tile = Vector2(w - 9, h - 4)
			_place_lanterns(w, [8, mid, w - 9])

		"boss_city_rooftop":
			w = 46
			h = 20
			_init_shell(w, h)
			var mid := w / 2
			_oneway(4, 11, h - 6)
			_oneway(w - 12, w - 5, h - 6)
			_oneway(mid - 7, mid + 7, h - 7)
			_oneway(9, 15, h - 11)
			_oneway(w - 16, w - 10, h - 11)
			player_tile = Vector2(4, h - 2)
			boss_tile = Vector2(w - 9, h - 4)
			_place_lanterns(w, [7, 15, mid, w - 16, w - 8])

		"boss_volcanic_caldera":
			w = 44
			h = 22
			_init_shell(w, h)
			var mid := w / 2
			_fill_rect(mid - 3, h - 5, mid + 3, h - 3)
			_oneway(4, 11, h - 6)
			_oneway(w - 12, w - 5, h - 6)
			_oneway(10, 17, h - 10)
			_oneway(w - 18, w - 11, h - 10)
			_oneway(mid - 6, mid + 6, h - 13)
			player_tile = Vector2(4, h - 2)
			boss_tile = Vector2(w - 8, h - 4)
			_place_lanterns(w, [6, 14, mid, w - 15, w - 7])

		"boss_cryo_glacier":
			w = 42
			h = 22
			_init_shell(w, h)
			var mid := w / 2
			_oneway(4, 11, h - 6)
			_oneway(w - 12, w - 5, h - 6)
			_oneway(mid - 5, mid + 5, h - 8)
			_oneway(8, 14, h - 12)
			_oneway(w - 15, w - 9, h - 12)
			player_tile = Vector2(4, h - 2)
			boss_tile = Vector2(w - 8, h - 4)
			_place_lanterns(w, [6, mid, w - 7])

		"boss_citadel_throne":
			w = 44
			h = 22
			_init_shell(w, h)
			var mid := w / 2
			_fill_rect(10, 4, 11, h - 11)
			_fill_rect(w - 12, 4, w - 11, h - 11)
			_oneway(4, 11, h - 6)
			_oneway(w - 12, w - 5, h - 6)
			_oneway(mid - 6, mid + 6, h - 6)
			_oneway(13, w - 14, h - 10)
			player_tile = Vector2(4, h - 2)
			boss_tile = Vector2(w - 9, h - 4)
			_place_lanterns(w, [6, 14, mid, w - 15, w - 7])

		"shaft":
			w = randi_range(28, 32)
			h = randi_range(22, 26)
			_init_shell(w, h)
			var mid := w / 2
			_fill_rect(mid - 1, 9, mid + 2, h - 6)
			_fill_rect(w - 8, 7, w - 3, 9)
			var y := h - 6
			var left_side := true
			while y >= 8:
				if left_side:
					_oneway(4, mid - 2, y)
					mineral_spots.append(Vector3(6, y, 1))
					enemy_spots.append(Vector3(8, y - 2, 2 if y < h - 8 else 0))
				else:
					var rx_end := (w - 9) if y <= 10 else (w - 5)
					_oneway(mid + 3, rx_end, y)
					enemy_spots.append(Vector3(mid + 4 if y <= 10 else w - 8, y - 2, 0 if y > 12 else 1))
				left_side = not left_side
				y -= 4
			player_tile = Vector2(4, h - 2)
			exit_tile = Vector2(w - 5, 7) # Flush on top of upper-right ledge
			_place_lanterns(w, [6, w - 7])
			mineral_spots.append(Vector3(mid, 9, 1))

		"bridges":
			w = randi_range(36, 42)
			h = randi_range(18, 20)
			_init_shell(w, h)
			var p1 := w / 3
			var p2 := (w * 2) / 3
			_fill_rect(p1 - 2, h - 5, p1 + 2, h - 3)
			_fill_rect(p2 - 2, h - 5, p2 + 2, h - 3)
			_oneway(4, p1 - 3, h - 9)
			_oneway(p1 + 3, p2 - 3, h - 10)
			_oneway(p2 + 3, w - 5, h - 9)
			player_tile = Vector2(4, h - 2)
			exit_tile = Vector2(w - 5, h - 2)
			_place_lanterns(w, [7, w / 2, w - 8])
			mineral_spots.append(Vector3(w / 2, h - 10, 1))
			enemy_spots.append(Vector3(w / 2, h - 3, 0))
			enemy_spots.append(Vector3(p2 + 4, h - 3, 0))
			enemy_spots.append(Vector3(p1, h - 11, 2))
			enemy_spots.append(Vector3(p2, 5, 1))

		"vault":
			w = randi_range(36, 42)
			h = randi_range(19, 21)
			_init_shell(w, h)
			var div := w / 2
			_fill_rect(div - 1, 2, div + 1, 6)
			_fill_rect(div - 1, h - 6, div + 1, h - 3)
			_oneway(6, div - 3, h - 7)
			_oneway(div + 3, w - 7, h - 7)
			_oneway(div + 5, w - 9, h - 11)
			player_tile = Vector2(4, h - 2)
			exit_tile = Vector2(w - 5, h - 2)
			_place_lanterns(w, [8, w - 9])
			var is_treasure := randf() < 0.25
			if is_treasure:
				for tx in [8, div + 5, div + 9]:
					mineral_spots.append(Vector3(tx, h - 7, 1))
			else:
				mineral_spots.append(Vector3(div + 7, h - 11, 1))
			enemy_spots.append(Vector3(10, h - 3, 0))
			enemy_spots.append(Vector3(div + 7, h - 3, 0))
			enemy_spots.append(Vector3(10, h - 9, 2))
			enemy_spots.append(Vector3(div + 8, 5, 1))

		"gauntlet":
			w = randi_range(42, 48)
			h = randi_range(19, 21)
			_init_shell(w, h)
			var step_x := w / 4
			for i in range(1, 4):
				var px := step_x * i
				var py := h - randi_range(5, 7)
				_fill_rect(px - 1, py, px + 1, h - 3)
				_oneway(px - 5, px - 2, py)
				_oneway(px + 2, px + 5, py - 4)
				enemy_spots.append(Vector3(px, py - 1, 0))
				enemy_spots.append(Vector3(px + 3, 5, 1 if i % 2 == 0 else 2))
			player_tile = Vector2(4, h - 2)
			exit_tile = Vector2(w - 5, h - 2)
			_place_lanterns(w, [6, w / 2, w - 7])
			mineral_spots.append(Vector3(w / 2, h - 8, 1))

		"arena_tiers":
			w = randi_range(36, 42)
			h = randi_range(20, 22)
			_init_shell(w, h)
			var mid := w / 2
			_oneway(5, mid - 4, h - 6)
			_oneway(mid + 4, w - 6, h - 6)
			_oneway(mid - 6, mid + 6, h - 10)
			_oneway(7, 13, h - 13)
			_oneway(w - 14, w - 8, h - 13)
			player_tile = Vector2(4, h - 2)
			exit_tile = Vector2(w - 5, h - 2)
			_place_lanterns(w, [8, mid, w - 9])
			mineral_spots.append(Vector3(mid, h - 10, 1))
			enemy_spots.append(Vector3(mid - 6, h - 3, 0))
			enemy_spots.append(Vector3(mid + 6, h - 3, 0))
			enemy_spots.append(Vector3(9, h - 8, 0))
			enemy_spots.append(Vector3(w - 10, h - 8, 2))
			enemy_spots.append(Vector3(mid, 5, 1))

		"canopy_zigzag":
			w = randi_range(38, 44)
			h = randi_range(22, 24)
			_init_shell(w, h)
			var mid := w / 2
			_fill_rect(10, h - 5, 12, h - 3)
			_fill_rect(w - 13, h - 5, w - 11, h - 3)
			_oneway(4, 12, h - 7)
			_oneway(14, 24, h - 10)
			_oneway(6, 15, h - 14)
			_oneway(mid + 2, w - 5, h - 8)
			_oneway(mid - 3, w - 8, h - 13)
			player_tile = Vector2(4, h - 2)
			exit_tile = Vector2(w - 6, h - 8)
			_place_lanterns(w, [7, mid, w - 8])
			mineral_spots.append(Vector3(10, h - 14, 1))
			enemy_spots.append(Vector3(mid, h - 3, 0))
			enemy_spots.append(Vector3(18, h - 12, 0))
			enemy_spots.append(Vector3(w - 10, h - 10, 2))
			enemy_spots.append(Vector3(12, 6, 1))
			enemy_spots.append(Vector3(w - 14, 6, 1))

		"stepped_ravine":
			w = randi_range(38, 42)
			h = randi_range(20, 22)
			_init_shell(w, h)
			var mid := w / 2
			_fill_rect(2, h - 5, 8, h - 3)
			_fill_rect(w - 9, h - 5, w - 3, h - 3)
			_fill_rect(mid - 2, h - 4, mid + 2, h - 3)
			_oneway(9, mid - 3, h - 7)
			_oneway(mid + 3, w - 10, h - 7)
			_oneway(mid - 6, mid + 6, h - 11)
			player_tile = Vector2(5, h - 5)
			exit_tile = Vector2(w - 6, h - 5)
			_place_lanterns(w, [6, mid, w - 7])
			mineral_spots.append(Vector3(mid, h - 11, 2))
			enemy_spots.append(Vector3(11, h - 3, 0))
			enemy_spots.append(Vector3(w - 12, h - 3, 0))
			enemy_spots.append(Vector3(mid, h - 6, 0))
			enemy_spots.append(Vector3(mid - 5, 6, 1))
			enemy_spots.append(Vector3(mid + 5, 7, 2))

		"split_keep":
			w = randi_range(36, 40)
			h = randi_range(22, 24)
			_init_shell(w, h)
			var mid := w / 2
			_fill_rect(mid - 2, 7, mid + 2, h - 7)
			_oneway(4, mid - 3, h - 7)
			_oneway(mid + 3, w - 5, h - 7)
			_oneway(5, mid - 3, h - 13)
			_oneway(mid + 3, w - 6, h - 13)
			player_tile = Vector2(4, h - 2)
			exit_tile = Vector2(w - 5, h - 2)
			_place_lanterns(w, [7, mid - 5, mid + 5, w - 8])
			mineral_spots.append(Vector3(8, h - 13, 1))
			enemy_spots.append(Vector3(mid - 7, h - 3, 0))
			enemy_spots.append(Vector3(mid + 7, h - 3, 0))
			enemy_spots.append(Vector3(mid - 6, h - 9, 2))
			enemy_spots.append(Vector3(mid + 6, h - 15, 1))
			enemy_spots.append(Vector3(w - 8, h - 9, 0))

		"sky_islands":
			w = randi_range(40, 44)
			h = randi_range(22, 24)
			_init_shell(w, h)
			var mid := w / 2
			_fill_rect(10, h - 7, 15, h - 5)
			_fill_rect(w - 16, h - 7, w - 11, h - 5)
			_fill_rect(mid - 3, h - 12, mid + 3, h - 10)
			_oneway(4, 9, h - 6)
			_oneway(w - 10, w - 5, h - 6)
			_oneway(16, w - 17, h - 5)
			player_tile = Vector2(4, h - 2)
			exit_tile = Vector2(w - 5, h - 2)
			_place_lanterns(w, [7, mid, w - 8])
			mineral_spots.append(Vector3(mid, h - 12, 2))
			enemy_spots.append(Vector3(12, h - 9, 0))
			enemy_spots.append(Vector3(w - 13, h - 9, 0))
			enemy_spots.append(Vector3(mid, h - 3, 0))
			enemy_spots.append(Vector3(mid - 7, 6, 1))
			enemy_spots.append(Vector3(mid + 7, 6, 2))

		"twin_towers":
			w = randi_range(38, 42)
			h = randi_range(22, 24)
			_init_shell(w, h)
			var mid := w / 2
			_fill_rect(10, h - 10, 13, h - 3)
			_fill_rect(w - 14, h - 10, w - 11, h - 3)
			_oneway(4, 9, h - 6)
			_oneway(w - 10, w - 5, h - 6)
			_oneway(14, w - 15, h - 7)
			_oneway(14, w - 15, h - 12)
			player_tile = Vector2(4, h - 2)
			exit_tile = Vector2(w - 5, h - 2)
			_place_lanterns(w, [6, mid, w - 7])
			mineral_spots.append(Vector3(mid, h - 12, 1))
			enemy_spots.append(Vector3(mid, h - 3, 0))
			enemy_spots.append(Vector3(11, h - 12, 2))
			enemy_spots.append(Vector3(w - 12, h - 12, 2))
			enemy_spots.append(Vector3(mid, h - 9, 0))
			enemy_spots.append(Vector3(mid, 6, 1))

		"sunken_crypt":
			w = randi_range(38, 44)
			h = randi_range(20, 22)
			_init_shell(w, h)
			var mid := w / 2
			_fill_rect(2, h - 6, 7, h - 3)
			_fill_rect(w - 8, h - 6, w - 3, h - 3)
			_fill_rect(mid - 6, 2, mid + 6, 5)
			_oneway(8, mid - 2, h - 7)
			_oneway(mid + 2, w - 9, h - 7)
			_oneway(mid - 5, mid + 5, h - 11)
			player_tile = Vector2(4, h - 6)
			exit_tile = Vector2(w - 5, h - 6)
			_place_lanterns(w, [6, 12, w - 13, w - 7])
			mineral_spots.append(Vector3(mid, h - 11, 2))
			enemy_spots.append(Vector3(mid - 5, h - 3, 0))
			enemy_spots.append(Vector3(mid + 5, h - 3, 0))
			enemy_spots.append(Vector3(11, h - 9, 0))
			enemy_spots.append(Vector3(w - 12, h - 9, 2))
			enemy_spots.append(Vector3(mid, 8, 1))

	_paint_autotiled_terrain(w, h)
	_spawn_lanterns(w)

	_occupied_x.append(player_tile.x)
	_occupied_x.append(exit_tile.x)

	if Randomizer.is_boss_room:
		_spawn_biome_decor(w, h, false)
		var cx := float(w) * 8.0
		var fy := float(h - 2) * 16.0
		set_meta("boss_portal_left", Vector2(cx - 64.0, fy))
		set_meta("boss_portal_right", Vector2(cx + 64.0, fy))
		_finalize_boss_room(w, h, player_tile, boss_tile)
		return

	if Randomizer.is_treasure_room:
		_spawn_biome_decor(w, h, false)
		_finalize_treasure_room(w, h, player_tile, exit_tile)
		return

	if Randomizer.is_hot_spring_room:
		_spawn_biome_decor(w, h, false)
		_finalize_hot_spring_room(w, h, player_tile, exit_tile)
		return

	for ms in mineral_spots:
		_spawn_mineral(ms.x, ms.y, int(ms.z))

	# Spawn Relics first near safe floor spots, then scatter BreakableProps & Biome Decor/Traps
	_spawn_room_relics(w, h)
	_spawn_floor_breakables(w, h)
	_spawn_ceiling_stalactites(w, h, player_tile)
	_spawn_biome_decor(w, h, true)

	var target_enemies := Randomizer.get_target_enemy_count()
	if target_enemies > enemy_spots.size():
		var extra_spots := _collect_extra_enemy_spots(w, h, player_tile, enemy_spots, target_enemies - enemy_spots.size())
		enemy_spots.append_array(extra_spots)
	enemy_spots.shuffle()
	for i in mini(target_enemies, enemy_spots.size()):
		var es := enemy_spots[i]
		_spawn_enemy_by_kind(es.x, es.y, int(es.z))

	_finalize_room(w, h, player_tile, exit_tile)


func _init_shell(w: int, h: int) -> void:
	var bg := TextureRect.new()
	bg.name = "TextureRect"
	bg.texture = _tex_cave_bg
	bg.visible = false
	add_child(bg)

	_tm = TileMap.new()
	_tm.name = "TileMap"
	_tm.tile_set = _ts_main
	add_child(_tm)

	_lantern_xs.clear()
	_solid_grid.clear()
	for _y in range(h):
		var row: Array[bool] = []
		row.resize(w)
		row.fill(false)
		_solid_grid.append(row)

	for x in range(w):
		_solid_grid[0][x] = true
		_solid_grid[1][x] = true
		_solid_grid[h - 2][x] = true
		_solid_grid[h - 1][x] = true
	for y in range(1, h - 1):
		_solid_grid[y][0] = true
		_solid_grid[y][1] = true
		_solid_grid[y][w - 2] = true
		_solid_grid[y][w - 1] = true


func _fill_rect(x0: int, y0: int, x1: int, y1: int) -> void:
	for y in range(y0, y1 + 1):
		if y < 0 or y >= _solid_grid.size():
			continue
		for x in range(x0, x1 + 1):
			if x >= 0 and x < _solid_grid[y].size():
				_solid_grid[y][x] = true


func _is_solid_at(x: int, y: int, w: int, h: int) -> bool:
	if x < 0 or x >= w or y < 0 or y >= h:
		return true
	return bool(_solid_grid[y][x])


func _paint_autotiled_terrain(w: int, h: int) -> void:
	for y in range(h):
		for x in range(w):
			if not bool(_solid_grid[y][x]):
				continue
			var up := _is_solid_at(x, y - 1, w, h)
			var down := _is_solid_at(x, y + 1, w, h)
			var left := _is_solid_at(x - 1, y, w, h)
			var right := _is_solid_at(x + 1, y, w, h)

			var tile: Vector2i
			if not up and not left:
				tile = _tile_def["top_left"]
			elif not up and not right:
				tile = _tile_def["top_right"]
			elif not up:
				tile = _tile_def["top_mid"] if x % 2 == 0 else _tile_def["top_mid_alt"]
			elif not down and not left:
				tile = _tile_def["bot_left"]
			elif not down and not right:
				tile = _tile_def["bot_right"]
			elif not down:
				tile = _tile_def["bot_mid"]
			elif not left:
				tile = _tile_def["mid_left"]
			elif not right:
				tile = _tile_def["mid_right"]
			else:
				tile = _tile_def["center"]
			_tm.set_cell(0, Vector2i(x, y), 0, tile)


func _oneway(x0: int, x1: int, y: int) -> void:
	if x1 < x0:
		return
	for x in range(x0, x1 + 1):
		if y >= 0 and y < _solid_grid.size() and x >= 0 and x < _solid_grid[y].size() and bool(_solid_grid[y][x]):
			continue
		_tm.set_cell(0, Vector2i(x, y), 0, _t_oneway if x % 2 == 0 else _t_oneway_alt)


func _is_clear_floor_spot(tx: int, floor_y: int) -> bool:
	var td_floor := _tm.get_cell_tile_data(0, Vector2i(tx, floor_y))
	var is_solid := td_floor != null and td_floor.get_collision_polygons_count(0) > 0
	var above_empty := _tm.get_cell_source_id(0, Vector2i(tx, floor_y - 1)) == -1
	if not is_solid or not above_empty:
		return false
	for ox in _occupied_x:
		if absf(float(tx) - ox) < 2.2:
			return false
	return true


func _is_clear_saw_span(tx: int, floor_y: int) -> bool:
	for x in range(tx - 2, tx + 3):
		if floor_y < 0 or floor_y >= _solid_grid.size() or floor_y - 1 < 0:
			return false
		if x < 0 or x >= _solid_grid[floor_y].size():
			return false
		if not bool(_solid_grid[floor_y][x]) or bool(_solid_grid[floor_y - 1][x]):
			return false
		var td_floor := _tm.get_cell_tile_data(0, Vector2i(x, floor_y))
		if td_floor == null or td_floor.get_collision_polygons_count(0) <= 0:
			return false
		if _tm.get_cell_source_id(0, Vector2i(x, floor_y - 1)) != -1:
			return false
	return true


func _place_lanterns(_w: int, xs: Array) -> void:
	_lantern_xs = xs.duplicate()


func _spawn_lanterns(w: int) -> void:
	for lx in _lantern_xs:
		if lx <= 2 or lx >= w - 3:
			continue
		# Find lowest solid ceiling tile in upper band so lantern hangs flush from ceiling underside
		var ceil_bottom_y := 2
		for cy in range(1, 5):
			var td := _tm.get_cell_tile_data(0, Vector2i(lx, cy))
			if td and td.get_collision_polygons_count(0) > 0:
				ceil_bottom_y = cy + 1
		if _tm.get_cell_source_id(0, Vector2i(lx, ceil_bottom_y)) != -1:
			continue
		_lantern_idx += 1
		if biome_key in ["foozle_lab", "foozle_reactor", "central_city"]:
			var fixture := Node2D.new()
			fixture.name = "LabFixture" if _lantern_idx == 1 else "LabFixture%d" % _lantern_idx
			fixture.position = Vector2(lx * 16 + 8, ceil_bottom_y * 16)
			add_child(fixture)

			var housing := ColorRect.new()
			housing.position = Vector2(-10, 0)
			housing.size = Vector2(20, 4)
			housing.color = Color(0.16, 0.22, 0.30)
			fixture.add_child(housing)

			var is_city := biome_key == "central_city"
			var led := ColorRect.new()
			led.position = Vector2(-8, 3)
			led.size = Vector2(16, 2)
			led.color = Color(0.96, 0.36, 1.0) if is_city else Color(0.55, 0.96, 1.0)
			fixture.add_child(led)

			var pl := PointLight2D.new()
			pl.name = "PointLight2D"
			pl.position = Vector2(0, 10)
			pl.color = Color(0.92, 0.42, 1.0) if is_city else Color(0.58, 0.94, 1.0)
			pl.energy = 0.78
			fixture.add_child(pl)
		else:
			var l := Sprite2D.new()
			l.name = "Lantern" if _lantern_idx == 1 else "Lantern%d" % _lantern_idx
			l.texture = _tex_lantern
			# Top-anchored flush to ceiling underside
			l.offset = Vector2(0, 12)
			l.position = Vector2(lx * 16 + 8, ceil_bottom_y * 16)
			add_child(l)

			var pl := PointLight2D.new()
			pl.name = "PointLight2D"
			pl.position = Vector2(0, 14)
			if biome_key == "cryo_glacier":
				pl.color = Color(0.56, 0.92, 1.0)
			elif biome_key == "volcanic_core":
				pl.color = Color(1.0, 0.46, 0.20)
			elif biome_key == "dark_castle":
				pl.color = Color(0.84, 0.46, 1.0)
			elif biome_key == "shadow_crypt":
				pl.color = Color(1.0, 0.36, 0.48)
			elif biome_key == "cursed_swamp":
				pl.color = Color(0.50, 1.0, 0.62)
			else:
				pl.color = Color(1.0, 0.74, 0.45)
			pl.energy = 0.85
			l.add_child(pl)


func _spawn_mineral(tx: float, ty: float, val: int) -> void:
	_mineral_idx += 1
	var m := _scn_mineral.instantiate() as Node2D
	m.name = "Mineral_%d" % _mineral_idx
	m.position = Vector2(tx * 16.0 + 8.0, ty * 16.0 - 5.0)
	m.set("value", val)
	add_child(m)


func _spawn_ceiling_stalactites(w: int, h: int, player_tile: Vector2) -> void:
	if not SCN_STALACTITE or biome_key in ["foozle_lab", "foozle_reactor", "verdant_plains", "verdant_twilight", "desert_dunes", "central_city", "jungle_canopy", "dark_castle", "shadow_crypt"]:
		return
	var candidates: Array[Vector2i] = []
	for tx in range(7, w - 7, 2):
		if absf(float(tx) - player_tile.x) < 4.0:
			continue
		var ceil_y := -1
		for cy in range(1, 5):
			var td := _tm.get_cell_tile_data(0, Vector2i(tx, cy))
			if td and td.get_collision_polygons_count(0) > 0:
				ceil_y = cy
		if ceil_y < 1:
			continue
		var clear_below := true
		for dy in range(1, 5):
			if _tm.get_cell_source_id(0, Vector2i(tx, ceil_y + dy)) != -1:
				clear_below = false
				break
		if clear_below:
			candidates.append(Vector2i(tx, ceil_y + 1))
	candidates.shuffle()
	var count := mini(randi_range(2, 4), candidates.size())
	for i in count:
		var spot := candidates[i]
		var st := SCN_STALACTITE.instantiate() as Node2D
		st.position = Vector2(float(spot.x) * 16.0 + 8.0, float(spot.y) * 16.0)
		add_child(st)


func _spawn_floor_breakables(w: int, h: int) -> void:
	if not _scn_breakable:
		return
	var floor_y := h - 2
	var candidates: Array[int] = []
	for x in range(7, w - 7):
		if _is_clear_floor_spot(x, floor_y):
			candidates.append(x)
	candidates.shuffle()
	var prop_pool: Array[String] = ["crate", "urn", "barrel"]
	if biome_key in ["foozle_lab", "foozle_reactor"]:
		prop_pool = ["canister", "barrel", "crate"]
	elif biome_key in ["verdant_plains", "verdant_twilight", "verdant_caverns"]:
		prop_pool = ["urn", "crate", "barrel"]

	var spawned := 0
	for cx in candidates:
		if not _is_clear_floor_spot(cx, floor_y):
			continue
		spawned += 1
		_occupied_x.append(float(cx))
		var b := _scn_breakable.instantiate() as Node2D
		b.name = "Breakable_%d" % spawned
		b.set("prop_type", prop_pool.pick_random())
		# Exact floor top surface (y = floor_y * 16), matching BreakableProp bottom-center origin
		b.position = Vector2(cx * 16.0 + 8.0, float(floor_y) * 16.0)
		add_child(b)
		if spawned >= 4:
			break


func _spawn_room_relics(w: int, h: int) -> void:
	if not _scn_chest:
		return
	var should_spawn := false
	if Randomizer.rooms_cleared > 0 and Randomizer.rooms_cleared % 3 == 0:
		should_spawn = true
	elif not Randomizer.last_room_had_chest:
		should_spawn = randf() < 0.60
	else:
		should_spawn = randf() < 0.20

	Randomizer.last_room_had_chest = false
	if not should_spawn:
		return

	var floor_y := h - 2
	var keys: Array = GlobalScript.RELIC_DEFS.keys()
	keys.shuffle()

	for cx in [8, 12, w - 11, w - 8]:
		if cx >= w - 6 or not _is_clear_floor_spot(cx, floor_y):
			continue
		_occupied_x.append(float(cx))
		var chest := _scn_chest.instantiate() as Area2D
		chest.name = "UpgradeChest_1"
		chest.position = Vector2(float(cx) * 16.0 + 8.0, float(floor_y) * 16.0)
		chest.set("relic_id", keys[0])
		chest.set("gold_cost", 18 + Randomizer.get_loop() * 10)
		add_child(chest)
		Randomizer.last_room_had_chest = true
		break


func _collect_extra_enemy_spots(w: int, h: int, player_tile: Vector2, existing: Array[Vector3], needed: int) -> Array[Vector3]:
	var result: Array[Vector3] = []
	if needed <= 0:
		return result
	var ground_candidates: Array[Vector3] = []
	var air_candidates: Array[Vector3] = []
	for y in range(4, h - 2):
		for x in range(4, w - 4):
			if _is_solid_at(x, y, w, h):
				continue
			if absf(float(x) - player_tile.x) < 7.0 and Vector2(float(x), float(y)).distance_to(player_tile) < 7.0:
				continue
			if _is_solid_at(x, y + 1, w, h):
				ground_candidates.append(Vector3(x, y, 0))
			elif y <= h - 6:
				air_candidates.append(Vector3(x, y, 1 if (x + y) % 2 == 0 else 2))
	ground_candidates.shuffle()
	air_candidates.shuffle()
	var combined: Array[Vector3] = []
	var g_i := 0
	var a_i := 0
	while g_i < ground_candidates.size() or a_i < air_candidates.size():
		if g_i < ground_candidates.size():
			combined.append(ground_candidates[g_i])
			g_i += 1
		if a_i < air_candidates.size():
			combined.append(air_candidates[a_i])
			a_i += 1
	for cand in combined:
		if result.size() >= needed:
			break
		var cand_xy := Vector2(cand.x, cand.y)
		var too_close := false
		for ex in existing:
			if cand_xy.distance_to(Vector2(ex.x, ex.y)) < 2.5:
				too_close = true
				break
		if too_close:
			continue
		for rs in result:
			if cand_xy.distance_to(Vector2(rs.x, rs.y)) < 2.5:
				too_close = true
				break
		if not too_close:
			result.append(cand)
	return result


func _apply_elite_variant(e: Node2D) -> void:
	if not is_instance_valid(e):
		return
	e.set_meta("is_elite", true)
	e.scale *= 1.16
	var hc := e.get_node_or_null("HealthComponent")
	if hc:
		hc.MAX_HEALTH *= 1.65
		hc.health = hc.MAX_HEALTH
	if "runIntoDamage" in e:
		e.runIntoDamage += 1.0
	if "maxSpeed" in e:
		e.maxSpeed *= 1.12
	var elite_tint := Color(1.28, 0.72, 0.72)
	var spr := e.get_node_or_null("Sprite") as CanvasItem
	if spr == null:
		spr = e.get_node_or_null("Sprite2D") as CanvasItem
	if spr:
		spr.modulate = elite_tint
	if "_base_modulate" in e:
		e._base_modulate = elite_tint
	var glow := PointLight2D.new()
	glow.color = Color(1.0, 0.28, 0.22)
	glow.energy = 0.42
	glow.texture_scale = 0.65
	glow.blend_mode = Light2D.BLEND_MODE_ADD
	glow.texture = Juice.get_glow_tex()
	e.add_child(glow)


func _spawn_enemy_by_kind(tx: float, ty: float, kind: int) -> void:
	_enemy_idx += 1
	var scn := _scn_slime
	var exp_mob_type := ""
	var exp_tint := Color.WHITE
	var loop_idx := Randomizer.get_loop()
	var deep := Randomizer.rooms_cleared >= 4 or loop_idx >= 1

	match biome_key:
		"desert_dunes":
			if kind == 0:
				var r := randf()
				if r < 0.36:
					exp_mob_type = "crab"
				elif r < 0.70:
					exp_mob_type = "pebble"
				else:
					exp_mob_type = "rat"
			else:
				exp_mob_type = "bone_skull" if randf() < 0.65 else "dusk_bat"
		"central_city":
			if kind == 0:
				var r := randf()
				if r < 0.38:
					exp_mob_type = "rat"
				elif r < 0.70 and _scn_aegis:
					scn = _scn_aegis
				elif _scn_leaper:
					scn = _scn_leaper
				else:
					exp_mob_type = "rat"
			else:
				exp_mob_type = "bone_skull"
				exp_tint = Color(0.72, 0.96, 1.0)
		"volcanic_core":
			if kind == 0:
				var r := randf()
				if r < 0.28:
					exp_mob_type = "demon_imp"
				elif r < 0.56:
					exp_mob_type = "blood_fiend"
				elif r < 0.78:
					exp_mob_type = "pebble"
					exp_tint = Color(1.0, 0.66, 0.46)
				else:
					exp_mob_type = "spiked_slime"
					exp_tint = Color(1.0, 0.52, 0.32)
			else:
				exp_mob_type = "bone_skull"
				exp_tint = Color(1.0, 0.74, 0.54)
		"cryo_glacier":
			if kind == 0:
				var r := randf()
				if r < 0.38:
					exp_mob_type = "spiked_slime"
					exp_tint = Color(0.66, 0.92, 1.0)
				elif r < 0.74:
					exp_mob_type = "pebble"
					exp_tint = Color(0.74, 0.94, 1.0)
				elif _scn_aegis:
					scn = _scn_aegis
				else:
					exp_mob_type = "pebble"
			else:
				exp_mob_type = "dusk_bat"
				exp_tint = Color(0.72, 0.94, 1.0)
		"dark_castle":
			if kind == 0:
				var r := randf()
				if r < 0.34:
					exp_mob_type = "blood_fiend"
				elif r < 0.68:
					exp_mob_type = "demon_imp"
				else:
					exp_mob_type = "rat"
			else:
				exp_mob_type = "bone_skull" if randf() < 0.52 else "dusk_bat"
		"shadow_crypt":
			if kind == 0:
				var r := randf()
				if r < 0.40:
					exp_mob_type = "demon_imp"
				elif r < 0.76:
					exp_mob_type = "blood_fiend"
				else:
					exp_mob_type = "rat"
			else:
				exp_mob_type = "bone_skull" if randf() < 0.62 else "dusk_bat"
		"cursed_swamp":
			if kind == 0:
				var r := randf()
				if r < 0.36:
					exp_mob_type = "crab"
					exp_tint = Color(0.78, 1.0, 0.78)
				elif r < 0.70:
					exp_mob_type = "spiked_slime"
					exp_tint = Color(0.74, 0.96, 0.70)
				else:
					exp_mob_type = "blood_fiend"
			else:
				exp_mob_type = "dusk_bat" if randf() < 0.65 else "bone_skull"
		"jungle_canopy":
			if kind == 0:
				var r := randf()
				if r < 0.34:
					exp_mob_type = "spiked_slime"
				elif r < 0.64:
					exp_mob_type = "crab"
				else:
					scn = _scn_boar
			else:
				if randf() < 0.50:
					exp_mob_type = "dusk_bat"
				else:
					scn = _scn_bee
		"verdant_plains", "verdant_caverns", "verdant_twilight":
			if kind == 0:
				var vr := randf()
				if loop_idx >= 1 and _scn_aegis and vr < 0.22:
					scn = _scn_aegis
				elif vr < 0.48:
					scn = _scn_boar
				elif vr < 0.78:
					scn = _scn_snail
				else:
					exp_mob_type = "spiked_slime"
			else:
				if loop_idx >= 1 and _scn_skull and randf() < 0.28:
					scn = _scn_skull
				else:
					scn = _scn_bee if randf() < 0.65 else _scn_bat
		"abyssal_grotto":
			if kind == 0:
				var r := randf()
				if r < 0.36:
					exp_mob_type = "pebble"
				elif r < 0.66:
					scn = _scn_golem
				elif _scn_leaper:
					scn = _scn_leaper
				else:
					scn = _scn_slime
			else:
				exp_mob_type = "dusk_bat" if randf() < 0.60 else "bone_skull"
		_:
			if kind == 0:
				var tactical_bonus := room_archetype in ["vault", "bridges", "gauntlet"] or Randomizer.rooms_cleared >= 1
				var r := randf()
				if deep and _scn_aegis and r < 0.30:
					scn = _scn_aegis
				elif deep and _scn_leaper and r < 0.60:
					scn = _scn_leaper
				elif deep and r < 0.88:
					scn = _scn_golem
				elif tactical_bonus and _scn_aegis and r < 0.24:
					scn = _scn_aegis
				elif tactical_bonus and _scn_leaper and r < 0.48:
					scn = _scn_leaper
				elif r < 0.68:
					scn = _scn_golem
				elif r < 0.84:
					exp_mob_type = "pebble"
				else:
					scn = _scn_slime
			elif kind == 1:
				scn = _scn_bat
			else:
				scn = _scn_skull

	var sx := int(round(tx))
	var sy := int(round(ty))
	var h_rows := _solid_grid.size()
	var w_cols := (_solid_grid[0] as Array).size() if h_rows > 0 else 0
	if sy >= 0 and sy < h_rows and sx >= 0 and sx < w_cols and bool(_solid_grid[sy][sx]):
		var found := false
		for radius in range(1, 4):
			var offsets: Array[Vector2i] = [
				Vector2i(0, -radius), Vector2i(-radius, 0), Vector2i(radius, 0),
				Vector2i(-radius, -1), Vector2i(radius, -1),
			]
			for off: Vector2i in offsets:
				var nx: int = sx + off.x
				var ny: int = sy + off.y
				if ny >= 2 and ny < h_rows - 2 and nx >= 2 and nx < w_cols - 2 and not bool(_solid_grid[ny][nx]):
					sx = nx
					sy = ny
					found = true
					break
			if found:
				break
	var e: Node2D
	if exp_mob_type != "" and _scn_expansion_mob:
		e = _scn_expansion_mob.instantiate() as Node2D
		e.set("mob_type", exp_mob_type)
		e.set("tint_color", exp_tint)
	else:
		e = scn.instantiate() as Node2D
	e.name = "Enemy_%d" % _enemy_idx
	e.position = Vector2(float(sx) * 16.0 + 8.0, float(sy) * 16.0)
	e.add_to_group("Enemies", true)
	add_child(e)
	if randf() < Randomizer.get_elite_chance():
		_apply_elite_variant(e)
	AtmosphereManager.prepare_enemy_dormant(e)


func _spawn_swaying_veg(parent: Node, tex_path: String, hframes_cnt: int, pos: Vector2, tint: Color = Color.WHITE, scl: float = 1.0) -> void:
	var tex := load(tex_path) as Texture2D
	if not tex:
		return
	var spr := Sprite2D.new()
	spr.texture = tex
	spr.hframes = hframes_cnt
	spr.scale = Vector2(scl, scl)
	spr.offset = Vector2(0, -float(tex.get_height()) * 0.5)
	spr.position = pos
	spr.modulate = tint
	spr.set_script(preload("res://Scripts/SwayingProp.gd"))
	parent.add_child(spr)


func _spawn_biome_decor(w: int, h: int, allow_hazards: bool = true) -> void:
	var floor_y := h - 2
	# Container Node2D prevents AtmosphereManager._setup_cave_parallax from hiding direct negative-z Sprite2D children
	var decor_root := Node2D.new()
	decor_root.name = "BiomeDecor"
	decor_root.z_index = -1
	add_child(decor_root)

	if biome_key in ["verdant_plains", "verdant_caverns", "verdant_twilight", "jungle_canopy"]:
		var rocks_tex := load("res://Assets/HighForest/Legacy-Fantasy - High Forest 2.3/Assets/Props-Rocks.png") as Texture2D
		var hf_tiles_tex := load("res://Assets/HighForest/Legacy-Fantasy - High Forest 2.3/Assets/Tiles.png") as Texture2D
		var bldgs_tex := load("res://Assets/HighForest/Legacy-Fantasy - High Forest 2.3/Assets/Buildings.png") as Texture2D
		var tree_path := "res://Assets/HighForest/Legacy-Fantasy - High Forest 2.3/Trees/Green-Tree.png"
		if biome_key == "verdant_twilight":
			tree_path = "res://Assets/HighForest/Legacy-Fantasy - High Forest 2.3/Trees/Golden-Tree.png"
		elif biome_key == "verdant_caverns":
			tree_path = "res://Assets/HighForest/Legacy-Fantasy - High Forest 2.3/Trees/Dark-Tree.png"
		var tree_tex := load(tree_path) as Texture2D
		var tree_rects: Array[Rect2] = [
			Rect2(5, 1092, 70, 108),
			Rect2(6, 944, 88, 144),
		]
		var mossy_rock_rects: Array[Rect2] = [
			Rect2(132, 114, 44, 46),
			Rect2(212, 132, 59, 28),
			Rect2(6, 82, 55, 78),
		]
		var bare_rock_rects: Array[Rect2] = [
			Rect2(6, 2, 55, 78),
			Rect2(212, 52, 59, 28),
		]
		var mush_rects: Array[Rect2] = [
			Rect2(256, 240, 32, 32),
			Rect2(288, 240, 32, 32),
			Rect2(320, 240, 16, 32),
		]
		var bush_rect := Rect2(272, 0, 128, 48)
		if biome_key == "verdant_twilight":
			bush_rect = Rect2(272, 48, 128, 48)
		elif biome_key == "verdant_caverns":
			bush_rect = Rect2(272, 144, 128, 48)
		var placed := 0
		for tx in range(6, w - 6, 4):
			if placed >= 6:
				break
			var td_floor := _tm.get_cell_tile_data(0, Vector2i(tx, floor_y))
			var above_empty := _tm.get_cell_source_id(0, Vector2i(tx, floor_y - 1)) == -1
			if not td_floor or td_floor.get_collision_polygons_count(0) <= 0 or not above_empty:
				continue
			var flat_span := _is_solid_at(tx - 1, floor_y, w, h) and _is_solid_at(tx + 1, floor_y, w, h)
			var pos := Vector2(float(tx) * 16.0 + 8.0, float(floor_y) * 16.0)
			if biome_key == "jungle_canopy" and placed % 2 == 1:
				var veg_path := "res://Assets/Expansion/Vegetation/veg_group.png" if placed == 1 else "res://Assets/Expansion/Vegetation/veg_grass.png"
				_spawn_swaying_veg(decor_root, veg_path, 6, pos, Color(0.84, 1.0, 0.86), 0.9)
				placed += 1
				continue
			var spr := Sprite2D.new()
			if biome_key == "verdant_caverns":
				if placed == 2 and bldgs_tex and flat_span:
					var mr := Rect2(272, 208, 128, 160)
					spr.texture = bldgs_tex
					spr.region_enabled = true
					spr.region_rect = mr
					spr.scale = Vector2(0.42, 0.42)
					spr.offset = Vector2(0, -mr.size.y * 0.5)
					spr.modulate = Color(0.84, 0.86, 0.82)
				elif placed % 3 == 0 and hf_tiles_tex:
					var mr := mush_rects[(placed / 3) % mush_rects.size()]
					spr.texture = hf_tiles_tex
					spr.region_enabled = true
					spr.region_rect = mr
					spr.scale = Vector2(0.68, 0.68)
					spr.offset = Vector2(0, -mr.size.y * 0.5)
				elif placed % 3 == 1 and hf_tiles_tex and flat_span:
					var rp := Rect2(0, 336, 80, 32)
					spr.texture = hf_tiles_tex
					spr.region_enabled = true
					spr.region_rect = rp
					spr.scale = Vector2(0.62, 0.62)
					spr.offset = Vector2(0, -rp.size.y * 0.5)
				elif rocks_tex:
					var rr := bare_rock_rects[placed % bare_rock_rects.size()]
					spr.texture = rocks_tex
					spr.region_enabled = true
					spr.region_rect = rr
					spr.scale = Vector2(0.52, 0.52)
					spr.offset = Vector2(0, -rr.size.y * 0.5)
					spr.modulate = Color(0.82, 0.84, 0.80)
			else:
				if tree_tex and placed % 2 == 0 and flat_span:
					var tr := tree_rects[(placed / 2) % tree_rects.size()]
					spr.texture = tree_tex
					spr.region_enabled = true
					spr.region_rect = tr
					var ts := 0.64 if tr.size.y < 120.0 else 0.54
					spr.scale = Vector2(ts, ts)
					spr.offset = Vector2(0, -tr.size.y * 0.5)
					if biome_key == "jungle_canopy":
						spr.modulate = Color(0.84, 1.04, 0.90)
				elif placed == 1 and hf_tiles_tex and flat_span:
					spr.texture = hf_tiles_tex
					spr.region_enabled = true
					spr.region_rect = bush_rect
					spr.scale = Vector2(0.52, 0.52)
					spr.offset = Vector2(0, -bush_rect.size.y * 0.5)
				elif placed == 3 and bldgs_tex and flat_span:
					var lr := Rect2(16, 160, 46, 16)
					spr.texture = bldgs_tex
					spr.region_enabled = true
					spr.region_rect = lr
					spr.scale = Vector2(0.82, 0.82)
					spr.offset = Vector2(0, -lr.size.y * 0.5)
				elif placed == 5 and hf_tiles_tex:
					var mr := mush_rects[0]
					spr.texture = hf_tiles_tex
					spr.region_enabled = true
					spr.region_rect = mr
					spr.scale = Vector2(0.65, 0.65)
					spr.offset = Vector2(0, -mr.size.y * 0.5)
				elif rocks_tex:
					var rr := mossy_rock_rects[placed % mossy_rock_rects.size()]
					spr.texture = rocks_tex
					spr.region_enabled = true
					spr.region_rect = rr
					var rs := 0.46 if rr.size.y > 60.0 else 0.58
					spr.scale = Vector2(rs, rs)
					spr.offset = Vector2(0, -rr.size.y * 0.5)
			if spr.texture == null:
				spr.queue_free()
				continue
			spr.position = pos
			decor_root.add_child(spr)
			placed += 1
	elif biome_key in ["foozle_lab", "foozle_reactor"]:
		var decor_paths := [
			"res://Assets/SciFiLab/Foozle_2DT0001_Science_Fiction_Labs_Tileset/Decor/Individual_PNGs/decor_1.png",
			"res://Assets/SciFiLab/Foozle_2DT0001_Science_Fiction_Labs_Tileset/Decor/Individual_PNGs/decor_2.png",
			"res://Assets/SciFiLab/Foozle_2DT0001_Science_Fiction_Labs_Tileset/Decor/Individual_PNGs/decor_5.png",
			"res://Assets/SciFiLab/Foozle_2DT0001_Science_Fiction_Labs_Tileset/Decor/Individual_PNGs/decor_7.png",
		]
		var placed_d := 0
		for tx in range(7, w - 7, 5):
			if placed_d >= 4:
				break
			var td_floor := _tm.get_cell_tile_data(0, Vector2i(tx, floor_y))
			var above_empty := _tm.get_cell_source_id(0, Vector2i(tx, floor_y - 1)) == -1
			if not td_floor or td_floor.get_collision_polygons_count(0) <= 0 or not above_empty:
				continue
			var tex := load(decor_paths[placed_d % decor_paths.size()]) as Texture2D
			if tex:
				var spr := Sprite2D.new()
				spr.texture = tex
				spr.scale = Vector2(0.7, 0.7)
				spr.offset = Vector2(0, -float(tex.get_height()) * 0.5)
				spr.position = Vector2(float(tx) * 16.0 + 8.0, float(floor_y) * 16.0)
				decor_root.add_child(spr)
				placed_d += 1
		if allow_hazards:
			var haz_scr := load("res://Scripts/LabHazard.gd")
			if haz_scr:
				var traps := 0
				for tx in range(10, w - 8, 9):
					if traps >= 2 or not _is_clear_floor_spot(tx, floor_y):
						continue
					var htype := "spikes"
					if traps == 1 and _is_clear_saw_span(tx, floor_y):
						htype = "saw"
					if htype == "saw":
						for sx in range(tx - 2, tx + 3):
							_occupied_x.append(float(sx))
					else:
						_occupied_x.append(float(tx))
					var haz := Area2D.new()
					haz.set_script(haz_scr)
					haz.set("hazard_type", htype)
					haz.position = Vector2(float(tx) * 16.0 + 8.0, float(floor_y) * 16.0)
					add_child(haz)
					traps += 1
	elif biome_key == "desert_dunes":
		var trees := [
			"res://Assets/Expansion/Desert/tree01.png",
			"res://Assets/Expansion/Desert/tree02.png",
			"res://Assets/Expansion/Desert/tree03.png",
			"res://Assets/Expansion/Desert/tree04.png",
		]
		var rocks := [
			"res://Assets/Expansion/Desert/rocks1.png",
			"res://Assets/Expansion/Desert/rocks2.png",
			"res://Assets/Expansion/Desert/rocks3.png",
			"res://Assets/Expansion/Desert/rocks4.png",
			"res://Assets/Expansion/Desert/rocks5.png",
			"res://Assets/Expansion/Desert/rocks6.png",
		]
		var atlas := load("res://Assets/Expansion/Desert/00Atlas.png") as Texture2D
		var placed := 0
		for tx in range(5, w - 5, 4):
			if placed >= 6:
				break
			var td_floor := _tm.get_cell_tile_data(0, Vector2i(tx, floor_y))
			var above_empty := _tm.get_cell_source_id(0, Vector2i(tx, floor_y - 1)) == -1
			if not td_floor or td_floor.get_collision_polygons_count(0) <= 0 or not above_empty:
				continue
			var pos := Vector2(float(tx) * 16.0 + 8.0, float(floor_y) * 16.0)
			var spr := Sprite2D.new()
			if placed % 3 == 0:
				var tex := load(trees[placed % trees.size()]) as Texture2D
				if tex:
					spr.texture = tex
					spr.offset = Vector2(0, -float(tex.get_height()) * 0.5)
			elif placed % 3 == 1 and atlas:
				spr.texture = atlas
				spr.region_enabled = true
				spr.region_rect = Rect2(64, 64, 32, 16)
				spr.offset = Vector2(0, -8)
			else:
				var rtex := load(rocks[placed % rocks.size()]) as Texture2D
				if rtex:
					spr.texture = rtex
					spr.offset = Vector2(0, -float(rtex.get_height()) * 0.5)
			spr.position = pos
			decor_root.add_child(spr)
			placed += 1
	elif biome_key == "central_city":
		var b_tex := load("res://Assets/Expansion/City/Buildings.png") as Texture2D
		var p_tex := load("res://Assets/Expansion/City/Props-01.png") as Texture2D
		var floor_b_rects: Array[Rect2] = [
			Rect2(338, 50, 29, 43),
			Rect2(145, 1, 31, 46),
		]
		var floor_p_rects: Array[Rect2] = [
			Rect2(16, 192, 64, 32),
			Rect2(82, 179, 44, 29),
			Rect2(0, 0, 48, 32),
		]
		var wall_b_rects: Array[Rect2] = [
			Rect2(227, 67, 42, 42),
			Rect2(355, 99, 43, 43),
		]
		var placed := 0
		for tx in range(6, w - 6, 5):
			if placed >= 5:
				break
			var td_floor := _tm.get_cell_tile_data(0, Vector2i(tx, floor_y))
			var above_empty := _tm.get_cell_source_id(0, Vector2i(tx, floor_y - 1)) == -1
			if not td_floor or td_floor.get_collision_polygons_count(0) <= 0 or not above_empty:
				continue
			var spr := Sprite2D.new()
			if placed % 2 == 0 and b_tex:
				var r := floor_b_rects[(placed / 2) % floor_b_rects.size()]
				spr.texture = b_tex
				spr.region_enabled = true
				spr.region_rect = r
				spr.scale = Vector2(0.85, 0.85)
				spr.offset = Vector2(0, -r.size.y * 0.5)
				spr.modulate = Color(0.82, 0.78, 0.96, 0.82)
			elif p_tex:
				var r := floor_p_rects[placed % floor_p_rects.size()]
				spr.texture = p_tex
				spr.region_enabled = true
				spr.region_rect = r
				spr.offset = Vector2(0, -r.size.y * 0.5)
			spr.position = Vector2(float(tx) * 16.0 + 8.0, float(floor_y) * 16.0)
			decor_root.add_child(spr)
			placed += 1
		# Wall-mounted neon signs & upper windows only on open background wall tiles
		var placed_w := 0
		for tx in range(8, w - 8, 7):
			if placed_w >= 4:
				break
			if _is_solid_at(tx, floor_y - 3, w, h):
				continue
			var w_spr := Sprite2D.new()
			if placed_w % 2 == 0 and p_tex:
				var r := Rect2(16, 176, 32, 15)
				w_spr.texture = p_tex
				w_spr.region_enabled = true
				w_spr.region_rect = r
				w_spr.modulate = Color(1.0, 0.92, 1.0, 0.92)
			elif b_tex:
				var r := wall_b_rects[(placed_w / 2) % wall_b_rects.size()]
				w_spr.texture = b_tex
				w_spr.region_enabled = true
				w_spr.region_rect = r
				w_spr.scale = Vector2(0.75, 0.75)
				w_spr.modulate = Color(0.78, 0.76, 0.96, 0.78)
			w_spr.position = Vector2(float(tx) * 16.0 + 8.0, float(floor_y - 3) * 16.0)
			decor_root.add_child(w_spr)
			placed_w += 1
	elif biome_key == "cursed_swamp":
		var swamp_paths := [
			"res://Assets/Expansion/Swamp/Tree_1_16x16.png",
			"res://Assets/Expansion/Swamp/Mushroom_1_16x16.png",
			"res://Assets/Expansion/Swamp/Cattails_1_16x16.png",
			"res://Assets/Expansion/Swamp/Tree_2_16x16.png",
			"res://Assets/Expansion/Swamp/Bush_1_16x16.png",
			"res://Assets/Expansion/Swamp/Bramble_1_16x16.png",
		]
		var placed := 0
		for tx in range(5, w - 5, 4):
			if placed >= 7:
				break
			var td_floor := _tm.get_cell_tile_data(0, Vector2i(tx, floor_y))
			var above_empty := _tm.get_cell_source_id(0, Vector2i(tx, floor_y - 1)) == -1
			if not td_floor or td_floor.get_collision_polygons_count(0) <= 0 or not above_empty:
				continue
			var pos := Vector2(float(tx) * 16.0 + 8.0, float(floor_y) * 16.0)
			if placed in [2, 5]:
				_spawn_swaying_veg(decor_root, "res://Assets/Expansion/Vegetation/veg_small.png", 6, pos, Color(0.66, 0.92, 0.72), 0.95)
				placed += 1
				continue
			var path_s: String = swamp_paths[placed % swamp_paths.size()]
			var tex := load(path_s) as Texture2D
			if tex:
				var spr := Sprite2D.new()
				spr.texture = tex
				var sc := 1.4 if "Tree_" in path_s else 1.15
				spr.scale = Vector2(sc, sc)
				spr.offset = Vector2(0, -float(tex.get_height()) * 0.5)
				spr.position = pos
				decor_root.add_child(spr)
				if "Mushroom" in path_s:
					var ml := PointLight2D.new()
					ml.color = Color(0.76, 0.42, 1.0)
					ml.energy = 0.55
					ml.texture_scale = 0.65
					ml.blend_mode = Light2D.BLEND_MODE_ADD
					ml.texture = Juice.get_glow_tex()
					ml.position = Vector2(0, -8)
					spr.add_child(ml)
			placed += 1
	elif biome_key == "dark_castle":
		var dc_tex := load("res://Assets/Expansion/StarterTiles/DarkCastle.png") as Texture2D
		if dc_tex:
			var placed := 0
			for tx in range(6, w - 6, 5):
				if placed >= 5:
					break
				if _is_solid_at(tx, floor_y - 3, w, h):
					continue
				var spr := Sprite2D.new()
				spr.texture = dc_tex
				spr.region_enabled = true
				var y_pos := float(floor_y - 3) * 16.0
				if placed % 3 == 0:
					spr.region_rect = Rect2(48, 0, 16, 32) # crimson dragon banner
					spr.scale = Vector2(1.15, 1.15)
				elif placed % 3 == 1:
					spr.region_rect = Rect2(32, 0, 16, 16) # wall torch
					var tl := PointLight2D.new()
					tl.color = Color(1.0, 0.62, 0.28)
					tl.energy = 0.72
					tl.texture_scale = 0.85
					tl.blend_mode = Light2D.BLEND_MODE_ADD
					tl.texture = Juice.get_glow_tex()
					spr.add_child(tl)
				else:
					spr.region_rect = Rect2(48, 32, 32, 16) # gothic window / gargoyle
				spr.position = Vector2(float(tx) * 16.0 + 8.0, y_pos)
				decor_root.add_child(spr)
				placed += 1
	elif biome_key == "shadow_crypt":
		var dc_tex := load("res://Assets/Expansion/StarterTiles/DarkCastle.png") as Texture2D
		if dc_tex:
			var placed := 0
			for tx in range(6, w - 6, 5):
				if placed >= 5:
					break
				if _is_solid_at(tx, floor_y - 3, w, h):
					continue
				var spr := Sprite2D.new()
				spr.texture = dc_tex
				spr.region_enabled = true
				var y_pos := float(floor_y - 3) * 16.0
				if placed % 3 == 0:
					spr.region_rect = Rect2(16, 16, 16, 32) # barred iron cell
					spr.scale = Vector2(1.1, 1.1)
				elif placed % 3 == 1:
					spr.region_rect = Rect2(64, 16, 16, 16) # crimson blood-moon crest
					var bl := PointLight2D.new()
					bl.color = Color(1.0, 0.30, 0.44)
					bl.energy = 0.70
					bl.texture_scale = 0.85
					bl.blend_mode = Light2D.BLEND_MODE_ADD
					bl.texture = Juice.get_glow_tex()
					spr.add_child(bl)
				else:
					spr.region_rect = Rect2(48, 48, 16, 32) # carved stone gargoyle
				spr.position = Vector2(float(tx) * 16.0 + 8.0, y_pos)
				decor_root.add_child(spr)
				placed += 1
		var monolith_paths := [
			"res://Assets/Expansion/CaveMonoliths/monolith_1.png",
			"res://Assets/Expansion/CaveMonoliths/monolith_2.png",
			"res://Assets/Expansion/CaveMonoliths/monolith_3.png",
		]
		var placed_m := 0
		for tx in range(7, w - 7, 7):
			if placed_m >= 3:
				break
			var td_floor := _tm.get_cell_tile_data(0, Vector2i(tx, floor_y))
			var above_empty := _tm.get_cell_source_id(0, Vector2i(tx, floor_y - 1)) == -1
			if not td_floor or td_floor.get_collision_polygons_count(0) <= 0 or not above_empty:
				continue
			var mtex := load(monolith_paths[placed_m % monolith_paths.size()]) as Texture2D
			if mtex:
				var mspr := Sprite2D.new()
				mspr.texture = mtex
				mspr.modulate = Color(0.54, 0.38, 0.62, 0.88)
				mspr.offset = Vector2(0, -float(mtex.get_height()) * 0.5)
				mspr.position = Vector2(float(tx) * 16.0 + 8.0, float(floor_y) * 16.0)
				decor_root.add_child(mspr)
				placed_m += 1
	elif biome_key in ["abyssal_grotto", "volcanic_core", "cryo_glacier"]:
		var rock_paths := [
			"res://Assets/Expansion/CaveMonoliths/monolith_1.png",
			"res://Assets/Expansion/CaveMonoliths/monolith_2.png",
			"res://Assets/Expansion/CaveMonoliths/monolith_3.png",
			"res://Assets/Expansion/CaveMonoliths/monolith_4.png",
			"res://Assets/Expansion/CaveMonoliths/monolith_5.png",
			"res://Assets/Expansion/CaveParallax/cave_prop_1.png",
			"res://Assets/Expansion/CaveParallax/cave_prop_2.png",
			"res://Assets/Expansion/CaveParallax/cave_prop_3.png",
			"res://Assets/Expansion/CaveParallax/cave_prop_4.png",
		]
		var tint := Color(0.76, 0.84, 0.96, 0.85)
		if biome_key == "volcanic_core":
			tint = Color(0.95, 0.56, 0.42, 0.88)
		elif biome_key == "cryo_glacier":
			tint = Color(0.72, 0.94, 1.0, 0.88)
		var placed := 0
		for tx in range(6, w - 6, 5):
			if placed >= 5:
				break
			var td_floor := _tm.get_cell_tile_data(0, Vector2i(tx, floor_y))
			var above_empty := _tm.get_cell_source_id(0, Vector2i(tx, floor_y - 1)) == -1
			if not td_floor or td_floor.get_collision_polygons_count(0) <= 0 or not above_empty:
				continue
			var tex := load(rock_paths[placed % rock_paths.size()]) as Texture2D
			if tex:
				var spr := Sprite2D.new()
				spr.texture = tex
				spr.modulate = tint
				spr.offset = Vector2(0, -float(tex.get_height()) * 0.5)
				spr.position = Vector2(float(tx) * 16.0 + 8.0, float(floor_y) * 16.0)
				decor_root.add_child(spr)
			placed += 1


func _finalize_room(w: int, h: int, player_tile: Vector2, exit_tile: Vector2) -> void:
	var player := _scn_player.instantiate() as Node2D
	player.name = "Player"
	player.position = Vector2(player_tile.x * 16 + 8, player_tile.y * 16 - 10)
	add_child(player)

	var cam := Camera2D.new()
	cam.name = "Camera2D"
	cam.zoom = Vector2.ONE
	cam.process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS
	# Inset limits by 12px so screen shake never shows out-of-bounds void
	cam.limit_left = 12
	cam.limit_top = 12
	cam.limit_right = w * 16 - 12
	cam.limit_bottom = h * 16 - 12
	cam.limit_smoothed = false
	cam.position_smoothing_enabled = true
	player.add_child(cam)
	cam.reset_smoothing()

	var nl := _scn_next_level.instantiate() as Area2D
	nl.name = "NextLevel"
	# Clean bottom-center portal alignment (no magic (-99, -60) offset)
	nl.position = Vector2(exit_tile.x * 16 + 8, exit_tile.y * 16)
	add_child(nl)

	var ec := Area2D.new()
	ec.name = "EnemyChecker"
	ec.script = load("res://Scripts/Enemies/EnemyChecker.gd")
	var ecc := CollisionShape2D.new()
	var ecs := RectangleShape2D.new()
	ecs.size = Vector2(w * 16, h * 16)
	ecc.shape = ecs
	ecc.position = Vector2(w * 8, h * 8)
	ec.add_child(ecc)
	add_child(ec)

	var lp := PointLight2D.new()
	lp.name = "LevelPass"
	lp.position = Vector2(exit_tile.x * 16 + 8, exit_tile.y * 16 - 16)
	lp.enabled = false
	lp.color = Color(0.25, 1.0, 0.65)
	lp.energy = 0.85
	lp.texture = Juice.get_glow_tex()
	lp.texture_scale = 1.35
	lp.script = load("res://Scripts/LevelPass.gd")
	add_child(lp)

	ec.connect("enemies_gone", Callable(nl, "_on_enemy_checker_enemies_gone"))
	ec.connect("enemies_gone", Callable(lp, "_on_enemy_checker_enemies_gone"))


func _finalize_treasure_room(w: int, h: int, player_tile: Vector2, exit_tile: Vector2) -> void:
	var player := _scn_player.instantiate() as Node2D
	player.name = "Player"
	player.position = Vector2(player_tile.x * 16 + 8, player_tile.y * 16 - 10)
	add_child(player)

	var cam := Camera2D.new()
	cam.name = "Camera2D"
	cam.zoom = Vector2.ONE
	cam.process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS
	cam.limit_left = 12
	cam.limit_top = 12
	cam.limit_right = w * 16 - 12
	cam.limit_bottom = h * 16 - 12
	cam.limit_smoothed = false
	cam.position_smoothing_enabled = true
	player.add_child(cam)
	cam.reset_smoothing()

	var floor_y := float(h - 2) * 16.0
	var choice_positions: Array[Vector2] = []
	if _treasure_choice_spots.size() >= 2:
		for sp in _treasure_choice_spots:
			choice_positions.append(Vector2(sp.x * 16.0 + 8.0, sp.y * 16.0))
	else:
		choice_positions = [Vector2(9.0 * 16.0 + 8.0, floor_y), Vector2(13.0 * 16.0 + 8.0, floor_y)]

	for i in range(choice_positions.size()):
		var c := _scn_chest.instantiate() as Area2D
		c.name = "UpgradeChest_Choice%d" % (i + 1)
		c.position = choice_positions[i]
		c.set("gold_cost", 0)
		c.set("choice_group", "milestone_choice")
		c.set("show_relic_in_prompt", true)
		c.set("prioritize_impactful", true)
		add_child(c)

	if choice_positions.size() >= 2:
		var vh := Node2D.new()
		vh.set_script(VAULT_HEADER_SCRIPT)
		add_child(vh)
		vh.setup(choice_positions[0], choice_positions[1])

	var bonus := _scn_chest.instantiate() as Area2D
	bonus.name = "UpgradeChest_Bonus"
	if _treasure_bonus_spot != Vector2.ZERO:
		bonus.position = Vector2(_treasure_bonus_spot.x * 16.0 + 8.0, _treasure_bonus_spot.y * 16.0)
	else:
		bonus.position = Vector2(18.0 * 16.0 + 8.0, floor_y)
	var mid_loop := Randomizer.get_room_in_loop() > (Randomizer.get_loop_length() / 2)
	var base_cost := 40 if mid_loop else 28
	bonus.set("gold_cost", base_cost + Randomizer.get_loop() * 14)
	bonus.set("show_relic_in_prompt", false)
	bonus.set("prioritize_impactful", true)
	add_child(bonus)

	var nl := _scn_next_level.instantiate() as Area2D
	nl.name = "NextLevel"
	nl.position = Vector2(exit_tile.x * 16 + 8, exit_tile.y * 16)
	add_child(nl)

	var lp := PointLight2D.new()
	lp.name = "LevelPass"
	lp.position = Vector2(exit_tile.x * 16 + 8, exit_tile.y * 16 - 16)
	lp.enabled = true
	lp.color = Color(0.25, 1.0, 0.65)
	lp.energy = 0.85
	lp.texture = Juice.get_glow_tex()
	lp.texture_scale = 1.35
	lp.script = load("res://Scripts/LevelPass.gd")
	add_child(lp)

	nl.unlock_portal(true)


func _finalize_hot_spring_room(w: int, h: int, player_tile: Vector2, exit_tile: Vector2) -> void:
	var player := _scn_player.instantiate() as Node2D
	player.name = "Player"
	player.position = Vector2(player_tile.x * 16 + 8, player_tile.y * 16 - 10)
	add_child(player)

	var cam := Camera2D.new()
	cam.name = "Camera2D"
	cam.zoom = Vector2.ONE
	cam.process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS
	cam.limit_left = 12
	cam.limit_top = 12
	cam.limit_right = w * 16 - 12
	cam.limit_bottom = h * 16 - 12
	cam.limit_smoothed = false
	cam.position_smoothing_enabled = true
	player.add_child(cam)
	cam.reset_smoothing()

	var pool := Area2D.new()
	pool.name = "HotSpringPool"
	pool.set_script(HOT_SPRING_SCRIPT)
	pool.position = Vector2(14.0 * 16.0, float(h - 2) * 16.0)
	pool.set("pool_width", 160.0)
	pool.set("max_heal_amount", 6)
	add_child(pool)

	var nl := _scn_next_level.instantiate() as Area2D
	nl.name = "NextLevel"
	nl.position = Vector2(exit_tile.x * 16 + 8, exit_tile.y * 16)
	add_child(nl)

	var lp := PointLight2D.new()
	lp.name = "LevelPass"
	lp.position = Vector2(exit_tile.x * 16 + 8, exit_tile.y * 16 - 16)
	lp.enabled = true
	lp.color = Color(0.25, 1.0, 0.65)
	lp.energy = 0.85
	lp.texture = Juice.get_glow_tex()
	lp.texture_scale = 1.35
	lp.script = load("res://Scripts/LevelPass.gd")
	add_child(lp)

	nl.unlock_portal(true)


func _finalize_boss_room(w: int, h: int, player_tile: Vector2, boss_tile: Vector2) -> void:
	var player := _scn_player.instantiate() as Node2D
	player.name = "Player"
	player.position = Vector2(player_tile.x * 16 + 8, player_tile.y * 16 - 10)
	add_child(player)

	var cam := Camera2D.new()
	cam.name = "Camera2D"
	cam.zoom = Vector2.ONE
	cam.process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS
	cam.limit_left = 12
	cam.limit_top = 12
	cam.limit_right = w * 16 - 12
	cam.limit_bottom = h * 16 - 12
	cam.limit_smoothed = false
	cam.position_smoothing_enabled = true
	player.add_child(cam)
	cam.reset_smoothing()

	var boss_pools := {
		"cavern_prime": [0, 3, 4, 6, 7],
		"verdant_wilds": [4, 5, 7],
		"foozle_lab": [5, 6, 7],
		"desert_dunes": [2, 6, 7],
		"central_city": [5, 6, 7],
		"volcanic_core": [2, 7, 8],
		"cryo_glacier": [1, 6, 7],
		"dark_citadel": [3, 7, 8],
	}
	var raw_pool: Array = boss_pools.get(GlobalScript.selected_planet, [0, 1, 2, 3, 4, 5, 6, 7, 8])
	var pool := raw_pool.filter(func(i: int) -> bool: return i != Randomizer.last_boss_idx)
	if pool.is_empty():
		pool = raw_pool
	var pick: int = int(pool.pick_random())
	Randomizer.last_boss_idx = pick
	var floor_y := float(h - 2) * 16.0
	var boss_world := Vector2(boss_tile.x * 16.0 + 8.0, boss_tile.y * 16.0)

	if pick == 0:
		var b := BOSS_SCN_VOID_TITAN.instantiate() as Node2D
		b.name = "boss"
		b.position = Vector2(boss_world.x, floor_y - 66.0)
		add_child(b)
		var hc := b.get_node_or_null("HealthComponent")
		if hc:
			GlobalScript.set_boss_health(hc.health, hc.MAX_HEALTH, "VOID TITAN")
		AtmosphereManager.prepare_enemy_dormant(b)
	elif pick == 5:
		var sb := BOSS_SCN_SPIRIT_BOXER.instantiate() as Node2D
		sb.name = "boss"
		sb.position = Vector2(boss_world.x, floor_y - 32.0)
		add_child(sb)
		AtmosphereManager.prepare_enemy_dormant(sb)
	elif pick == 6:
		var mb := BOSS_SCN_MECHA.instantiate() as Node2D
		mb.name = "boss"
		mb.position = Vector2(boss_world.x, floor_y - 68.0)
		add_child(mb)
		AtmosphereManager.prepare_enemy_dormant(mb)
	elif pick == 7:
		var gb := BOSS_SCN_ARMORED_GOLEM.instantiate() as Node2D
		gb.name = "boss"
		gb.position = Vector2(boss_world.x, floor_y - 34.0)
		add_child(gb)
		AtmosphereManager.prepare_enemy_dormant(gb)
	elif pick == 8:
		var db := BOSS_SCN_INFERNAL_DEMON.instantiate() as Node2D
		db.name = "boss"
		db.position = Vector2(boss_world.x, floor_y - 32.0)
		add_child(db)
		AtmosphereManager.prepare_enemy_dormant(db)
	else:
		var vtype: String = BOSS_VARIANT_TYPES[pick - 1]
		var bv := BOSS_SCN_VARIANT.instantiate() as Node2D
		bv.name = "boss"
		bv.set("boss_type", vtype)
		if vtype in ["cryo", "matriarch"]:
			bv.position = Vector2(boss_world.x, floor_y - 64.0)
		elif vtype == "solaris":
			bv.position = Vector2(boss_world.x, floor_y - 37.0)
		else:
			bv.position = Vector2(boss_world.x, floor_y - 32.0)
		add_child(bv)
		AtmosphereManager.prepare_enemy_dormant(bv)
