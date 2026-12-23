extends Area2D
## Unified tween-animated chest supporting single HealthPotion (Level 4)
## or randomized SpeedPotion / AttackPotion rewards (Level 8).

@onready var chest = get_parent() as AnimatedSprite2D
@onready var health_spr = get_node_or_null("../../HealthPotion/AnimatedSprite2D") as AnimatedSprite2D
@onready var health_col = get_node_or_null("../../HealthPotion/CollisionShape2D") as CollisionShape2D
@onready var speed_spr = get_node_or_null("../../SpeedPotion/AnimatedSprite2D") as AnimatedSprite2D
@onready var speed_col = get_node_or_null("../../SpeedPotion/CollisionShape2D") as CollisionShape2D
@onready var attack_spr = get_node_or_null("../../AttackPotion/AnimatedSprite2D") as AnimatedSprite2D
@onready var attack_col = get_node_or_null("../../AttackPotion/CollisionShape2D") as CollisionShape2D

var _opened: bool = false
var _roll: int = 1


func _ready() -> void:
	_roll = randi_range(1, 2)


func _on_body_entered(body) -> void:
	if _opened or SceneTransition.is_transitioning or not body.is_in_group("player") or ("_is_dead" in body and body._is_dead):
		return
	_opened = true
	if chest:
		chest.play("open")
		Juice.pop(chest, 1.18, 0.2)
		var ring_col := Color(0.45, 0.9, 1.0, 0.9) if speed_spr else Color(1.0, 0.85, 0.35, 0.9)
		Juice.ring(get_tree().current_scene, chest.global_position, ring_col, 22.0, 0.32)
		Juice.play_fx(get_tree().current_scene, "fire_sparks", chest.global_position, {"scale": 0.4, "color": ring_col})
	if has_node("CollisionShape2D"):
		$CollisionShape2D.set_deferred("disabled", true)


func _on_chest_animation_finished() -> void:
	if health_spr and health_col:
		_pop_potion(health_spr, health_col)
	elif _roll == 1 and speed_spr and speed_col:
		_pop_potion(speed_spr, speed_col)
	elif attack_spr and attack_col:
		_pop_potion(attack_spr, attack_col)


func _pop_potion(spr: AnimatedSprite2D, col: CollisionShape2D) -> void:
	if not spr or not col:
		return
	spr.visible = true
	spr.play("default")
	var base_pos: Vector2 = spr.position
	spr.position = base_pos + Vector2(0, 6)
	var tw := spr.create_tween()
	tw.tween_property(spr, "position", base_pos + Vector2(0, -14), 0.22).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tw.tween_property(spr, "position", base_pos + Vector2(0, -6), 0.18).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func():
		if is_instance_valid(col):
			col.set_deferred("disabled", false)
		if is_instance_valid(spr):
			var bob := spr.create_tween().set_loops()
			bob.tween_property(spr, "position:y", base_pos.y - 9.0, 0.7).set_trans(Tween.TRANS_SINE)
			bob.tween_property(spr, "position:y", base_pos.y - 4.0, 0.7).set_trans(Tween.TRANS_SINE)
	)
