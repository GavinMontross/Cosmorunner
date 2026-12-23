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
@onready var _update_btn: Button = $Center/MainPanel/BtnBox/UpdateBtn
@onready var _update_panel: PanelContainer = $Center/UpdatePanel
@onready var _upd_ver_diff: Label = $Center/UpdatePanel/Col/VersionDiff
@onready var _upd_status_lbl: Label = $Center/UpdatePanel/Col/StatusLbl
@onready var _upd_progress: ProgressBar = $Center/UpdatePanel/Col/ProgressBar
@onready var _upd_cancel_btn: Button = $Center/UpdatePanel/Col/BtnRow/CancelBtn
@onready var _upd_github_btn: Button = $Center/UpdatePanel/Col/BtnRow/GithubBtn
@onready var _ver_lbl: Label = $UpdateBar/VersionLbl
@onready var _ver_status_lbl: Label = $UpdateBar/StatusLbl
@onready var _check_btn: Button = $UpdateBar/CheckBtn

var _starting: bool = false
var _updater: UpdateManager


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
	if not _update_btn.pressed.is_connected(_on_update_pressed):
		_update_btn.pressed.connect(_on_update_pressed)
	if not _check_btn.pressed.is_connected(_on_check_pressed):
		_check_btn.pressed.connect(_on_check_pressed)
	if not _upd_cancel_btn.pressed.is_connected(_on_update_cancel):
		_upd_cancel_btn.pressed.connect(_on_update_cancel)
	if not _upd_github_btn.pressed.is_connected(_on_open_github_pressed):
		_upd_github_btn.pressed.connect(_on_open_github_pressed)

	_ver_lbl.text = "v" + UpdateManager.get_current_version() + (" (DEV)" if OS.has_feature("editor") else "")
	_updater = UpdateManager.new()
	_updater.name = "UpdateManager"
	_updater.check_started.connect(_on_check_started)
	_updater.check_finished.connect(_on_check_finished)
	_updater.download_progress.connect(_on_download_progress)
	_updater.update_status.connect(_on_update_status)
	_updater.update_failed.connect(_on_update_failed)
	_updater.update_handed_off.connect(_on_update_handed_off)
	add_child(_updater)

	_load_settings()
	if _audio:
		if _audio.stream is AudioStreamMP3:
			(_audio.stream as AudioStreamMP3).loop = true
		_audio.play()

	_updater.check_for_updates(false)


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
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		if _settings_box.visible:
			get_viewport().set_input_as_handled()
			_close_settings()
		elif _update_panel.visible and (_updater == null or not _updater.is_applying()):
			get_viewport().set_input_as_handled()
			_on_update_cancel()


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


func _on_check_pressed() -> void:
	if is_instance_valid(_updater):
		_updater.check_for_updates(true)


func _on_check_started() -> void:
	_ver_status_lbl.text = "CHECKING..."
	_ver_status_lbl.add_theme_color_override("font_color", Color(0.48, 0.72, 0.86, 0.82))
	_check_btn.visible = false


func _on_check_finished(has_update: bool, latest_version: String, status_text: String, ok: bool) -> void:
	_ver_status_lbl.text = status_text
	if has_update:
		_ver_status_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.34, 0.96))
		_check_btn.visible = false
		_update_btn.text = "UPDATE TO v%s" % latest_version
		_update_btn.visible = true
		Juice.pop(_update_btn, 1.08, 0.22)
	elif ok:
		_ver_status_lbl.add_theme_color_override("font_color", Color(0.38, 0.95, 0.62, 0.9))
		_check_btn.text = "CHECK"
		_check_btn.visible = true
		_update_btn.visible = false
	else:
		_ver_status_lbl.add_theme_color_override("font_color", Color(0.62, 0.70, 0.80, 0.75))
		_check_btn.text = "RETRY"
		_check_btn.visible = true
		_update_btn.visible = false


func _on_update_pressed() -> void:
	if not is_instance_valid(_updater):
		return
	var latest := _updater.get_cached_latest_version()
	if latest.is_empty():
		latest = UpdateManager._cache_latest_version
	_main_panel.visible = false
	_settings_box.visible = false
	_update_panel.visible = true
	_upd_ver_diff.text = "v%s  ->  v%s" % [UpdateManager.get_current_version(), latest]
	_upd_status_lbl.text = "Preparing download..."
	_upd_progress.value = 0.0
	_upd_cancel_btn.text = "CANCEL"
	_upd_cancel_btn.disabled = false
	_upd_github_btn.visible = false
	_updater.start_update()


func _on_download_progress(downloaded_bytes: int, total_bytes: int) -> void:
	if total_bytes > 0:
		var pct := clampf(float(downloaded_bytes) / float(total_bytes) * 100.0, 0.0, 100.0)
		_upd_progress.value = pct
		_upd_status_lbl.text = "Downloading... %.1f / %.1f MB (%d%%)" % [
			float(downloaded_bytes) / 1048576.0,
			float(total_bytes) / 1048576.0,
			int(round(pct)),
		]
	else:
		_upd_status_lbl.text = "Downloading... %.1f MB" % (float(downloaded_bytes) / 1048576.0)


func _on_update_status(message: String) -> void:
	_upd_status_lbl.text = message
	if "Verifying" in message or "Installing" in message:
		_upd_progress.value = 100.0
	if "Installing" in message:
		_upd_cancel_btn.disabled = true


func _on_update_failed(reason: String) -> void:
	_upd_status_lbl.text = reason
	_upd_cancel_btn.text = "CLOSE"
	_upd_cancel_btn.disabled = false
	_upd_github_btn.visible = true


func _on_update_handed_off(message: String) -> void:
	_upd_status_lbl.text = message
	_upd_progress.value = 100.0
	_upd_cancel_btn.text = "CLOSE"
	_upd_cancel_btn.disabled = false


func _on_update_cancel() -> void:
	if is_instance_valid(_updater) and _updater.is_applying():
		return
	if is_instance_valid(_updater):
		_updater.cancel_download()
	_update_panel.visible = false
	_main_panel.visible = true


func _on_open_github_pressed() -> void:
	if is_instance_valid(_updater):
		_updater.open_release_page()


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
