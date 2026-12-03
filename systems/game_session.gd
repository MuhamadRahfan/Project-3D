extends Node

signal session_settings_updated
signal active_world_changed(world_entry: Dictionary)

const MAIN_MENU_SCENE := "res://scenes/MainMenu.tscn"
const WORLD_SELECT_SCENE := "res://scenes/WorldSelect.tscn"
const CREATE_WORLD_SCENE := "res://scenes/CreateWorld.tscn"
const SETTINGS_SCENE := "res://scenes/Settings.tscn"
const LOADING_SCENE := "res://scenes/LoadingScreen.tscn"
const GAME_WORLD_SCENE := "res://scenes/Main.tscn"

var game_settings: GameSettings = null
var control_settings: ControlSettings = null
var world_registry: WorldRegistry = null

var pending_world_id: String = ""
var pending_return_scene: String = MAIN_MENU_SCENE
var settings_return_scene: String = MAIN_MENU_SCENE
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

	world_registry = WorldRegistry.new()
	world_registry.load_registry(true)
	pending_world_id = world_registry.selected_world_id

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


func get_selected_world() -> Dictionary:
	ensure_initialized()
	if pending_world_id != "":
		var entry := world_registry.get_world(pending_world_id)
		if not entry.is_empty():
			return entry
	var sel := world_registry.get_selected_world()
	if not sel.is_empty():
		pending_world_id = String(sel.get("id", ""))
	return sel


func select_world(world_id: String) -> bool:
	ensure_initialized()
	if world_registry.select_world(world_id):
		pending_world_id = world_id
		active_world_changed.emit(get_selected_world())
		return true
	return false


func create_and_select_world(world_name: String, world_seed: int, hero_id: String = "", camera_mode: String = "") -> Dictionary:
	ensure_initialized()
	var use_hero := hero_id if hero_id != "" else game_settings.selected_hero_id
	var use_cam := camera_mode if camera_mode != "" else game_settings.default_camera_mode
	var entry := world_registry.create_world(world_name, world_seed, use_hero, use_cam)
	if not entry.is_empty():
		pending_world_id = String(entry.get("id", ""))
		active_world_changed.emit(entry)
	return entry


func launch_world(world_id: String = "") -> bool:
	ensure_initialized()
	var target_id := world_id if world_id != "" else pending_world_id
	var entry := world_registry.get_world(target_id) if target_id != "" else world_registry.get_selected_world()
	if entry.is_empty():
		return false
	pending_world_id = String(entry.get("id", ""))
	world_registry.select_world(pending_world_id)
	if is_inside_tree() and get_tree() != null:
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
