extends Area2D

@onready var label: Label = $Label
@onready var portal: AnimatedSprite2D = $"../AnimatedSprite2D"
@onready var portalbox: CollisionShape2D = $"../AnimatedSprite2D/Area2D/CollisionShape2D"
@onready var portalsound: AudioStreamPlayer2D = $"../AudioStreamPlayer2D"

var _in_range: bool = false
var _portal_opened: bool = false
var _base_portal_scale: Vector2 = Vector2(0.59375, 0.575)
var _portal_light: PointLight2D


func _ready() -> void:
	label.hide()
	label.text = "[E] Activate Warp Rift"
	_base_portal_scale = portal.scale
	portal.visible = false
	portalbox.disabled = true

	_portal_light = PointLight2D.new()
	_portal_light.color = Color(0.35, 0.92, 1.0, 1.0)
	_portal_light.energy = 0.0
	_portal_light.texture_scale = 1.1
	_portal_light.blend_mode = Light2D.BLEND_MODE_ADD
	_portal_light.texture = Juice.get_glow_tex()
	portal.add_child(_portal_light)


func _on_body_entered(body) -> void:
	if body.is_in_group("player"):
		_in_range = true
		label.text = "Warp Active ->" if _portal_opened else "[E] Activate Warp Rift"
		label.show()
		Juice.pop(label, 1.12, 0.14)


func _on_body_exited(body) -> void:
	if body.is_in_group("player"):
		_in_range = false
		label.hide()


func _input(event: InputEvent) -> void:
	if not _in_range or _portal_opened or GlobalScript.modal_ui_open or get_tree().paused or SceneTransition.is_transitioning:
		return
	if event.is_action_pressed("interact") and not event.is_echo():
		get_viewport().set_input_as_handled()
		_open_portal()


func _open_portal() -> void:
	_portal_opened = true
	AudioManager.play_sfx("portal_unlock", 0.02)
	label.text = "Warp Active ->"
	Juice.pop(label, 1.18, 0.16)
	var led := get_tree().current_scene.find_child("WarpStatusLED", true, false) as ColorRect
	if led:
		led.color = Color(0.28, 1.0, 0.48)

	portal.visible = true
	portal.scale = Vector2(0.04, 0.04)
	portal.modulate = Color(1.5, 2.0, 2.4, 0.0)
	var tw := portal.create_tween()
	tw.set_parallel(true)
	tw.tween_property(portal, "scale", _base_portal_scale, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(portal, "modulate", Color(1.0, 1.0, 1.0, 1.0), 0.35)
	if _portal_light:
		tw.tween_property(_portal_light, "energy", 1.15, 0.4)

	Juice.shake(0.16)
	Juice.ring(get_tree().current_scene, portal.global_position, Color(0.35, 0.92, 1.0, 0.95), 34.0, 0.45, 2.0)
	Juice.splatter_burst(get_tree().current_scene, portal.global_position, Color(0.45, 0.95, 1.0), Vector2.ZERO, 12, false)

	await get_tree().create_timer(0.28).timeout
	if is_instance_valid(portalbox):
		portalbox.disabled = false
