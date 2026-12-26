extends Node

signal session_settings_updated
signal save_state_changed

const MAIN_MENU_SCENE := "res://scenes/MainMenu.tscn"
const SETTINGS_SCENE := "res://scenes/Settings.tscn"
const LOADING_SCENE := "res://scenes/LoadingScreen.tscn"
const GAME_WORLD_SCENE := "res://scenes/Main.tscn"

const LEGACY_WORLDS_INDEX := "user://worlds/index.json"

var game_settings: GameSettings = null
var control_settings: ControlSettings = null

var active_save_path: String = SaveSystem.DEFAULT_SAVE_PATH
var pending_return_scene: String = MAIN_MENU_SCENE
var settings_return_scene: String = MAIN_MENU_SCENE
var startup_loading_completed: bool = false
var _initialized: bool = false


func _ready() -> void:
	ensure_initialized()


func ensure_initialized() -> void:
	if _initialized:
		return
	_initialized = true
	process_mode = Node.PROCESS_MODE_ALWAYS
	ControlSettings.ensure_input_map()

	game_settings = GameSettings.new()
	game_settings.load_settings()

	control_settings = ControlSettings.new()
	control_settings.load_settings()

	migrate_legacy_worlds_if_needed()
	apply_global_settings()


func apply_global_settings() -> void:
	ensure_initialized()
	var am := get_node_or_null("/root/AudioManager")
	var vp := get_viewport() if is_inside_tree() else null
	game_settings.apply_to_engine(vp, am)
	session_settings_updated.emit()


func save_all_settings() -> void:
	ensure_initialized()
	game_settings.save_settings()
	control_settings.save_settings()
	apply_global_settings()


func migrate_legacy_worlds_if_needed(target_save_path: String = "", index_path: String = LEGACY_WORLDS_INDEX) -> bool:
	var dest_path := target_save_path if target_save_path != "" else active_save_path
	if FileAccess.file_exists(dest_path):
		return false
	if not FileAccess.file_exists(index_path):
		return false
	var f := FileAccess.open(index_path, FileAccess.READ)
	if f == null:
		return false
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if not (parsed is Dictionary):
		return false
	var data: Dictionary = parsed as Dictionary
	var sel_id: String = String(data.get("selected_world_id", ""))
	var raw_worlds: Variant = data.get("worlds", [])
	if not (raw_worlds is Array) or (raw_worlds as Array).is_empty():
		return false

	var best_path := ""
	var best_time := -1
	for item_v in (raw_worlds as Array):
		if not (item_v is Dictionary):
			continue
		var entry: Dictionary = item_v as Dictionary
		var sp: String = String(entry.get("save_path", ""))
		if sp == "" or not FileAccess.file_exists(sp):
			continue
		if String(entry.get("id", "")) == sel_id:
			best_path = sp
			break
		var lp := int(entry.get("last_played", 0))
		if lp >= best_time:
			best_time = lp
			best_path = sp

	if best_path == "":
		return false
	var ss := SaveSystem.new()
	if not ss.load_world(best_path):
		return false
	if ss.save_world(dest_path):
		save_state_changed.emit()
		return true
	return false


func has_continue_save() -> bool:
	ensure_initialized()
	return FileAccess.file_exists(active_save_path)


func get_continue_summary() -> Dictionary:
	ensure_initialized()
	if not FileAccess.file_exists(active_save_path):
		return {"exists": false}
	var ss := SaveSystem.new()
	if not ss.load_world(active_save_path):
		return {"exists": false}
	var st_dict: Dictionary = ss.rpg_data.get("stats", {}) as Dictionary
	var lvl := maxi(1, int(st_dict.get("level", 1)))
	var wid := String(ss.rpg_data.get("active_waystone", "sanctuary"))
	var wcfg: Dictionary = WorldManager.WAYSTONE_CATALOG.get(wid, WorldManager.WAYSTONE_CATALOG["sanctuary"]) as Dictionary
	var wname := String(wcfg.get("name", "Sanctuary Hearth"))
	var chapter := "Adventure"
	var qs_raw: Variant = ss.rpg_data.get("quests", null)
	if qs_raw is Dictionary:
		var qs := RPGQuestSystem.new()
		qs.from_dict(qs_raw as Dictionary)
		chapter = qs.get_current_chapter_label()
	return {
		"exists": true,
		"hero_id": String(ss.player_data.get("hero_id", "Assassin")),
		"level": lvl,
		"chapter": chapter,
		"waystone_name": wname,
		"day_count": maxi(1, int(ss.progress_data.get("days_survived", 1))),
	}


func continue_adventure() -> bool:
	ensure_initialized()
	if not FileAccess.file_exists(active_save_path):
		return false
	if is_inside_tree() and get_tree() != null:
		get_tree().paused = false
		get_tree().change_scene_to_file(LOADING_SCENE)
	return true


func start_new_adventure(target_save_path: String = "") -> bool:
	ensure_initialized()
	var dest := target_save_path if target_save_path != "" else active_save_path
	var ss := SaveSystem.new()
	ss.reset_adventure_prologue()
	ss.player_data["hero_id"] = "Assassin"
	ss.player_data["camera_mode"] = "TPP" if game_settings == null else game_settings.default_camera_mode
	if not ss.save_world(dest):
		return false
	save_state_changed.emit()
	if target_save_path == "" and is_inside_tree() and get_tree() != null:
		get_tree().paused = false
		get_tree().change_scene_to_file(LOADING_SCENE)
	return true


func open_scene(scene_path: String) -> void:
	ensure_initialized()
	if is_inside_tree() and get_tree() != null:
		get_tree().paused = false
		if not (OS.has_feature("android") or OS.has_feature("ios") or OS.has_feature("mobile")) and DisplayServer.get_name() != "headless":
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		get_tree().change_scene_to_file(scene_path)


func return_to_main_menu() -> void:
	open_scene(MAIN_MENU_SCENE)
