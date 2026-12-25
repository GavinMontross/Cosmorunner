extends Node
## Global run state, persistent starship vault/unlocks, and reactive HUD signals.

signal health_changed(current: int, maximum: int)
signal minerals_changed(amount: int)
signal bank_changed(amount: int)
signal relics_changed(relics: Dictionary)
signal relic_claimed(relic_id: String, count: int)
signal dash_ratio_changed(ratio: float)
signal parry_ratio_changed(ratio: float)
signal boss_health_changed(current: float, maximum: float)
signal portal_unlocked()
signal enemy_hit()
signal cosmetic_changed(cosmetic_id: String)
signal ship_upgraded(tier: int)
signal planet_changed(planet_id: String)
signal planet_unlocked(planet_id: String, planet_name: String)
signal xp_changed(level: int, xp: int, xp_needed: int)
signal level_up(new_level: int, bonus_gold: int)
signal combo_changed(count: int, rank: String, ratio: float)
signal weapon_changed(weapon_id: String)
signal bounties_changed()
signal bounty_completed(title: String, gold_reward: int, xp_reward: int)
signal synergy_unlocked(synergy_name: String, desc: String)

const BASE_HEALTH: int = 10
const BASE_DAMAGE: int = 4
const BASE_FIRE_RATE: float = 0.30
const COMBO_DURATION: float = 4.5
const SAVE_EPOCH: int = 2
const SETTINGS_PATH := "user://settings.cfg"
const SAVE_PATH := "user://save.cfg"
const RESOLUTIONS: Array[Vector2i] = [
	Vector2i(960, 540),
	Vector2i(1280, 720),
	Vector2i(1600, 900),
	Vector2i(1920, 1080),
	Vector2i(2560, 1440),
]
const SHIP_UPGRADE_COST: int = 450
const SHIP_MK3_COST: int = 1500
const PLANET_PROGRESSION: Array[String] = [
	"cavern_prime",
	"verdant_wilds",
	"foozle_lab",
	"desert_dunes",
	"volcanic_core",
	"dark_citadel",
]

const PLANET_DEFS := {
	"cavern_prime": {
		"name": "Aether Caverns",
		"desc": "Subterranean crystal & abyssal grotto sector",
		"color": Color(0.35, 0.92, 1.0),
		"biomes": ["water_cave", "crystal_indigo", "crystal_emerald", "crystal_amethyst", "crystal_crimson", "nebula_void", "nebula_toxic", "nebula_astral", "deep_ruins", "abyssal_grotto"],
		"tier": 1,
		"gold_mult": 1.0,
		"hp_mult": 1.0,
	},
	"verdant_wilds": {
		"name": "Verdant Frontier",
		"desc": "Overgrown forest plains, jungle canopies, swamps & mines",
		"color": Color(0.42, 1.0, 0.56),
		"biomes": ["verdant_plains", "verdant_caverns", "verdant_twilight", "jungle_canopy", "cursed_swamp"],
		"tier": 2,
		"gold_mult": 1.15,
		"hp_mult": 1.18,
	},
	"foozle_lab": {
		"name": "Helios Sci-Fi Lab",
		"desc": "Orbital research wings & reactor core",
		"color": Color(0.45, 0.88, 1.0),
		"biomes": ["foozle_lab", "foozle_reactor"],
		"tier": 3,
		"gold_mult": 1.30,
		"hp_mult": 1.36,
	},
	"desert_dunes": {
		"name": "Sunscorch Dunes",
		"desc": "Sun-baked sandstone ruins & ancient oasis canyons",
		"color": Color(1.0, 0.78, 0.36),
		"biomes": ["desert_dunes"],
		"tier": 4,
		"gold_mult": 1.50,
		"hp_mult": 1.55,
	},
	"volcanic_core": {
		"name": "Magma Forge",
		"desc": "Molten basalt caverns & demonic infernal foundries",
		"color": Color(1.0, 0.38, 0.24),
		"biomes": ["volcanic_core"],
		"tier": 5,
		"gold_mult": 1.75,
		"hp_mult": 1.78,
	},
	"dark_citadel": {
		"name": "Shadow Citadel",
		"desc": "Gothic obsidian battlements & crimson shadow crypts",
		"color": Color(0.76, 0.46, 0.96),
		"biomes": ["dark_castle", "shadow_crypt"],
		"tier": 6,
		"gold_mult": 2.00,
		"hp_mult": 2.05,
	},
	"central_city": {
		"name": "Neon Central City (WIP)",
		"desc": "[WIP] Cyberpunk megacity skylines & neon alleyways",
		"color": Color(0.86, 0.42, 1.0),
		"biomes": ["central_city"],
		"wip": true,
		"tier": 7,
		"gold_mult": 1.0,
		"hp_mult": 1.0,
	},
	"cryo_glacier": {
		"name": "Cryo Spire (WIP)",
		"desc": "[WIP] Sub-zero crystal glaciers & icicle vaults",
		"color": Color(0.56, 0.92, 1.0),
		"biomes": ["cryo_glacier"],
		"wip": true,
		"tier": 8,
		"gold_mult": 1.0,
		"hp_mult": 1.0,
	},
}

const RARITY_COLORS := {
	"common": Color(0.68, 0.86, 0.96),
	"rare": Color(0.35, 0.78, 1.0),
	"epic": Color(0.92, 0.42, 1.0),
	"legendary": Color(1.0, 0.84, 0.22),
}

const RELIC_DEFS := {
	"fire_rate": {"name": "Overclock Core", "desc": "+22% Fire Rate", "color": Color(0.35, 0.92, 1.0), "rarity": "common"},
	"damage": {"name": "Hollow-Point", "desc": "+2 Blaster DMG", "color": Color(1.0, 0.35, 0.32), "rarity": "common"},
	"speed": {"name": "Turbo Boots", "desc": "+18% Move Speed", "color": Color(0.35, 1.0, 0.55), "rarity": "common"},
	"jumps": {"name": "Hopoo Thruster", "desc": "+1 Air Jump", "color": Color(0.55, 0.85, 1.0), "rarity": "rare"},
	"chain_lightning": {"name": "Tesla Coil", "desc": "Chain Lightning", "color": Color(1.0, 0.92, 0.25), "rarity": "rare"},
	"lifesteal": {"name": "Soul Leech", "desc": "+1 HP / 4 Kills (Stacks Faster)", "color": Color(1.0, 0.35, 0.82), "rarity": "epic"},
	"spread_shot": {"name": "Prism Splitter", "desc": "+2 Spread Shots", "color": Color(0.95, 0.55, 1.0), "rarity": "rare"},
	"pierce": {"name": "Railgun Core", "desc": "Shots Pierce Enemies", "color": Color(0.45, 0.85, 1.0), "rarity": "rare"},
	"ricochet": {"name": "Mirror Lens", "desc": "Shots Bounce Off Walls", "color": Color(0.75, 1.0, 0.65), "rarity": "common"},
	"homing": {"name": "Seeker Chip", "desc": "Weak Homing (Stacks Lock Harder)", "color": Color(1.0, 0.65, 0.32), "rarity": "rare"},
	"explosive": {"name": "Nova Rounds", "desc": "Explosive AoE Shots", "color": Color(1.0, 0.42, 0.22), "rarity": "epic"},
	"dash_nova": {"name": "Ion Thrusters", "desc": "Dash Emits Shockwave", "color": Color(0.32, 0.96, 1.0), "rarity": "common"},
	"kinetic_capacitor": {"name": "Kinetic Capacitor", "desc": "Parries Arc Lightning & Heal (CD)", "color": Color(0.45, 0.96, 1.0), "rarity": "epic"},
	"crit_visor": {"name": "Deadeye Visor", "desc": "+22% Crit Chance & +50% Crit DMG", "color": Color(1.0, 0.82, 0.22), "rarity": "rare"},
	"vamp_frenzy": {"name": "Bloodlust Core", "desc": "Kills Boost Fire Rate & Speed 3s", "color": Color(1.0, 0.25, 0.42), "rarity": "epic"},
	"orbital_drones": {"name": "Sentinel Drone", "desc": "Auto-Firing Plasma Wingman", "color": Color(0.45, 1.0, 0.92), "rarity": "legendary"},
}

const SYNERGY_DEFS := {
	"swarm_matrix": {"req": ["spread_shot", "homing"], "name": "SWARM MATRIX", "desc": "+1 Micro-Seeker & Stronger Lock-On"},
	"storm_nova": {"req": ["chain_lightning", "explosive"], "name": "STORM NOVA", "desc": "Explosions Arc Chain Lightning"},
	"prism_rail": {"req": ["pierce", "ricochet"], "name": "PRISM RAIL", "desc": "Wall Bounces Deal +50% DMG"},
	"immortal_vanguard": {"req": ["lifesteal", "kinetic_capacitor"], "name": "IMMORTAL VANGUARD", "desc": "Parries Emit Shockwave & +2 Combo"},
}

const WEAPON_DEFS := {
	"pulse_rifle": {
		"name": "Pulse Carbine", "desc": "Pinpoint all-range tactical rifle",
		"pro": "+ Pinpoint accuracy & full mobility", "con": "- No pierce or close-range burst",
		"cost": 0, "tier_req": 1,
		"dmg_mult": 1.05, "rate_mult": 0.96, "pellets": 1, "spread_deg": 0.5, "pierce": 0,
		"crit_bonus": 0.04, "speed": 550.0, "range_time": 1.8, "move_mult": 1.0,
		"knockback": 28.0, "proc_coeff": 1.0, "self_recoil": 0.0, "bypass_shield": false,
		"color": Color(0.42, 0.96, 1.0), "pitch": 1.0,
	},
	"scatter_cannon": {
		"name": "Nova Breacher", "desc": "5-pellet close-quarters blast cannon",
		"pro": "+ Massive 5-pellet burst & knockback", "con": "- Short pellet range & slow pump",
		"cost": 280, "tier_req": 1,
		"dmg_mult": 0.58, "rate_mult": 1.75, "pellets": 5, "spread_deg": 22.0, "pierce": 0,
		"crit_bonus": 0.04, "speed": 470.0, "range_time": 0.34, "move_mult": 0.96,
		"knockback": 65.0, "proc_coeff": 0.45, "self_recoil": 55.0, "bypass_shield": false,
		"color": Color(1.0, 0.66, 0.24), "pitch": 0.76,
	},
	"rail_lance": {
		"name": "Volt Rail-Lance", "desc": "Heavy armor-piercing sniper railgun",
		"pro": "+ Pierces 3 foes, breaks shields, +22% Crit", "con": "- Slow charge & -12% move speed",
		"cost": 520, "tier_req": 1,
		"dmg_mult": 2.35, "rate_mult": 2.15, "pellets": 1, "spread_deg": 0.0, "pierce": 3,
		"crit_bonus": 0.22, "speed": 780.0, "range_time": 2.2, "move_mult": 0.88,
		"knockback": 52.0, "proc_coeff": 1.0, "self_recoil": 45.0, "bypass_shield": true,
		"color": Color(0.82, 0.44, 1.0), "pitch": 0.86,
	},
	"plasma_smg": {
		"name": "Hyper-Viper SMG", "desc": "Ultra-light twin-barrel rapid shredder",
		"pro": "+ Blazing ROF & +10% move speed", "con": "- Wide spray, short range & low hit DMG",
		"cost": 850, "tier_req": 2,
		"dmg_mult": 0.44, "rate_mult": 0.52, "pellets": 1, "spread_deg": 9.0, "pierce": 0,
		"crit_bonus": 0.0, "speed": 530.0, "range_time": 0.52, "move_mult": 1.10,
		"knockback": 8.0, "proc_coeff": 0.45, "self_recoil": 0.0, "bypass_shield": false,
		"color": Color(0.32, 1.0, 0.62), "pitch": 1.24,
	},
}

const BOUNTY_TEMPLATES := [
	{"kind": "kill_enemies", "title": "Sweep Hostiles", "desc": "Eliminate %d enemies", "base": 20, "step": 6, "gold": 45, "xp": 80},
	{"kind": "parry_master", "title": "Deflect Specialist", "desc": "Land %d Energy Parries", "base": 5, "step": 2, "gold": 55, "xp": 95},
	{"kind": "smash_crates", "title": "Salvage Crew", "desc": "Break %d crates or props", "base": 14, "step": 4, "gold": 38, "xp": 65},
	{"kind": "reach_combo", "title": "Adrenaline Rush", "desc": "Reach a x%d Combat Combo", "base": 10, "step": 3, "gold": 60, "xp": 105, "max_mode": true},
	{"kind": "clear_rooms", "title": "Sector Runner", "desc": "Clear %d sectors", "base": 6, "step": 2, "gold": 50, "xp": 90},
	{"kind": "slay_boss", "title": "Apex Bounty", "desc": "Defeat %d Planet Boss", "base": 1, "step": 0, "gold": 90, "xp": 165},
	{"kind": "collect_gold", "title": "Gold Rush", "desc": "Collect %d Gold in runs", "base": 60, "step": 20, "gold": 45, "xp": 80},
]

const COSMETIC_DEFS := {
	"eva_standard": {
		"name": "Standard EVA",
		"cost": 0,
		"suit": Color(1.0, 1.0, 1.0),
		"trim": Color(1.0, 0.64, 0.24),
		"visor": Color(0.21, 0.85, 1.0),
		"trail": Color(0.35, 0.94, 1.0),
		"bullet": Color(1.0, 1.0, 1.0),
		"sheet": "res://Assets/character/Astronaut/variants/astronaut_eva_standard.png",
		"portrait": "res://Assets/UI/portraits/hud_visor_eva_standard.png",
	},
	"crimson_vanguard": {
		"name": "Crimson Vanguard",
		"cost": 220,
		"suit": Color(0.92, 0.26, 0.30),
		"trim": Color(0.62, 0.66, 0.73),
		"visor": Color(1.0, 0.76, 0.20),
		"trail": Color(1.0, 0.42, 0.24),
		"bullet": Color(1.0, 0.65, 0.42),
		"sheet": "res://Assets/character/Astronaut/variants/astronaut_crimson_vanguard.png",
		"portrait": "res://Assets/UI/portraits/hud_visor_crimson_vanguard.png",
	},
	"obsidian_stealth": {
		"name": "Obsidian Stealth",
		"cost": 420,
		"suit": Color(0.28, 0.26, 0.42),
		"trim": Color(0.78, 0.38, 1.0),
		"visor": Color(0.90, 0.24, 1.0),
		"trail": Color(0.85, 0.35, 1.0),
		"bullet": Color(0.92, 0.56, 1.0),
		"sheet": "res://Assets/character/Astronaut/variants/astronaut_obsidian_stealth.png",
		"portrait": "res://Assets/UI/portraits/hud_visor_obsidian_stealth.png",
	},
	"emerald_void": {
		"name": "Emerald Void",
		"cost": 750,
		"suit": Color(0.22, 0.68, 0.42),
		"trim": Color(0.92, 0.74, 0.30),
		"visor": Color(0.45, 1.0, 0.38),
		"trail": Color(0.28, 1.0, 0.75),
		"bullet": Color(0.62, 1.0, 0.68),
		"sheet": "res://Assets/character/Astronaut/variants/astronaut_emerald_void.png",
		"portrait": "res://Assets/UI/portraits/hud_visor_emerald_void.png",
	},
	"solar_prestige": {
		"name": "Solar Prestige",
		"cost": 1400,
		"suit": Color(0.96, 0.78, 0.28),
		"trim": Color(1.0, 0.96, 0.82),
		"visor": Color(0.65, 0.98, 1.0),
		"trail": Color(1.0, 0.85, 0.25),
		"bullet": Color(1.0, 0.92, 0.58),
		"sheet": "res://Assets/character/Astronaut/variants/astronaut_solar_prestige.png",
		"portrait": "res://Assets/UI/portraits/hud_visor_solar_prestige.png",
	},
}

const PERM_UPGRADE_DEFS := {
	"base_dmg": {"name": "Calibrated Barrel", "desc": "+2 Base Blaster DMG / rank", "max_rank": 3, "costs": [180, 420, 900], "tier_reqs": [1, 2, 3]},
	"parry_mastery": {"name": "Reflex Capacitor", "desc": "-15% Dash/Parry CD & +8% Crit", "max_rank": 3, "costs": [160, 380, 820], "tier_reqs": [1, 2, 3]},
	"move_speed": {"name": "Kinetic Boots", "desc": "+10% Speed (+1 Air Jump R2)", "max_rank": 3, "costs": [160, 360, 780], "tier_reqs": [1, 2, 3]},
	"gold_magnet": {"name": "Cargo Magnet", "desc": "+24px Magnet & +20% Gold", "max_rank": 2, "costs": [200, 520], "tier_reqs": [1, 2]},
	"second_wind": {"name": "Aegis Defiance", "desc": "Revive once/run at 50% HP!", "max_rank": 1, "costs": [650], "tier_reqs": [2]},
	"starting_relic": {"name": "Drop-Pod Armory", "desc": "Start run with +1 Free Relic", "max_rank": 2, "costs": [480, 1200], "tier_reqs": [2, 3]},
}

var player_health: int = BASE_HEALTH
var attack_damage: int = BASE_DAMAGE
var fire_rate: float = BASE_FIRE_RATE
var boss_health: float = 200.0
var boss_max_health: float = 200.0
var boss_name: String = "VOID TITAN"
var dash_ratio: float = 1.0
var parry_ratio: float = 1.0
var minerals: int = 0
var relics: Dictionary = {}
var screen_shake_enabled: bool = true
var master_volume: float = 0.8
var is_fullscreen: bool = false
var resolution_idx: int = 1
var _display_initialized: bool = false
var modal_ui_open: bool = false

# Persistent meta-progression (saved to user://save.cfg)
var bank_gold: int = 0
var ship_tier: int = 1
var equipped_cosmetic: String = "eva_standard"
var unlocked_cosmetics: Array[String] = ["eva_standard"]
var equipped_weapon: String = "pulse_rifle"
var unlocked_weapons: Array[String] = ["pulse_rifle"]
var perm_upgrades: Dictionary = {
	"base_dmg": 0, "parry_mastery": 0, "move_speed": 0,
	"gold_magnet": 0, "second_wind": 0, "starting_relic": 0,
}
var selected_planet: String = "cavern_prime"
var unlocked_planets: Array[String] = ["cavern_prime"]
var defeated_planets: Array[String] = []
var pilot_level: int = 1
var pilot_xp: int = 0
var active_bounties: Array[Dictionary] = []
var total_bounties_completed: int = 0

# Dynamic combat / run state
var active_synergies: Array[String] = []
var combo_count: int = 0
var combo_timer: float = 0.0
var frenzy_timer: float = 0.0
var second_wind_ready: bool = false
var run_kills: int = 0
var run_parries: int = 0
var run_max_combo: int = 0
var run_xp_gained: int = 0
var run_bounties_done: int = 0
var run_gold_looted: int = 0
var lifesteal_kill_counter: int = 0


func _ready() -> void:
	load_progression()
	_ensure_bounties()
	reset_stats()


func _process(delta: float) -> void:
	if get_tree().paused:
		return
	if combo_count > 0:
		combo_timer = maxf(0.0, combo_timer - delta)
		if combo_timer <= 0.0:
			combo_count = 0
			combo_changed.emit(0, "", 0.0)
		else:
			combo_changed.emit(combo_count, get_combo_rank(), combo_timer / COMBO_DURATION)
	if frenzy_timer > 0.0:
		frenzy_timer = maxf(0.0, frenzy_timer - delta)


func is_planet_wip(id: String) -> bool:
	if not PLANET_DEFS.has(id):
		return false
	return bool(PLANET_DEFS[id].get("wip", false))


func is_planet_unlocked(id: String) -> bool:
	if not PLANET_DEFS.has(id) or is_planet_wip(id):
		return false
	return id == "cavern_prime" or id in unlocked_planets


func get_planet_prerequisite(id: String) -> String:
	var idx := PLANET_PROGRESSION.find(id)
	if idx <= 0:
		return ""
	return PLANET_PROGRESSION[idx - 1]


func get_planet_tier(id: String = "") -> int:
	var pid := selected_planet if id == "" else id
	var pdef: Dictionary = PLANET_DEFS.get(pid, {})
	return int(pdef.get("tier", 1))


func get_planet_tier_gold_mult(id: String = "") -> float:
	var pid := selected_planet if id == "" else id
	var pdef: Dictionary = PLANET_DEFS.get(pid, {})
	return float(pdef.get("gold_mult", 1.0))


func get_planet_tier_hp_mult(id: String = "") -> float:
	var pid := selected_planet if id == "" else id
	var pdef: Dictionary = PLANET_DEFS.get(pid, {})
	return float(pdef.get("hp_mult", 1.0))


func get_weapon_move_mult() -> float:
	return float(get_weapon_def().get("move_mult", 1.0))


func record_planet_boss_defeated(planet_id: String) -> String:
	if not PLANET_DEFS.has(planet_id) or is_planet_wip(planet_id):
		return ""
	var dirty := false
	if not (planet_id in defeated_planets):
		defeated_planets.append(planet_id)
		dirty = true
	var next_id := ""
	var idx := PLANET_PROGRESSION.find(planet_id)
	if idx >= 0 and idx + 1 < PLANET_PROGRESSION.size():
		var cand: String = PLANET_PROGRESSION[idx + 1]
		if PLANET_DEFS.has(cand) and not is_planet_wip(cand) and not (cand in unlocked_planets):
			unlocked_planets.append(cand)
			next_id = cand
			dirty = true
	if dirty:
		save_progression()
	if next_id != "":
		planet_unlocked.emit(next_id, String(PLANET_DEFS[next_id]["name"]))
	return next_id


func get_max_health() -> int:
	return BASE_HEALTH


func get_cooldown_mult() -> float:
	return maxf(0.45, 1.0 - 0.15 * float(perm_upgrades.get("parry_mastery", 0)))


func get_perm_speed_mult() -> float:
	return 1.0 + 0.10 * float(perm_upgrades.get("move_speed", 0))


func get_bonus_air_jumps() -> int:
	var perm_jmp := 1 if int(perm_upgrades.get("move_speed", 0)) >= 2 else 0
	return perm_jmp + get_relic("jumps")


func get_magnet_radius() -> float:
	return 54.0 + 24.0 * float(perm_upgrades.get("gold_magnet", 0))


func get_gold_mult() -> float:
	var pilot_bonus := minf(0.45, 0.03 * float(pilot_level - 1))
	return (1.0 + 0.20 * float(perm_upgrades.get("gold_magnet", 0)) + pilot_bonus + get_combo_gold_bonus()) * Randomizer.get_loop_gold_mult() * get_planet_tier_gold_mult()


func get_weapon_def() -> Dictionary:
	return WEAPON_DEFS.get(equipped_weapon, WEAPON_DEFS["pulse_rifle"])


func get_crit_chance() -> float:
	var w_crit := float(get_weapon_def().get("crit_bonus", 0.0))
	var p_crit := 0.08 * float(perm_upgrades.get("parry_mastery", 0))
	var r_crit := 0.22 * float(get_relic("crit_visor"))
	var lvl_crit := minf(0.20, 0.01 * float(pilot_level - 1))
	return clampf(0.08 + p_crit + lvl_crit + w_crit + r_crit + get_combo_crit_bonus(), 0.0, 0.85)


func get_crit_mult() -> float:
	return 1.75 + 0.50 * float(get_relic("crit_visor"))


func get_effective_fire_rate() -> float:
	var w_rate := float(get_weapon_def().get("rate_mult", 1.0))
	var combo_rate := 0.85 if combo_count >= 22 else 1.0
	var frenzy_rate := 0.72 if frenzy_timer > 0.0 else 1.0
	return maxf(0.06, fire_rate * w_rate * combo_rate * frenzy_rate)


func add_combo(amount: int = 1) -> void:
	combo_count += amount
	combo_timer = COMBO_DURATION
	if combo_count > run_max_combo:
		run_max_combo = combo_count
	report_bounty_progress("reach_combo", combo_count, true)
	combo_changed.emit(combo_count, get_combo_rank(), 1.0)


func drop_combo_on_hit() -> void:
	if combo_count <= 0:
		return
	if combo_count >= 22:
		combo_count = 16
	elif combo_count >= 16:
		combo_count = 11
	elif combo_count >= 11:
		combo_count = 7
	elif combo_count >= 7:
		combo_count = 4
	elif combo_count >= 4:
		combo_count = 2
	else:
		combo_count = 0
		combo_timer = 0.0
	combo_changed.emit(combo_count, get_combo_rank(), combo_timer / COMBO_DURATION if combo_count > 0 else 0.0)


func get_combo_rank() -> String:
	if combo_count >= 22:
		return "SS"
	elif combo_count >= 16:
		return "S"
	elif combo_count >= 11:
		return "A"
	elif combo_count >= 7:
		return "B"
	elif combo_count >= 4:
		return "C"
	elif combo_count >= 2:
		return "D"
	return ""


func get_combo_gold_bonus() -> float:
	if combo_count >= 22:
		return 0.75
	elif combo_count >= 16:
		return 0.50
	elif combo_count >= 11:
		return 0.30
	elif combo_count >= 7:
		return 0.15
	return 0.0


func get_combo_crit_bonus() -> float:
	if combo_count >= 22:
		return 0.30
	elif combo_count >= 16:
		return 0.20
	elif combo_count >= 11:
		return 0.10
	return 0.0


func trigger_frenzy() -> void:
	var stacks := get_relic("vamp_frenzy")
	if stacks > 0:
		frenzy_timer = maxf(frenzy_timer, 3.0 + 0.75 * float(stacks - 1))


func has_synergy(id: String) -> bool:
	return id in active_synergies


func _check_synergies() -> void:
	for sid in SYNERGY_DEFS.keys():
		if sid in active_synergies:
			continue
		var sdef: Dictionary = SYNERGY_DEFS[sid]
		var req: Array = sdef["req"]
		var met := true
		for rk in req:
			if get_relic(str(rk)) <= 0:
				met = false
				break
		if met:
			active_synergies.append(sid)
			synergy_unlocked.emit(str(sdef["name"]), str(sdef["desc"]))


func apply_starting_run_bonuses() -> void:
	second_wind_ready = int(perm_upgrades.get("second_wind", 0)) > 0
	var start_cnt := int(perm_upgrades.get("starting_relic", 0))
	if start_cnt > 0:
		var keys: Array = RELIC_DEFS.keys()
		keys.shuffle()
		for i in mini(start_cnt, keys.size()):
			add_relic(str(keys[i]))


func get_xp_for_next_level() -> int:
	return 160 + (pilot_level - 1) * 95


func add_pilot_xp(amount: int) -> void:
	if amount <= 0:
		return
	pilot_xp += amount
	run_xp_gained += amount
	while pilot_xp >= get_xp_for_next_level():
		pilot_xp -= get_xp_for_next_level()
		pilot_level += 1
		var bonus_g := 25 + pilot_level * 5
		bank_gold += bonus_g
		bank_changed.emit(bank_gold)
		level_up.emit(pilot_level, bonus_g)
	save_progression()
	xp_changed.emit(pilot_level, pilot_xp, get_xp_for_next_level())


func _make_bounty(kind_exclude: Array[String] = []) -> Dictionary:
	var pool: Array[Dictionary] = []
	for t in BOUNTY_TEMPLATES:
		if not (str(t["kind"]) in kind_exclude):
			pool.append(t)
	if pool.is_empty():
		pool.assign(BOUNTY_TEMPLATES)
	var tmpl: Dictionary = pool.pick_random()
	var scale_tier := mini(4, (pilot_level - 1) / 2)
	var target: int = int(tmpl["base"]) + int(tmpl["step"]) * scale_tier
	var gold_r: int = int(tmpl["gold"]) + scale_tier * 12
	var xp_r: int = int(tmpl["xp"]) + scale_tier * 12
	return {
		"kind": str(tmpl["kind"]),
		"title": str(tmpl["title"]),
		"desc": str(tmpl["desc"]) % target,
		"progress": 0,
		"target": target,
		"gold": gold_r,
		"xp": xp_r,
		"max_mode": bool(tmpl.get("max_mode", false)),
	}


func _ensure_bounties() -> void:
	var dirty := false
	for i in range(active_bounties.size() - 1, -1, -1):
		var b = active_bounties[i]
		if not (b is Dictionary) or not b.has("kind") or not b.has("target"):
			active_bounties.remove_at(i)
			dirty = true
	while active_bounties.size() < 3:
		var used: Array[String] = []
		for b in active_bounties:
			used.append(str(b["kind"]))
		active_bounties.append(_make_bounty(used))
		dirty = true
	if dirty:
		save_progression()


func report_bounty_progress(kind: String, amount: int = 1, is_max_check: bool = false) -> void:
	_ensure_bounties()
	var changed := false
	for i in range(active_bounties.size()):
		var b: Dictionary = active_bounties[i]
		if str(b["kind"]) != kind:
			continue
		var tgt: int = int(b["target"])
		var prev: int = int(b["progress"])
		var next_v: int = maxi(prev, amount) if is_max_check else (prev + amount)
		next_v = mini(next_v, tgt)
		if next_v != prev:
			b["progress"] = next_v
			changed = true
		if next_v >= tgt:
			var g_rew: int = int(b["gold"])
			var xp_rew: int = int(b["xp"])
			var btitle: String = str(b["title"])
			bank_gold += g_rew
			run_bounties_done += 1
			total_bounties_completed += 1
			var used: Array[String] = []
			for other_idx in range(active_bounties.size()):
				if other_idx != i:
					used.append(str(active_bounties[other_idx]["kind"]))
			active_bounties[i] = _make_bounty(used)
			save_progression()
			bank_changed.emit(bank_gold)
			bounty_completed.emit(btitle, g_rew, xp_rew)
			add_pilot_xp(xp_rew)
			changed = true
	if changed:
		save_progression()
		bounties_changed.emit()


func get_total_upgrade_ranks() -> int:
	var tot := 0
	for k in perm_upgrades.keys():
		tot += int(perm_upgrades[k])
	return tot


func load_progression() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		unlocked_planets = ["cavern_prime"]
		defeated_planets = []
		selected_planet = "cavern_prime"
		_ensure_bounties()
		save_progression()
		return
	var saved_epoch: int = int(cfg.get_value("meta", "save_epoch", 0))
	if saved_epoch < SAVE_EPOCH:
		reset_all_progression()
		return
	bank_gold = maxi(0, int(cfg.get_value("vault", "bank_gold", 0)))
	ship_tier = maxi(1, int(cfg.get_value("ship", "tier", 1)))
	equipped_cosmetic = str(cfg.get_value("cosmetics", "equipped", "eva_standard"))
	var saved_cos: Variant = cfg.get_value("cosmetics", "unlocked", ["eva_standard"])
	unlocked_cosmetics = ["eva_standard"]
	if saved_cos is Array:
		for c in saved_cos:
			var s := str(c)
			if COSMETIC_DEFS.has(s) and not s in unlocked_cosmetics:
				unlocked_cosmetics.append(s)
	if not COSMETIC_DEFS.has(equipped_cosmetic) or not equipped_cosmetic in unlocked_cosmetics:
		equipped_cosmetic = "eva_standard"
	var saved_wep: Variant = cfg.get_value("weapons", "unlocked", ["pulse_rifle"])
	unlocked_weapons = ["pulse_rifle"]
	if saved_wep is Array:
		for w in saved_wep:
			var ws := str(w)
			if WEAPON_DEFS.has(ws) and not ws in unlocked_weapons:
				unlocked_weapons.append(ws)
	equipped_weapon = str(cfg.get_value("weapons", "equipped", "pulse_rifle"))
	if not WEAPON_DEFS.has(equipped_weapon) or not equipped_weapon in unlocked_weapons:
		equipped_weapon = "pulse_rifle"
	for k in PERM_UPGRADE_DEFS.keys():
		perm_upgrades[k] = clampi(int(cfg.get_value("upgrades", k, 0)), 0, int(PERM_UPGRADE_DEFS[k]["max_rank"]))
	var saved_def: Variant = cfg.get_value("planet", "defeated", [])
	defeated_planets = []
	if saved_def is Array:
		for dp in saved_def:
			var ds := str(dp)
			if PLANET_DEFS.has(ds) and not is_planet_wip(ds) and not (ds in defeated_planets):
				defeated_planets.append(ds)
	var saved_unl: Variant = cfg.get_value("planet", "unlocked", ["cavern_prime"])
	unlocked_planets = ["cavern_prime"]
	if saved_unl is Array:
		for up in saved_unl:
			var us := str(up)
			if PLANET_DEFS.has(us) and not is_planet_wip(us) and not (us in unlocked_planets):
				unlocked_planets.append(us)
	for i in range(PLANET_PROGRESSION.size() - 1):
		if PLANET_PROGRESSION[i] in defeated_planets:
			var nxt: String = PLANET_PROGRESSION[i + 1]
			if not (nxt in unlocked_planets) and not is_planet_wip(nxt):
				unlocked_planets.append(nxt)
	selected_planet = str(cfg.get_value("planet", "selected", "cavern_prime"))
	if not is_planet_unlocked(selected_planet):
		selected_planet = "cavern_prime"
	pilot_level = maxi(1, int(cfg.get_value("account", "pilot_level", 1)))
	pilot_xp = maxi(0, int(cfg.get_value("account", "pilot_xp", 0)))
	total_bounties_completed = maxi(0, int(cfg.get_value("account", "total_bounties", 0)))
	var saved_b: Variant = cfg.get_value("account", "bounties", [])
	active_bounties.clear()
	if saved_b is Array:
		for item in saved_b:
			if item is Dictionary:
				active_bounties.append(item.duplicate(true))
	_ensure_bounties()


func save_progression() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "save_epoch", SAVE_EPOCH)
	cfg.set_value("vault", "bank_gold", bank_gold)
	cfg.set_value("ship", "tier", ship_tier)
	cfg.set_value("cosmetics", "equipped", equipped_cosmetic)
	cfg.set_value("cosmetics", "unlocked", unlocked_cosmetics)
	cfg.set_value("weapons", "equipped", equipped_weapon)
	cfg.set_value("weapons", "unlocked", unlocked_weapons)
	for k in perm_upgrades.keys():
		cfg.set_value("upgrades", k, int(perm_upgrades[k]))
	cfg.set_value("planet", "selected", selected_planet)
	cfg.set_value("planet", "unlocked", unlocked_planets)
	cfg.set_value("planet", "defeated", defeated_planets)
	cfg.set_value("account", "pilot_level", pilot_level)
	cfg.set_value("account", "pilot_xp", pilot_xp)
	cfg.set_value("account", "total_bounties", total_bounties_completed)
	cfg.set_value("account", "bounties", active_bounties)
	cfg.save(SAVE_PATH)


func reset_all_progression() -> void:
	bank_gold = 0
	ship_tier = 1
	equipped_cosmetic = "eva_standard"
	unlocked_cosmetics = ["eva_standard"]
	equipped_weapon = "pulse_rifle"
	unlocked_weapons = ["pulse_rifle"]
	for k in PERM_UPGRADE_DEFS.keys():
		perm_upgrades[k] = 0
	selected_planet = "cavern_prime"
	unlocked_planets = ["cavern_prime"]
	defeated_planets = []
	pilot_level = 1
	pilot_xp = 0
	total_bounties_completed = 0
	active_bounties.clear()
	_ensure_bounties()
	save_progression()
	reset_stats()
	bank_changed.emit(bank_gold)
	ship_upgraded.emit(ship_tier)
	cosmetic_changed.emit(equipped_cosmetic)
	weapon_changed.emit(equipped_weapon)
	planet_changed.emit(selected_planet)
	xp_changed.emit(pilot_level, pilot_xp, get_xp_for_next_level())
	bounties_changed.emit()


func has_unlocked_all_ship_items() -> bool:
	return get_total_upgrade_ranks() >= 6


func unlock_ship_upgrade() -> bool:
	if ship_tier >= 2 or bank_gold < SHIP_UPGRADE_COST:
		return false
	bank_gold -= SHIP_UPGRADE_COST
	ship_tier = 2
	save_progression()
	bank_changed.emit(bank_gold)
	ship_upgraded.emit(ship_tier)
	return true


func unlock_mk3_upgrade() -> bool:
	if ship_tier != 2 or not has_unlocked_all_ship_items() or bank_gold < SHIP_MK3_COST:
		return false
	bank_gold -= SHIP_MK3_COST
	ship_tier = 3
	save_progression()
	bank_changed.emit(bank_gold)
	ship_upgraded.emit(ship_tier)
	return true


func select_planet(id: String) -> bool:
	if not PLANET_DEFS.has(id) or is_planet_wip(id) or not is_planet_unlocked(id):
		return false
	selected_planet = id
	save_progression()
	planet_changed.emit(id)
	return true


func buy_perm_upgrade(id: String) -> bool:
	if not PERM_UPGRADE_DEFS.has(id):
		return false
	var def: Dictionary = PERM_UPGRADE_DEFS[id]
	var cur_rank: int = int(perm_upgrades.get(id, 0))
	if cur_rank >= int(def["max_rank"]):
		return false
	var reqs: Array = def.get("tier_reqs", [])
	var req_tier: int = int(reqs[cur_rank]) if cur_rank < reqs.size() else 1
	if ship_tier < req_tier:
		return false
	var costs: Array = def["costs"]
	var cost: int = int(costs[cur_rank])
	if bank_gold < cost:
		return false
	bank_gold -= cost
	perm_upgrades[id] = cur_rank + 1
	save_progression()
	bank_changed.emit(bank_gold)
	reset_stats()
	var p := get_tree().get_first_node_in_group("player")
	if p and "health_component" in p and p.health_component:
		p.health_component.health = float(get_max_health())
	return true


func buy_or_equip_weapon(id: String) -> bool:
	if not WEAPON_DEFS.has(id):
		return false
	if id in unlocked_weapons:
		equipped_weapon = id
		save_progression()
		weapon_changed.emit(id)
		return true
	var wdef: Dictionary = WEAPON_DEFS[id]
	if ship_tier < int(wdef.get("tier_req", 1)):
		return false
	var cost: int = int(wdef.get("cost", 0))
	if bank_gold < cost:
		return false
	bank_gold -= cost
	unlocked_weapons.append(id)
	equipped_weapon = id
	save_progression()
	bank_changed.emit(bank_gold)
	weapon_changed.emit(id)
	return true


func buy_or_equip_cosmetic(id: String) -> bool:
	if not COSMETIC_DEFS.has(id):
		return false
	if id in unlocked_cosmetics:
		equipped_cosmetic = id
		save_progression()
		cosmetic_changed.emit(id)
		return true
	var cost: int = int(COSMETIC_DEFS[id]["cost"])
	if bank_gold < cost:
		return false
	bank_gold -= cost
	unlocked_cosmetics.append(id)
	equipped_cosmetic = id
	save_progression()
	bank_changed.emit(bank_gold)
	cosmetic_changed.emit(id)
	return true


func bank_run_gold() -> int:
	var gained: int = minerals
	bank_gold += gained
	minerals = 0
	save_progression()
	minerals_changed.emit(minerals)
	bank_changed.emit(bank_gold)
	return gained


func lose_run_gold() -> Dictionary:
	var salvaged: int = int(floor(float(minerals) * 0.20))
	var lost: int = maxi(0, minerals - salvaged)
	if salvaged > 0:
		bank_gold += salvaged
		save_progression()
		bank_changed.emit(bank_gold)
	minerals = 0
	minerals_changed.emit(0)
	return {"lost": lost, "salvaged": salvaged}


func is_window_fullscreen() -> bool:
	var ds_mode := DisplayServer.window_get_mode()
	var w := get_window()
	var win_mode := w.mode if w else Window.MODE_WINDOWED
	return (
		ds_mode == DisplayServer.WINDOW_MODE_FULLSCREEN
		or ds_mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
		or win_mode == Window.MODE_FULLSCREEN
		or win_mode == Window.MODE_EXCLUSIVE_FULLSCREEN
	)


func apply_display_mode(fullscreen: bool, res_idx: int = -1) -> void:
	var res_changed := res_idx >= 0 and res_idx != resolution_idx
	if res_idx >= 0:
		resolution_idx = clampi(res_idx, 0, RESOLUTIONS.size() - 1)
	if _display_initialized and fullscreen == is_window_fullscreen() and not res_changed:
		is_fullscreen = fullscreen
		return
	_display_initialized = true
	is_fullscreen = fullscreen
	var w := get_window()
	if w:
		w.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
		w.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	if fullscreen:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		if w:
			w.borderless = false
		if DisplayServer.get_name() != "headless":
			var scr := DisplayServer.window_get_current_screen()
			var usable := DisplayServer.screen_get_usable_rect(scr)
			var target_size: Vector2i = RESOLUTIONS[clampi(resolution_idx, 0, RESOLUTIONS.size() - 1)]
			if usable.size.x > 0 and usable.size.y > 0:
				target_size.x = mini(target_size.x, maxi(640, usable.size.x - 20))
				target_size.y = mini(target_size.y, maxi(360, usable.size.y - 40))
			DisplayServer.window_set_size(target_size)
			if usable.size.x >= target_size.x and usable.size.y >= target_size.y:
				DisplayServer.window_set_position(usable.position + (usable.size - target_size) / 2)


func apply_volume(val: float) -> void:
	master_volume = clampf(val, 0.0, 1.0)
	AudioServer.set_bus_mute(0, master_volume <= 0.01)
	if master_volume > 0.01:
		AudioServer.set_bus_volume_db(0, linear_to_db(master_volume))


func load_and_apply_settings(apply_display: bool = true) -> Dictionary:
	var vol: float = 0.8
	var fs: bool = false
	var shake: bool = true
	var res_i: int = 1
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		vol = float(cfg.get_value("audio", "master_volume", 0.8))
		fs = bool(cfg.get_value("display", "fullscreen", false))
		res_i = clampi(int(cfg.get_value("display", "resolution_idx", 1)), 0, RESOLUTIONS.size() - 1)
		shake = bool(cfg.get_value("gameplay", "screen_shake", true))
	apply_volume(vol)
	screen_shake_enabled = shake
	is_fullscreen = fs
	resolution_idx = res_i
	if apply_display:
		call_deferred("apply_display_mode", fs, res_i)
	return {"master_volume": vol, "fullscreen": fs, "screen_shake": shake, "resolution_idx": res_i}


func save_settings(vol: float, fs: bool, shake: bool, res_i: int = -1) -> void:
	if res_i >= 0:
		resolution_idx = clampi(res_i, 0, RESOLUTIONS.size() - 1)
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "master_volume", vol)
	cfg.set_value("display", "fullscreen", fs)
	cfg.set_value("display", "resolution_idx", resolution_idx)
	cfg.set_value("gameplay", "screen_shake", shake)
	cfg.save(SETTINGS_PATH)


func get_player_health() -> int:
	return player_health


func set_player_health(health) -> void:
	var max_hp := get_max_health()
	player_health = clampi(int(health), 0, max_hp)
	health_changed.emit(player_health, max_hp)


func set_dash_ratio(ratio: float) -> void:
	var clamped := clampf(ratio, 0.0, 1.0)
	if absf(clamped - dash_ratio) > 0.004 or (clamped >= 1.0 and dash_ratio < 1.0):
		dash_ratio = clamped
		dash_ratio_changed.emit(dash_ratio)


func set_parry_ratio(ratio: float) -> void:
	var clamped := clampf(ratio, 0.0, 1.0)
	if absf(clamped - parry_ratio) > 0.004 or (clamped >= 1.0 and parry_ratio < 1.0):
		parry_ratio = clamped
		parry_ratio_changed.emit(parry_ratio)


func set_boss_health(hp: float, max_hp: float = -1.0, title: String = "") -> void:
	if title != "":
		boss_name = title
	if max_hp > 0.0:
		boss_max_health = max_hp
	boss_health = clampf(hp, 0.0, boss_max_health)
	boss_health_changed.emit(boss_health, boss_max_health)


func add_minerals(amount: int) -> void:
	minerals = maxi(0, minerals + amount)
	minerals_changed.emit(minerals)


func get_relic(id: String) -> int:
	return int(relics.get(id, 0))


func add_relic(id: String) -> void:
	var count: int = get_relic(id) + 1
	relics[id] = count
	match id:
		"fire_rate":
			fire_rate = maxf(0.10, fire_rate * 0.78)
		"damage":
			attack_damage += 2
	_check_synergies()
	relics_changed.emit(relics)
	relic_claimed.emit(id, count)


func notify_portal_unlocked() -> void:
	portal_unlocked.emit()


func notify_enemy_hit() -> void:
	enemy_hit.emit()


func get_relic_summary() -> String:
	if relics.is_empty():
		return ""
	var parts: Array[String] = []
	for k in relics.keys():
		var info: Dictionary = RELIC_DEFS.get(k, {})
		var short_name: String = info.get("name", k)
		parts.append("%s x%d" % [short_name, int(relics[k])])
	return "RELICS: " + " | ".join(parts)


func reset_stats() -> void:
	var max_hp := get_max_health()
	player_health = max_hp
	attack_damage = BASE_DAMAGE + 2 * int(perm_upgrades.get("base_dmg", 0))
	fire_rate = BASE_FIRE_RATE
	boss_health = 200.0
	boss_max_health = 200.0
	boss_name = "VOID TITAN"
	dash_ratio = 1.0
	parry_ratio = 1.0
	minerals = 0
	relics.clear()
	active_synergies.clear()
	combo_count = 0
	combo_timer = 0.0
	frenzy_timer = 0.0
	second_wind_ready = int(perm_upgrades.get("second_wind", 0)) > 0
	run_kills = 0
	run_parries = 0
	run_max_combo = 0
	run_xp_gained = 0
	run_bounties_done = 0
	run_gold_looted = 0
	lifesteal_kill_counter = 0
	health_changed.emit(player_health, max_hp)
	minerals_changed.emit(minerals)
	relics_changed.emit(relics)
	dash_ratio_changed.emit(dash_ratio)
	parry_ratio_changed.emit(parry_ratio)
	combo_changed.emit(0, "", 0.0)
	xp_changed.emit(pilot_level, pilot_xp, get_xp_for_next_level())
