extends Node2D
## Randomizes among all 5 boss encounters whenever entering the Boss Arena (Sector 10, 20, 30...).

const SCN_VOID_TITAN := preload("res://Scenes/Enemies/boss.tscn")
const SCN_BOSS_VARIANT := preload("res://Scenes/Enemies/BossVariant.tscn")
const SCN_SPIRIT_BOXER := preload("res://Scenes/Enemies/SpiritBoxerBoss.tscn")
const VARIANT_TYPES: Array[String] = ["cryo", "solaris", "matriarch", "juggernaut"]


func _ready() -> void:
	# Replace static placeholder boss with a randomized boss from the 5-boss pool
	var placeholder := get_node_or_null("boss")
	if placeholder:
		remove_child(placeholder)
		placeholder.queue_free()

	var pool := [0, 1, 2, 3, 4, 5].filter(func(i: int) -> bool: return i != Randomizer.last_boss_idx)
	var pick: int = pool.pick_random()
	Randomizer.last_boss_idx = pick

	if pick == 0:
		var b := SCN_VOID_TITAN.instantiate() as Node2D
		b.name = "boss"
		b.position = Vector2(62, 188)
		add_child(b)
		GlobalScript.set_boss_health(b.get_node("HealthComponent").health, b.get_node("HealthComponent").MAX_HEALTH, "VOID TITAN")
	elif pick == 5:
		var sb := SCN_SPIRIT_BOXER.instantiate() as Node2D
		sb.name = "boss"
		sb.position = Vector2(62, 188)
		add_child(sb)
	else:
		var vtype: String = VARIANT_TYPES[pick - 1]
		var bv := SCN_BOSS_VARIANT.instantiate() as Node2D
		bv.name = "boss"
		bv.set("boss_type", vtype)
		bv.position = Vector2(62, 140 if vtype in ["cryo", "matriarch"] else 190)
		add_child(bv)
