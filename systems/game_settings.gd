class_name GameSettings
extends RefCounted

signal settings_changed

const SETTINGS_PATH := "user://game_settings.json"
const SCHEMA_VERSION := 1

const RESOLUTION_PRESETS: Array[Dictionary] = [
	{"id": "low_res", "label": "Performance (70%)", "scale": 0.70, "win_w": 1024, "win_h": 576},
	{"id": "balanced", "label": "Balanced (85%)", "scale": 0.85, "win_w": 1280, "win_h": 720},
	{"id": "hd", "label": "Native HD (100%)", "scale": 1.00, "win_w": 1600, "win_h": 900},
	{"id": "fhd", "label": "Full HD (100% 1080p)", "scale": 1.00, "win_w": 1920, "win_h": 1080},
]

const CAMERA_MODES: Array[String] = ["FPP", "TPP"]

var graphics_quality: String = "Medium"
var resolution_index: int = 2
var render_distance: int = 3
var sound_volume: float = 0.85
var music_volume: float = 0.65
var default_camera_mode: String = "TPP"
var selected_hero_id: String = "Assassin"
var fullscreen: bool = false


func _init() -> void:
	reset_defaults(false)


func reset_defaults(emit_change: bool = true) -> void:
	var is_mobile := OS.has_feature("android") or OS.has_feature("ios") or OS.has_feature("mobile")
	graphics_quality = "Medium" if is_mobile else "PC"
	resolution_index = 1 if is_mobile else 2
	render_distance = 3 if is_mobile else 5
	sound_volume = 0.85
	music_volume = 0.65
	default_camera_mode = "TPP"
	selected_hero_id = "Assassin"
	fullscreen = false
	if emit_change:
		settings_changed.emit()


func get_resolution_preset() -> Dictionary:
	var idx := clampi(resolution_index, 0, RESOLUTION_PRESETS.size() - 1)
	return RESOLUTION_PRESETS[idx]


func get_resolution_scale() -> float:
	return float(get_resolution_preset().get("scale", 1.0))


func get_resolution_label() -> String:
	return String(get_resolution_preset().get("label", "Native HD (100%)"))


func set_graphics_quality(preset_name: String) -> void:
	var normalized := "PC" if preset_name == "Ultra" else preset_name
	if normalized in PerformanceManager.PRESET_NAMES:
		graphics_quality = normalized
		var is_mobile := OS.has_feature("android") or OS.has_feature("ios") or OS.has_feature("mobile")
		match normalized:
			"Low":
				render_distance = 2 if is_mobile else 3
			"Medium":
				render_distance = 3 if is_mobile else 4
			"High":
				render_distance = 4 if is_mobile else 5
			"PC":
				render_distance = 5
		settings_changed.emit()


func set_resolution_index(idx: int) -> void:
	resolution_index = clampi(idx, 0, RESOLUTION_PRESETS.size() - 1)
	settings_changed.emit()


func set_render_distance(chunks: int) -> void:
	render_distance = clampi(chunks, 2, 6)
	settings_changed.emit()


func set_sound_volume(vol: float) -> void:
	sound_volume = clampf(vol, 0.0, 1.0)
	settings_changed.emit()


func set_music_volume(vol: float) -> void:
	music_volume = clampf(vol, 0.0, 1.0)
	settings_changed.emit()


func set_default_camera_mode(mode_name: String) -> void:
	var upper := mode_name.to_upper()
	default_camera_mode = "TPP" if (upper == "TPP" or upper == "THIRD_PERSON") else "FPP"
	settings_changed.emit()


func set_selected_hero_id(hid: String) -> void:
	if hid != "":
		selected_hero_id = hid
		settings_changed.emit()


func set_fullscreen(enabled: bool) -> void:
	fullscreen = enabled
	settings_changed.emit()


func apply_to_engine(tree_root: Viewport, audio_mgr: Node = null) -> void:
	if tree_root != null and DisplayServer.get_name() != "headless":
		tree_root.scaling_3d_scale = get_resolution_scale()
		var is_mobile := OS.has_feature("android") or OS.has_feature("ios") or OS.has_feature("mobile")
		if not is_mobile:
			if fullscreen:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
			else:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
				var rp := get_resolution_preset()
				var target_sz := Vector2i(int(rp.get("win_w", 1280)), int(rp.get("win_h", 720)))
				if DisplayServer.window_get_size() != target_sz:
					DisplayServer.window_set_size(target_sz)

	if audio_mgr != null:
		if audio_mgr.has_method("set_sfx_volume_linear"):
			audio_mgr.call("set_sfx_volume_linear", sound_volume)
		if audio_mgr.has_method("set_music_volume_linear"):
			audio_mgr.call("set_music_volume_linear", music_volume)


func to_dict() -> Dictionary:
	return {
		"schema_version": SCHEMA_VERSION,
		"graphics_quality": graphics_quality,
		"resolution_index": resolution_index,
		"render_distance": render_distance,
		"sound_volume": sound_volume,
		"music_volume": music_volume,
		"default_camera_mode": default_camera_mode,
		"selected_hero_id": selected_hero_id,
		"fullscreen": fullscreen,
	}


func from_dict(data: Dictionary, emit_change: bool = true) -> void:
	var gq := String(data.get("graphics_quality", graphics_quality))
	if gq == "Ultra":
		gq = "PC"
	if gq in PerformanceManager.PRESET_NAMES:
		graphics_quality = gq
	resolution_index = clampi(int(data.get("resolution_index", resolution_index)), 0, RESOLUTION_PRESETS.size() - 1)
	render_distance = clampi(int(data.get("render_distance", render_distance)), 2, 6)
	sound_volume = clampf(float(data.get("sound_volume", 0.85)), 0.0, 1.0)
	music_volume = clampf(float(data.get("music_volume", 0.65)), 0.0, 1.0)
	var cm := String(data.get("default_camera_mode", "TPP")).to_upper()
	default_camera_mode = "FPP" if (cm == "FPP" or cm == "FIRST_PERSON") else "TPP"
	selected_hero_id = String(data.get("selected_hero_id", "Assassin"))
	if selected_hero_id == "":
		selected_hero_id = "Assassin"
	fullscreen = bool(data.get("fullscreen", false))
	if emit_change:
		settings_changed.emit()


func save_settings(custom_path: String = "") -> bool:
	var path := custom_path if custom_path != "" else SETTINGS_PATH
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_error("GameSettings: Cannot write " + path)
		return false
	f.store_string(JSON.stringify(to_dict(), "  "))
	f.close()
	return true


func load_settings(custom_path: String = "") -> bool:
	var path := custom_path if custom_path != "" else SETTINGS_PATH
	if not FileAccess.file_exists(path):
		return false
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return false
	var text := f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(text)
	if not (parsed is Dictionary):
		return false
	from_dict(parsed as Dictionary, true)
	return true
