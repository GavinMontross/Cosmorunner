extends Control

@onready var _start_level := preload("res://Scenes/Hub.tscn") as PackedScene
@onready var _audio: AudioStreamPlayer = $AudioStreamPlayer
@onready var _stars: TextureRect = $StarfieldLayer
@onready var _main_panel: VBoxContainer = $Center/MainPanel
@onready var _settings_box: PanelContainer = $Center/SettingsPanel
@onready var _vol_slider: HSlider = $Center/SettingsPanel/Col/VolRow/VolSlider
@onready var _vol_val: Label = $Center/SettingsPanel/Col/VolRow/VolVal
@onready var _fs_check: CheckButton = $Center/SettingsPanel/Col/FsCheck
@onready var _res_opt: OptionButton = $Center/SettingsPanel/Col/ResRow/ResOpt
@onready var _shake_check: CheckButton = $Center/SettingsPanel/Col/ShakeCheck
@onready var _reset_btn: Button = $Center/SettingsPanel/Col/ResetBtn
@onready var _confirm_box: VBoxContainer = $Center/SettingsPanel/Col/ConfirmResetBox
@onready var _confirm_yes: Button = $Center/SettingsPanel/Col/ConfirmResetBox/Row/YesBtn
@onready var _confirm_no: Button = $Center/SettingsPanel/Col/ConfirmResetBox/Row/NoBtn

var _starting: bool = false


func _ready() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	GlobalScript.modal_ui_open = false
	Juice.camera_override = false
	Juice.zoom_override = false
	SceneTransition.is_transitioning = false
	AudioManager.stop_all_music()

	if not _vol_slider.value_changed.is_connected(_on_volume_changed):
		_vol_slider.value_changed.connect(_on_volume_changed)
	if not _fs_check.toggled.is_connected(_on_fullscreen_toggled):
		_fs_check.toggled.connect(_on_fullscreen_toggled)
	if not _res_opt.item_selected.is_connected(_on_resolution_selected):
		_res_opt.item_selected.connect(_on_resolution_selected)
	if not _shake_check.toggled.is_connected(_on_shake_toggled):
		_shake_check.toggled.connect(_on_shake_toggled)
	if not _reset_btn.pressed.is_connected(_on_reset_pressed):
		_reset_btn.pressed.connect(_on_reset_pressed)
	if not _confirm_yes.pressed.is_connected(_on_confirm_reset_yes):
		_confirm_yes.pressed.connect(_on_confirm_reset_yes)
	if not _confirm_no.pressed.is_connected(_on_confirm_reset_no):
		_confirm_no.pressed.connect(_on_confirm_reset_no)

	_load_settings()
	if _audio:
		if _audio.stream is AudioStreamMP3:
			(_audio.stream as AudioStreamMP3).loop = true
		_audio.play()


func _exit_tree() -> void:
	if is_instance_valid(_audio):
		_audio.stop()
		_audio.stream = null


func _process(delta: float) -> void:
	if _stars:
		_stars.position.x -= 18.0 * delta
		if _stars.position.x <= -512.0:
			_stars.position.x += 512.0


func _unhandled_input(event: InputEvent) -> void:
	if _settings_box.visible and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause")):
		get_viewport().set_input_as_handled()
		_close_settings()


func _open_settings() -> void:
	_fs_check.set_pressed_no_signal(GlobalScript.is_window_fullscreen() or GlobalScript.is_fullscreen)
	_confirm_box.visible = false
	_reset_btn.visible = true
	_reset_btn.text = "RESET PROGRESS"
	_main_panel.visible = false
	_settings_box.visible = true


func _close_settings() -> void:
	_save_settings()
	_confirm_box.visible = false
	_reset_btn.visible = true
	_settings_box.visible = false
	_main_panel.visible = true


func _on_reset_pressed() -> void:
	_reset_btn.visible = false
	_confirm_box.visible = true


func _on_confirm_reset_no() -> void:
	_confirm_box.visible = false
	_reset_btn.visible = true


func _on_confirm_reset_yes() -> void:
	GlobalScript.reset_all_progression()
	Randomizer.reset_run()
	_confirm_box.visible = false
	_reset_btn.visible = true
	_reset_btn.text = "PROGRESS RESET!"


func _on_volume_changed(val: float) -> void:
	_vol_val.text = "%d%%" % int(round(val * 100.0))
	GlobalScript.apply_volume(val)


func _on_fullscreen_toggled(on: bool) -> void:
	GlobalScript.apply_display_mode(on, _res_opt.selected)
	_save_settings()


func _on_resolution_selected(idx: int) -> void:
	_fs_check.set_pressed_no_signal(false)
	GlobalScript.apply_display_mode(false, idx)
	_save_settings()


func _on_shake_toggled(on: bool) -> void:
	GlobalScript.screen_shake_enabled = on
	_save_settings()


func _load_settings() -> void:
	var s: Dictionary = GlobalScript.load_and_apply_settings()
	var vol: float = float(s["master_volume"])
	var fs: bool = bool(s["fullscreen"])
	var shake: bool = bool(s["screen_shake"])
	_vol_slider.set_value_no_signal(vol)
	_vol_val.text = "%d%%" % int(round(vol * 100.0))
	_fs_check.set_pressed_no_signal(fs)
	_res_opt.select(int(s.get("resolution_idx", 1)))
	_shake_check.set_pressed_no_signal(shake)


func _save_settings() -> void:
	GlobalScript.save_settings(_vol_slider.value, _fs_check.button_pressed, _shake_check.button_pressed, _res_opt.selected)


func _on_start_pressed() -> void:
	if _starting:
		return
	_starting = true
	GlobalScript.reset_stats()
	Randomizer.reset_run()
	SceneTransition.switch()
	await get_tree().create_timer(0.55).timeout
	if not is_inside_tree():
		return
	get_tree().change_scene_to_packed(_start_level)
	SceneTransition.end()


func _on_exit_pressed() -> void:
	get_tree().quit()
