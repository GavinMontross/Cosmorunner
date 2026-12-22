extends Node2D
class_name PathfindingComponent
## Smooth player-tracking and directional steering helper for CosmoRunner enemies.

@export var vision_component: VisionComponent


func get_player() -> Node2D:
	var p := get_tree().get_first_node_in_group("player") as Node2D
	if p and is_instance_valid(p):
		return p
	return null


func sendMovement(target: Node2D) -> int:
	if not isInVision():
		return 0
	var p := get_player()
	if not p:
		return 0
	var dx: float = p.global_position.x - target.global_position.x
	if absf(dx) < 4.0:
		return 0
	return 1 if dx > 0.0 else -1


func sendYMovement(target: Node2D) -> int:
	if not isInVision():
		return 0
	var p := get_player()
	if not p:
		return 0
	var dy: float = p.global_position.y - target.global_position.y
	if absf(dy) < 4.0:
		return 0
	return 1 if dy > 0.0 else -1


func get_dir_to_player(from_node: Node2D) -> Vector2:
	var p := get_player()
	if not p:
		return Vector2.ZERO
	var diff := p.global_position - from_node.global_position
	return diff.normalized() if diff.length() > 1.0 else Vector2.ZERO


func getDistanceBetweenTargets(target1: Vector2, target2: Vector2) -> Vector2:
	return target2 - target1


func isInVision() -> bool:
	if vision_component and is_instance_valid(vision_component):
		return vision_component.isPlayerDetected()
	return false
