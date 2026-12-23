class_name UpdateManager
extends Node
## Checks GitHub Releases for newer CosmoRunner builds, downloads the platform
## artifact with progress + SHA-256 verification, and hands off to a tiny OS
## helper script that replaces the running app and relaunches it.

const REPO_OWNER := "GavinMontross"
const REPO_NAME := "Cosmorunner"
const API_LATEST_URL := "https://api.github.com/repos/GavinMontross/Cosmorunner/releases/latest"
const RELEASES_PAGE_URL := "https://github.com/GavinMontross/Cosmorunner/releases/latest"
const ASSET_WINDOWS := "CosmoRunner-Windows.exe"
const ASSET_MACOS := "CosmoRunner-macOS.dmg"

signal check_started()
signal check_finished(has_update: bool, latest_version: String, status_text: String, ok: bool)
signal download_progress(downloaded_bytes: int, total_bytes: int)
signal update_status(message: String)
signal update_failed(reason: String)
signal update_handed_off(message: String)

static var _cache_valid: bool = false
static var _cache_has_update: bool = false
static var _cache_latest_version: String = ""
static var _cache_download_url: String = ""
static var _cache_asset_name: String = ""
static var _cache_asset_size: int = 0
static var _cache_sha256: String = ""
static var _cache_release_url: String = RELEASES_PAGE_URL
static var _cache_status_text: String = ""

var _check_http: HTTPRequest
var _download_http: HTTPRequest
var _is_checking: bool = false
var _is_downloading: bool = false
var _is_applying: bool = false
var _canceled: bool = false
var _download_path: String = ""


static func get_current_version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", "1.0.0")).strip_edges().trim_prefix("v").trim_prefix("V")


static func normalize_version(v: String) -> String:
	return v.strip_edges().trim_prefix("v").trim_prefix("V")


static func compare_versions(a: String, b: String) -> int:
	var pa := _parse_version_parts(a)
	var pb := _parse_version_parts(b)
	for i in range(3):
		if pa[i] < pb[i]:
			return -1
		if pa[i] > pb[i]:
			return 1
	return 0


static func _parse_version_parts(v: String) -> Array[int]:
	var clean := normalize_version(v)
	var dash := clean.find("-")
	if dash != -1:
		clean = clean.substr(0, dash)
	var plus := clean.find("+")
	if plus != -1:
		clean = clean.substr(0, plus)
	var parts := clean.split(".")
	var nums: Array[int] = [0, 0, 0]
	for i in range(mini(parts.size(), 3)):
		var seg := parts[i].strip_edges()
		if seg.is_valid_int():
			nums[i] = seg.to_int()
	return nums


static func get_platform_asset_name(os_name: String = OS.get_name()) -> String:
	if os_name == "Windows":
		return ASSET_WINDOWS
	if os_name == "macOS":
		return ASSET_MACOS
	return ""


static func parse_release_payload(data: Dictionary, current_ver: String, os_name: String = OS.get_name()) -> Dictionary:
	var tag := str(data.get("tag_name", ""))
	var latest_ver := normalize_version(tag)
	var rel_url := str(data.get("html_url", RELEASES_PAGE_URL))
	if rel_url.is_empty():
		rel_url = RELEASES_PAGE_URL
	var want_asset := get_platform_asset_name(os_name)
	var dl_url := ""
	var asset_name := ""
	var asset_size := 0
	var sha256 := ""

	var assets_raw: Variant = data.get("assets", [])
	if assets_raw is Array and not want_asset.is_empty():
		for item in (assets_raw as Array):
			if not (item is Dictionary):
				continue
			var asset := item as Dictionary
			if str(asset.get("name", "")) == want_asset:
				asset_name = want_asset
				dl_url = str(asset.get("browser_download_url", ""))
				asset_size = int(asset.get("size", 0))
				var digest := str(asset.get("digest", ""))
				if digest.begins_with("sha256:"):
					sha256 = digest.trim_prefix("sha256:").strip_edges().to_lower()
				break

	return {
		"ok": not latest_ver.is_empty(),
		"latest_version": latest_ver,
		"has_update": (not latest_ver.is_empty()) and (compare_versions(current_ver, latest_ver) < 0),
		"download_url": dl_url,
		"asset_name": asset_name,
		"asset_size": asset_size,
		"sha256": sha256,
		"release_url": rel_url,
	}


static func resolve_macos_app_bundle(exec_path: String) -> String:
	var cur := exec_path.simplify_path()
	while not cur.is_empty() and cur != "/":
		if cur.ends_with(".app"):
			return cur
		var parent := cur.get_base_dir()
		if parent == cur:
			break
		cur = parent
	return ""


static func is_macos_bundle_translocated_or_readonly(app_path: String) -> bool:
	if app_path.is_empty():
		return true
	if app_path.begins_with("/Volumes/"):
		return true
	if "/AppTranslocation/" in app_path:
		return true
	return false


static func build_windows_updater_bat(pid: int, new_exe: String, target_exe: String) -> String:
	var new_win := new_exe.replace("/", "\\")
	var tgt_win := target_exe.replace("/", "\\")
	var lines: Array[String] = [
		"@echo off",
		"setlocal",
		"set \"PID=%d\"" % pid,
		"set \"NEW_EXE=%s\"" % new_win,
		"set \"TARGET_EXE=%s\"" % tgt_win,
		"set /a WAIT_LOOPS=0",
		":wait_loop",
		"tasklist /FI \"PID eq %PID%\" 2>NUL | find /I \"%PID%\" >NUL",
		"if errorlevel 1 goto copy_start",
		"set /a WAIT_LOOPS+=1",
		"if %WAIT_LOOPS% GEQ 30 goto copy_start",
		"timeout /t 1 /nobreak >NUL",
		"goto wait_loop",
		":copy_start",
		"set /a COPY_TRIES=0",
		":copy_loop",
		"copy /Y \"%NEW_EXE%\" \"%TARGET_EXE%\" >NUL 2>&1",
		"if not errorlevel 1 goto copied",
		"set /a COPY_TRIES+=1",
		"if %COPY_TRIES% GEQ 15 goto copy_failed",
		"timeout /t 1 /nobreak >NUL",
		"goto copy_loop",
		":copied",
		"del /F /Q \"%NEW_EXE%\" >NUL 2>&1",
		"start \"\" \"%TARGET_EXE%\"",
		"del /F /Q \"%~f0\" >NUL 2>&1",
		"exit /b 0",
		":copy_failed",
		"start \"\" \"%NEW_EXE%\"",
		"del /F /Q \"%~f0\" >NUL 2>&1",
		"exit /b 1",
		"",
	]
	return "\r\n".join(lines)


static func build_macos_updater_sh() -> String:
	return """#!/bin/bash
set -euo pipefail
trap '' HUP
PID="$1"
DMG_PATH="$2"
TARGET_APP="$3"
MNT_DIR="$(mktemp -d /tmp/cosmorunner_update_XXXXXX)"
BACKUP_APP="${TARGET_APP}.old"

cleanup() {
  hdiutil detach "$MNT_DIR" -quiet -force 2>/dev/null || true
  rmdir "$MNT_DIR" 2>/dev/null || true
}
trap cleanup EXIT

for _ in $(seq 1 60); do
  if ! kill -0 "$PID" 2>/dev/null; then
    break
  fi
  sleep 0.5
done

hdiutil attach "$DMG_PATH" -nobrowse -readonly -mountpoint "$MNT_DIR" -quiet
SRC_APP="$(find "$MNT_DIR" -maxdepth 2 -name "*.app" -type d | head -n 1)"
if [ -z "$SRC_APP" ]; then
  exit 1
fi

rm -rf "$BACKUP_APP"
if [ -d "$TARGET_APP" ]; then
  mv "$TARGET_APP" "$BACKUP_APP"
fi
if ditto "$SRC_APP" "$TARGET_APP"; then
  rm -rf "$BACKUP_APP"
  xattr -cr "$TARGET_APP" 2>/dev/null || true
  rm -f "$DMG_PATH"
else
  rm -rf "$TARGET_APP"
  if [ -d "$BACKUP_APP" ]; then
    mv "$BACKUP_APP" "$TARGET_APP"
  fi
  exit 1
fi

hdiutil detach "$MNT_DIR" -quiet || true
open -n "$TARGET_APP"
rm -f "$0"
"""


func _ready() -> void:
	_check_http = HTTPRequest.new()
	_check_http.name = "CheckHTTP"
	_check_http.timeout = 12.0
	_check_http.request_completed.connect(_on_check_completed)
	add_child(_check_http)

	_download_http = HTTPRequest.new()
	_download_http.name = "DownloadHTTP"
	_download_http.use_threads = true
	_download_http.body_size_limit = -1
	_download_http.download_chunk_size = 65536
	_download_http.timeout = 0.0
	_download_http.request_completed.connect(_on_download_completed)
	add_child(_download_http)


func _exit_tree() -> void:
	if is_instance_valid(_check_http):
		_check_http.cancel_request()
	cancel_download()


func _process(_delta: float) -> void:
	if _is_downloading and is_instance_valid(_download_http):
		var got := _download_http.get_downloaded_bytes()
		var total := _download_http.get_body_size()
		if total <= 0:
			total = _cache_asset_size
		download_progress.emit(got, total)


func is_busy() -> bool:
	return _is_checking or _is_downloading or _is_applying


func is_applying() -> bool:
	return _is_applying


func get_cached_latest_version() -> String:
	return _cache_latest_version


func check_for_updates(force: bool = false) -> void:
	if not force and _cache_valid:
		check_finished.emit(_cache_has_update, _cache_latest_version, _cache_status_text, true)
		return
	if _is_checking:
		return
	_is_checking = true
	check_started.emit()
	var headers := PackedStringArray([
		"User-Agent: CosmoRunner-Updater/" + get_current_version(),
		"Accept: application/vnd.github+json",
	])
	var err := _check_http.request(API_LATEST_URL, headers)
	if err != OK:
		_is_checking = false
		check_finished.emit(false, "", "OFFLINE", false)


func _on_check_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	_is_checking = false
	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
		check_finished.emit(false, "", "OFFLINE", false)
		return
	var text := body.get_string_from_utf8()
	var parsed: Variant = JSON.parse_string(text)
	if not (parsed is Dictionary):
		check_finished.emit(false, "", "OFFLINE", false)
		return

	var info := parse_release_payload(parsed as Dictionary, get_current_version())
	if not bool(info.get("ok", false)):
		check_finished.emit(false, "", "OFFLINE", false)
		return

	_cache_valid = true
	_cache_latest_version = str(info["latest_version"])
	_cache_has_update = bool(info["has_update"])
	_cache_download_url = str(info["download_url"])
	_cache_asset_name = str(info["asset_name"])
	_cache_asset_size = int(info["asset_size"])
	_cache_sha256 = str(info["sha256"])
	_cache_release_url = str(info["release_url"])
	_cache_status_text = ("v%s AVAILABLE" % _cache_latest_version) if _cache_has_update else "UP TO DATE"
	check_finished.emit(_cache_has_update, _cache_latest_version, _cache_status_text, true)


func start_update() -> void:
	if _is_downloading or _is_applying:
		return
	if OS.has_feature("editor") or _cache_download_url.is_empty():
		open_release_page()
		update_handed_off.emit("OPENED RELEASE PAGE IN BROWSER")
		return

	var updates_dir := OS.get_user_data_dir().path_join("updates")
	var mk_err := DirAccess.make_dir_recursive_absolute(updates_dir)
	if mk_err != OK and not DirAccess.dir_exists_absolute(updates_dir):
		update_failed.emit("Could not create update folder.")
		return

	var filename := _cache_asset_name + (".new" if OS.get_name() == "Windows" else "")
	_download_path = updates_dir.path_join(filename)
	if FileAccess.file_exists(_download_path):
		DirAccess.remove_absolute(_download_path)

	_canceled = false
	_is_downloading = true
	_download_http.download_file = _download_path
	update_status.emit("Downloading %s..." % _cache_asset_name)

	var headers := PackedStringArray([
		"User-Agent: CosmoRunner-Updater/" + get_current_version(),
	])
	var err := _download_http.request(_cache_download_url, headers)
	if err != OK:
		_is_downloading = false
		_remove_file_if_exists(_download_path)
		update_failed.emit("Could not start download (err %d)." % err)


func _on_download_completed(result: int, response_code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	_is_downloading = false
	if _canceled:
		_remove_file_if_exists(_download_path)
		return
	if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300 or not FileAccess.file_exists(_download_path):
		_remove_file_if_exists(_download_path)
		update_failed.emit("Download failed (HTTP %d)." % response_code)
		return

	var f := FileAccess.open(_download_path, FileAccess.READ)
	var file_len := f.get_length() if f != null else 0
	if f != null:
		f.close()
	if file_len <= 1_000_000:
		_remove_file_if_exists(_download_path)
		update_failed.emit("Downloaded file appears incomplete.")
		return

	if not _cache_sha256.is_empty():
		update_status.emit("Verifying checksum...")
		var actual_sha := FileAccess.get_sha256(_download_path).to_lower()
		if actual_sha != _cache_sha256:
			_remove_file_if_exists(_download_path)
			update_failed.emit("Checksum mismatch — download corrupted.")
			return

	_apply_downloaded_update()


func cancel_download() -> void:
	if _is_applying:
		return
	_canceled = true
	if _is_downloading:
		_is_downloading = false
		if is_instance_valid(_download_http):
			_download_http.cancel_request()
	if not _download_path.is_empty():
		_remove_file_if_exists(_download_path)


func open_release_page() -> void:
	OS.shell_open(_cache_release_url if not _cache_release_url.is_empty() else RELEASES_PAGE_URL)


func _remove_file_if_exists(path: String) -> void:
	if not path.is_empty() and FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)


func _is_dir_writable(dir_path: String) -> bool:
	if dir_path.is_empty():
		return false
	var probe := dir_path.path_join(".cosmorunner_write_test")
	var f := FileAccess.open(probe, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string("ok")
	f.close()
	DirAccess.remove_absolute(probe)
	return true


func _apply_downloaded_update() -> void:
	_is_applying = true
	update_status.emit("Installing update & restarting...")
	var updates_dir := _download_path.get_base_dir()
	var os_name := OS.get_name()

	if os_name == "Windows":
		var target_exe := OS.get_executable_path()
		if _is_dir_writable(target_exe.get_base_dir()):
			var bat_path := updates_dir.path_join("apply_update.bat")
			var bf := FileAccess.open(bat_path, FileAccess.WRITE)
			if bf == null:
				_is_applying = false
				update_failed.emit("Could not write Windows updater script.")
				return
			bf.store_string(build_windows_updater_bat(OS.get_process_id(), _download_path, target_exe))
			bf.close()
			var pid := OS.create_process("cmd.exe", PackedStringArray(["/c", bat_path.replace("/", "\\")]), false)
			if pid == -1:
				_is_applying = false
				update_failed.emit("Could not launch updater script.")
				return
			await get_tree().create_timer(0.15).timeout
			get_tree().quit()
		else:
			var final_exe := _download_path.trim_suffix(".new")
			_remove_file_if_exists(final_exe)
			var rn_err := DirAccess.rename_absolute(_download_path, final_exe)
			if rn_err == OK:
				_download_path = final_exe
			OS.shell_open(updates_dir)
			_is_applying = false
			update_handed_off.emit("Install folder read-only — opened downloaded installer.")
	elif os_name == "macOS":
		var app_path := resolve_macos_app_bundle(OS.get_executable_path())
		if not is_macos_bundle_translocated_or_readonly(app_path) and _is_dir_writable(app_path.get_base_dir()):
			var sh_path := updates_dir.path_join("apply_update.sh")
			var sf := FileAccess.open(sh_path, FileAccess.WRITE)
			if sf == null:
				_is_applying = false
				update_failed.emit("Could not write macOS updater script.")
				return
			sf.store_string(build_macos_updater_sh())
			sf.close()
			var args := PackedStringArray([sh_path, str(OS.get_process_id()), _download_path, app_path])
			var pid := OS.create_process("/bin/bash", args, false)
			if pid == -1:
				_is_applying = false
				update_failed.emit("Could not launch updater script.")
				return
			await get_tree().create_timer(0.15).timeout
			get_tree().quit()
		else:
			OS.shell_open(_download_path)
			_is_applying = false
			update_handed_off.emit("Opened installer DMG — drag CosmoRunner.app to Applications.")
	else:
		open_release_page()
		_is_applying = false
		update_handed_off.emit("Opened GitHub Releases page.")
