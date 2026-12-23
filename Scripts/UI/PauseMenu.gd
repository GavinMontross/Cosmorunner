extends CanvasLayer
## In-game Pause Menu (Esc) + global F11 / Alt+Enter fullscreen toggle.

@onready var overlay: Control = $Root
@onready var main_box: VBoxContainer = $Root/Center/Panel/Stack/MainBtns
@onready var restart_btn: Button = $Root/Center/Panel/Stack/MainBtns/RestartBtn
@onready var settings_box: VBoxContainer = $Root/Center/Panel/Stack/SettingsBox
@onready var vol_slider: HSlider = $Root/Center/Panel/Stack/SettingsBox/VolRow/VolSlider
@onready var vol_val: Label = $Root/Center/Panel/Stack/SettingsBox/VolRow/VolVal
@onready var fs_check: CheckButton = $Root/Center/Panel/Stack/SettingsBox/FsCheck
@onready var res_opt: OptionButton = $Root/Center/Panel/Stack/SettingsBox/ResRow/ResOpt
@onready var shake_check: CheckButton = $Root/Center/Panel/Stack/SettingsBox/ShakeCheck
@onready var reset_btn: Button = $Root/Center/Panel/Stack/SettingsBox/ResetBtn
@onready var confirm_box: VBoxContainer = $Root/Center/Panel/Stack/SettingsBox/ConfirmResetBox
@onready var confirm_yes: Button = $Root/Center/Panel/Stack/SettingsBox/ConfirmResetBox/Row/YesBtn
@onready var confirm_no: Button = $Root/Center/Panel/Stack/SettingsBox/ConfirmResetBox/Row/NoBtn

var _is_open: bool = false


func _ready() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	overlay.visible = false
	settings_box.visible = false

	if not vol_slider.value_changed.is_connected(_on_vol_changed):
		vol_slider.value_changed.connect(_on_vol_changed)
	if not fs_check.toggled.is_connected(_on_fs_toggled):
		fs_check.toggled.connect(_on_fs_toggled)
	if not res_opt.item_selected.is_connected(_on_res_selected):
		res_opt.item_selected.connect(_on_res_selected)
	if not shake_check.toggled.is_connected(_on_shake_toggled):
		shake_check.toggled.connect(_on_shake_toggled)
	if not reset_btn.pressed.is_connected(_on_reset_pressed):
		reset_btn.pressed.connect(_on_reset_pressed)
	if not confirm_yes.pressed.is_connected(_on_confirm_reset_yes):
		confirm_yes.pressed.connect(_on_confirm_reset_yes)
	if not confirm_no.pressed.is_connected(_on_confirm_reset_no):
		confirm_no.pressed.connect(_on_confirm_reset_no)

	_load_settings()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var k := event as InputEventKey
		if k.keycode == KEY_F11 or (k.keycode == KEY_ENTER and k.alt_pressed):
			get_viewport().set_input_as_handled()
			_toggle_fullscreen_hotkey()
			return

	if not event.is_action_pressed("pause"):
		return
	if GlobalScript.modal_ui_open:
		return
	if SceneTransition.is_transitioning:
		return
	var cs := get_tree().current_scene
	if not is_instance_valid(cs):
		return
	var sname := cs.name
	if not (sname == "Hub" or sname == "ProceduralLevel" or sname.begins_with("Level")):
		return
	var player := get_tree().get_first_node_in_group("player")
	if player and "_is_dead" in player and player._is_dead:
		return

	get_viewport().set_input_as_handled()
	if _is_open:
		if settings_box.visible:
			_close_settings()
		else:
			close_pause()
	else:
		open_pause()


func _toggle_fullscreen_hotkey() -> void:
	var currently_fs := GlobalScript.is_window_fullscreen() or GlobalScript.is_fullscreen
	var target_fs := not currently_fs
	GlobalScript.apply_display_mode(target_fs)
	fs_check.set_pressed_no_signal(target_fs)
	GlobalScript.save_settings(GlobalScript.master_volume, target_fs, GlobalScript.screen_shake_enabled)
	var cs := get_tree().current_scene
	if cs and cs.name == "Menu" and cs.has_node("Center/SettingsPanel/Col/FsCheck"):
		cs.get_node("Center/SettingsPanel/Col/FsCheck").set_pressed_no_signal(target_fs)


func open_pause() -> void:
	_is_open = true
	AudioManager.play_sfx("pause_open", 0.02)
	_load_settings()
	fs_check.set_pressed_no_signal(GlobalScript.is_window_fullscreen() or GlobalScript.is_fullscreen)
	main_box.visible = true
	var cs := get_tree().current_scene
	if is_instance_valid(restart_btn):
		restart_btn.visible = cs == null or cs.name != "Hub"
	settings_box.visible = false
	overlay.visible = true
	get_tree().paused = true


func close_pause() -> void:
	_is_open = false
	AudioManager.play_sfx("pause_close", 0.02)
	overlay.visible = false
	get_tree().paused = false


func _on_resume_pressed() -> void:
	close_pause()


func _on_restart_pressed() -> void:
	if SceneTransition.is_transitioning:
		return
	var cs := get_tree().current_scene
	if cs and cs.name == "Hub":
		return
	close_pause()
	Engine.time_scale = 1.0
	Juice.camera_override = false
	Juice.zoom_override = false
	GlobalScript.modal_ui_open = false
	SceneTransition.switch()
	await get_tree().create_timer(0.35).timeout
	if is_inside_tree():
		Randomizer.start_run()
		SceneTransition.end()


func _on_settings_pressed() -> void:
	fs_check.set_pressed_no_signal(GlobalScript.is_window_fullscreen() or GlobalScript.is_fullscreen)
	confirm_box.visible = false
	reset_btn.visible = true
	main_box.visible = false
	settings_box.visible = true


func _close_settings() -> void:
	_save_settings()
	confirm_box.visible = false
	reset_btn.visible = true
	settings_box.visible = false
	main_box.visible = true


func _on_reset_pressed() -> void:
	reset_btn.visible = false
	confirm_box.visible = true


func _on_confirm_reset_no() -> void:
	confirm_box.visible = false
	reset_btn.visible = true


func _on_confirm_reset_yes() -> void:
	if SceneTransition.is_transitioning:
		return
	GlobalScript.reset_all_progression()
	Randomizer.reset_run()
	confirm_box.visible = false
	reset_btn.visible = true
	close_pause()
	Engine.time_scale = 1.0
	Juice.camera_override = false
	Juice.zoom_override = false
	GlobalScript.modal_ui_open = false
	get_tree().change_scene_to_file("res://Scenes/Hub.tscn")


func _on_quit_menu_pressed() -> void:
	if SceneTransition.is_transitioning:
		return
	close_pause()
	Engine.time_scale = 1.0
	Juice.camera_override = false
	Juice.zoom_override = false
	GlobalScript.modal_ui_open = false
	AudioManager.stop_all_music()
	GlobalScript.reset_stats()
	Randomizer.reset_run()
	SceneTransition.switch()
	await get_tree().create_timer(0.35).timeout
	if is_inside_tree():
		get_tree().change_scene_to_file("res://Scenes/Menu.tscn")
		SceneTransition.end()


func _on_vol_changed(val: float) -> void:
	vol_val.text = "%d%%" % int(round(val * 100.0))
	GlobalScript.apply_volume(val)


func _on_fs_toggled(on: bool) -> void:
	GlobalScript.apply_display_mode(on, res_opt.selected)
	_save_settings()


func _on_res_selected(idx: int) -> void:
	fs_check.set_pressed_no_signal(false)
	GlobalScript.apply_display_mode(false, idx)
	_save_settings()


func _on_shake_toggled(on: bool) -> void:
	GlobalScript.screen_shake_enabled = on
	_save_settings()


func _load_settings() -> void:
	var s: Dictionary = GlobalScript.load_and_apply_settings(false)
	var vol: float = float(s["master_volume"])
	var fs: bool = bool(s["fullscreen"])
	var shake: bool = bool(s["screen_shake"])
	vol_slider.set_value_no_signal(vol)
	vol_val.text = "%d%%" % int(round(vol * 100.0))
	fs_check.set_pressed_no_signal(fs)
	res_opt.select(int(s.get("resolution_idx", 1)))
	shake_check.set_pressed_no_signal(shake)


func _save_settings() -> void:
	GlobalScript.save_settings(vol_slider.value, fs_check.button_pressed, shake_check.button_pressed, res_opt.selected)
