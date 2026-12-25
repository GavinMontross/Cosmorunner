extends CanvasLayer

@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var rect: ColorRect = $DissolveRect

var is_transitioning: bool = false


func switch() -> void:
	is_transitioning = true
	Engine.time_scale = 1.0
	Juice.camera_override = false
	Juice.zoom_override = false
	GlobalScript.modal_ui_open = false
	if PauseMenu._is_open:
		PauseMenu.close_pause()
	get_tree().paused = false
	rect.mouse_filter = Control.MOUSE_FILTER_STOP
	animation_player.play("dissolve")


func end() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	animation_player.play_backwards("dissolve")
	await animation_player.animation_finished
	is_transitioning = false
	if is_instance_valid(rect):
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE


func redeploy_run() -> void:
	if is_transitioning:
		return
	is_transitioning = true
	Engine.time_scale = 1.0
	Juice.camera_override = false
	Juice.zoom_override = false
	GlobalScript.modal_ui_open = false
	if PauseMenu._is_open:
		PauseMenu.close_pause()
	get_tree().paused = false
	if is_instance_valid(rect):
		rect.mouse_filter = Control.MOUSE_FILTER_STOP

	AudioManager.play_sfx("drop_launch", 0.02)

	var overlay := Control.new()
	overlay.name = "RedeployOverlay"
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(overlay)

	var vp_sz := get_viewport().get_visible_rect().size
	var half_h := vp_sz.y * 0.5 + 4.0

	var top_shutter := ColorRect.new()
	top_shutter.color = Color(0.03, 0.05, 0.09, 1.0)
	top_shutter.position = Vector2(0.0, -half_h)
	top_shutter.size = Vector2(vp_sz.x, half_h)
	overlay.add_child(top_shutter)

	var bot_shutter := ColorRect.new()
	bot_shutter.color = Color(0.03, 0.05, 0.09, 1.0)
	bot_shutter.position = Vector2(0.0, vp_sz.y)
	bot_shutter.size = Vector2(vp_sz.x, half_h)
	overlay.add_child(bot_shutter)

	var seam := ColorRect.new()
	seam.color = Color(0.35, 0.94, 1.0, 0.0)
	seam.position = Vector2(0.0, vp_sz.y * 0.5 - 1.5)
	seam.size = Vector2(vp_sz.x, 3.0)
	overlay.add_child(seam)

	var banner := VBoxContainer.new()
	banner.set_anchors_preset(Control.PRESET_CENTER)
	banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	banner.grow_vertical = Control.GROW_DIRECTION_BOTH
	banner.alignment = BoxContainer.ALIGNMENT_CENTER
	banner.add_theme_constant_override("separation", 3)
	banner.modulate.a = 0.0
	overlay.add_child(banner)

	var title := Label.new()
	title.text = "ORBITAL REDEPLOYMENT"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 14)
	title.add_theme_color_override("font_color", Color(0.42, 0.96, 1.0))
	banner.add_child(title)

	var sub := Label.new()
	var pdef: Dictionary = GlobalScript.PLANET_DEFS.get(GlobalScript.selected_planet, {})
	var pname := String(pdef.get("name", "SURFACE")).to_upper()
	sub.text = "DROP POD ENGAGED  //  %s" % pname
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 8)
	sub.add_theme_color_override("font_color", Color(0.95, 0.72, 0.30))
	banner.add_child(sub)

	var tw_in := create_tween().set_parallel(true)
	tw_in.set_ignore_time_scale(true)
	tw_in.tween_property(top_shutter, "position:y", 0.0, 0.24).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	tw_in.tween_property(bot_shutter, "position:y", vp_sz.y * 0.5 - 2.0, 0.24).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	tw_in.tween_property(seam, "color:a", 0.95, 0.22).set_delay(0.12)
	tw_in.tween_property(banner, "modulate:a", 1.0, 0.16).set_delay(0.18)
	await tw_in.finished

	await get_tree().create_timer(0.28, true, false, true).timeout

	Randomizer.pending_drop_in = true
	GlobalScript.reset_stats()
	Randomizer.start_run()

	await get_tree().process_frame
	await get_tree().process_frame

	var tw_out := create_tween().set_parallel(true)
	tw_out.set_ignore_time_scale(true)
	tw_out.tween_property(banner, "modulate:a", 0.0, 0.14)
	tw_out.tween_property(seam, "color:a", 0.0, 0.14)
	tw_out.tween_property(top_shutter, "position:y", -half_h, 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).set_delay(0.05)
	tw_out.tween_property(bot_shutter, "position:y", vp_sz.y + 4.0, 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).set_delay(0.05)
	await tw_out.finished

	if is_instance_valid(overlay):
		overlay.queue_free()
	is_transitioning = false
	if is_instance_valid(rect):
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE

