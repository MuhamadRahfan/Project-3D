class_name ControlSettings
extends RefCounted

signal settings_changed

const SETTINGS_PATH := "user://control_settings.json"
const SCHEMA_VERSION := 1

enum SprintMode {
	TOGGLE = 0,
	HOLD = 1,
	AUTO_PUSH = 2,
}

enum TouchControlsMode {
	AUTO = 0,
	ALWAYS_SHOW = 1,
	ALWAYS_HIDE = 2,
}

const SPRINT_MODE_NAMES: Array[String] = ["Toggle", "Hold", "Auto-Push"]
const TOUCH_MODE_NAMES: Array[String] = ["Auto", "Always On", "Hidden"]

const DEFAULT_LAYOUT: Dictionary = {
	"joystick": [0.135, 0.76],
	"sprint": [0.235, 0.62],
	"attack": [0.895, 0.78],
	"heavy": [0.735, 0.69],
	"jump": [0.785, 0.80],
	"interact": [0.815, 0.61],
	"eat": [0.925, 0.56],
	"fire": [0.925, 0.43],
	"wall": [0.855, 0.46],
	"lock": [0.925, 0.31],
}

var joystick_sensitivity: float = 1.0
var camera_sensitivity: float = 1.0
var button_size: float = 1.0
var button_opacity: float = 0.82
var invert_camera_y: bool = false
var invert_camera_x: bool = false
var sprint_mode: int = SprintMode.TOGGLE
var touch_controls_mode: int = TouchControlsMode.AUTO
var custom_layout: Dictionary = {}


func _init() -> void:
	reset_defaults(false)


func reset_defaults(emit_change: bool = true) -> void:
	joystick_sensitivity = 1.0
	camera_sensitivity = 1.0
	button_size = 1.0
	button_opacity = 0.82
	invert_camera_y = false
	invert_camera_x = false
	sprint_mode = SprintMode.TOGGLE
	touch_controls_mode = TouchControlsMode.AUTO
	reset_layout(false)
	if emit_change:
		settings_changed.emit()


func reset_layout(emit_change: bool = true) -> void:
	custom_layout.clear()
	for k in DEFAULT_LAYOUT.keys():
		var arr: Array = DEFAULT_LAYOUT[k] as Array
		custom_layout[String(k)] = [float(arr[0]), float(arr[1])]
	if emit_change:
		settings_changed.emit()


func get_control_pos(control_id: String) -> Vector2:
	if custom_layout.has(control_id):
		var v: Variant = custom_layout[control_id]
		if v is Array and (v as Array).size() >= 2:
			var a: Array = v as Array
			return Vector2(clampf(float(a[0]), 0.04, 0.96), clampf(float(a[1]), 0.14, 0.94))
	if DEFAULT_LAYOUT.has(control_id):
		var d: Array = DEFAULT_LAYOUT[control_id] as Array
		return Vector2(float(d[0]), float(d[1]))
	return Vector2(0.5, 0.5)


func set_control_pos(control_id: String, norm_pos: Vector2, emit_change: bool = true) -> void:
	var clamped := Vector2(clampf(norm_pos.x, 0.04, 0.96), clampf(norm_pos.y, 0.14, 0.94))
	custom_layout[control_id] = [clamped.x, clamped.y]
	if emit_change:
		settings_changed.emit()


func set_joystick_sensitivity(val: float) -> void:
	joystick_sensitivity = clampf(val, 0.5, 2.0)
	settings_changed.emit()


func set_camera_sensitivity(val: float) -> void:
	camera_sensitivity = clampf(val, 0.25, 2.5)
	settings_changed.emit()


func set_button_size(val: float) -> void:
	button_size = clampf(val, 0.75, 1.45)
	settings_changed.emit()


func set_button_opacity(val: float) -> void:
	button_opacity = clampf(val, 0.30, 1.0)
	settings_changed.emit()


func set_invert_camera_y(inv: bool) -> void:
	invert_camera_y = inv
	settings_changed.emit()


func set_invert_camera_x(inv: bool) -> void:
	invert_camera_x = inv
	settings_changed.emit()


func set_sprint_mode(mode_idx: int) -> void:
	sprint_mode = clampi(mode_idx, 0, SPRINT_MODE_NAMES.size() - 1)
	settings_changed.emit()


func set_touch_controls_mode(mode_idx: int) -> void:
	touch_controls_mode = clampi(mode_idx, 0, TOUCH_MODE_NAMES.size() - 1)
	settings_changed.emit()


func should_show_touch_controls() -> bool:
	match touch_controls_mode:
		TouchControlsMode.ALWAYS_SHOW:
			return true
		TouchControlsMode.ALWAYS_HIDE:
			return false
		_:
			return is_touch_device()


static func is_touch_device() -> bool:
	if OS.has_feature("android") or OS.has_feature("ios") or OS.has_feature("mobile"):
		return true
	if DisplayServer.get_name() != "headless" and DisplayServer.is_touchscreen_available():
		return true
	return false


func to_dict() -> Dictionary:
	return {
		"schema_version": SCHEMA_VERSION,
		"joystick_sensitivity": joystick_sensitivity,
		"camera_sensitivity": camera_sensitivity,
		"button_size": button_size,
		"button_opacity": button_opacity,
		"invert_camera_y": invert_camera_y,
		"invert_camera_x": invert_camera_x,
		"sprint_mode": sprint_mode,
		"touch_controls_mode": touch_controls_mode,
		"custom_layout": custom_layout.duplicate(true),
	}


func from_dict(data: Dictionary, emit_change: bool = true) -> void:
	joystick_sensitivity = clampf(float(data.get("joystick_sensitivity", 1.0)), 0.5, 2.0)
	camera_sensitivity = clampf(float(data.get("camera_sensitivity", 1.0)), 0.25, 2.5)
	button_size = clampf(float(data.get("button_size", 1.0)), 0.75, 1.45)
	button_opacity = clampf(float(data.get("button_opacity", 0.82)), 0.30, 1.0)
	invert_camera_y = bool(data.get("invert_camera_y", false))
	invert_camera_x = bool(data.get("invert_camera_x", false))
	sprint_mode = clampi(int(data.get("sprint_mode", SprintMode.TOGGLE)), 0, SPRINT_MODE_NAMES.size() - 1)
	touch_controls_mode = clampi(int(data.get("touch_controls_mode", TouchControlsMode.AUTO)), 0, TOUCH_MODE_NAMES.size() - 1)

	reset_layout(false)
	var saved_layout: Variant = data.get("custom_layout", null)
	if saved_layout is Dictionary:
		var sl: Dictionary = saved_layout as Dictionary
		for k in sl.keys():
			var v: Variant = sl[k]
			if v is Array and (v as Array).size() >= 2:
				var a: Array = v as Array
				custom_layout[String(k)] = [
					clampf(float(a[0]), 0.04, 0.96),
					clampf(float(a[1]), 0.14, 0.94),
				]
	if emit_change:
		settings_changed.emit()


func save_settings(custom_path: String = "") -> bool:
	var path := custom_path if custom_path != "" else SETTINGS_PATH
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_error("ControlSettings: Unable to open %s for writing." % path)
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


static func ensure_input_map() -> void:
	var key_bindings: Dictionary = {
		"move_forward": [KEY_W, KEY_UP],
		"move_back": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT],
		"move_right": [KEY_D, KEY_RIGHT],
		"sprint": [KEY_SHIFT],
		"jump": [KEY_SPACE],
		"interact": [KEY_E],
		"inventory": [KEY_TAB, KEY_I],
		"switch_camera": [KEY_V],
		"pause_menu": [KEY_ESCAPE],
		"swap_weapon": [KEY_X],
		"rpg_codex": [KEY_K, KEY_J],
		"rpg_skill_1": [KEY_Q],
		"rpg_skill_2": [KEY_R],
		"rpg_skill_3": [KEY_C],
		"lock_on": [KEY_T],
		"heavy_attack": [KEY_H],
		"quick_eat": [KEY_F],
		"quick_campfire": [KEY_B],
		"quick_shelter": [KEY_G],
		"quick_save": [KEY_F5],
		"hotbar_1": [KEY_1],
		"hotbar_2": [KEY_2],
		"hotbar_3": [KEY_3],
		"hotbar_4": [KEY_4],
		"hotbar_5": [KEY_5],
		"hotbar_6": [KEY_6],
		"hotbar_7": [KEY_7],
		"hotbar_8": [KEY_8],
		"hotbar_9": [KEY_9],
	}

	for action_name: String in key_bindings.keys():
		if not InputMap.has_action(action_name):
			InputMap.add_action(action_name)
		var keys: Array = key_bindings[action_name] as Array
		for kc_v in keys:
			var kc: int = int(kc_v)
			if not _action_has_key(action_name, kc):
				var ev := InputEventKey.new()
				ev.physical_keycode = kc as Key
				ev.keycode = kc as Key
				InputMap.action_add_event(action_name, ev)

	if not InputMap.has_action("attack"):
		InputMap.add_action("attack")
	if not _action_has_mouse_button("attack", MOUSE_BUTTON_LEFT):
		var mb := InputEventMouseButton.new()
		mb.button_index = MOUSE_BUTTON_LEFT
		InputMap.action_add_event("attack", mb)

	if not _action_has_mouse_button("heavy_attack", MOUSE_BUTTON_RIGHT):
		var mb_r := InputEventMouseButton.new()
		mb_r.button_index = MOUSE_BUTTON_RIGHT
		InputMap.action_add_event("heavy_attack", mb_r)

	if not _action_has_mouse_button("lock_on", MOUSE_BUTTON_MIDDLE):
		var mb_m := InputEventMouseButton.new()
		mb_m.button_index = MOUSE_BUTTON_MIDDLE
		InputMap.action_add_event("lock_on", mb_m)


static func _action_has_key(action_name: String, keycode: int) -> bool:
	for ev in InputMap.action_get_events(action_name):
		if ev is InputEventKey:
			var kev := ev as InputEventKey
			if kev.keycode == keycode or kev.physical_keycode == keycode:
				return true
	return false


static func _action_has_mouse_button(action_name: String, button_index: int) -> bool:
	for ev in InputMap.action_get_events(action_name):
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == button_index:
			return true
	return false
