extends Area2D
class_name VisionComponent
## Detects the player and maintains brief aggro memory so enemies don't freeze mid-fight.

@export var aggro_memory_seconds: float = 3.5

var playerDetected: bool = false
var _memory_timer: float = 0.0


func _ready() -> void:
	collision_layer = 0
	collision_mask = 1
	monitorable = false


func _process(delta: float) -> void:
	if isOverlapping():
		playerDetected = true
		_memory_timer = aggro_memory_seconds
	elif _memory_timer > 0.0:
		_memory_timer -= delta
		if _memory_timer <= 0.0:
			playerDetected = false


func isOverlapping() -> bool:
	for area in get_overlapping_areas():
		if area.name == "PlayerHitboxComponent":
			return true
	return false


func _on_area_entered(area) -> void:
	if area.name == "PlayerHitboxComponent":
		playerDetected = true
		_memory_timer = aggro_memory_seconds


func _on_area_exited(_area) -> void:
	pass


func force_aggro(seconds: float = 5.0) -> void:
	playerDetected = true
	_memory_timer = maxf(_memory_timer, seconds)


func isPlayerDetected() -> bool:
	return playerDetected or _memory_timer > 0.0
