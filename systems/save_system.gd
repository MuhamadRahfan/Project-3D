class_name SaveSystem
extends Node

const DEFAULT_SAVE_PATH := "user://open_world_save.json"
const SAVE_SCHEMA_VERSION := 1

var save_path: String = DEFAULT_SAVE_PATH
var world_seed: int = 20261203
var player_data: Dictionary = {}
var environment_data: Dictionary = {}
var destroyed_objects: Dictionary = {}
var built_objects: Dictionary = {}
var progress_data: Dictionary = {}


func reset_new_world(new_seed: int) -> void:
	world_seed = new_seed
	player_data = {
		"pos": [16.0, 6.0, 16.0],
		"yaw": 0.0,
		"pitch": 0.0,
		"camera_mode": "FPP",
		"hp": 100.0,
		"stamina": 100.0,
		"hunger": 100.0,
		"wood": 6,
		"stone": 4,
		"berries": 3,
		"ore": 0,
		"weapon_id": "axe_B",
		"secondary_weapon_id": "sword_B",
		"tertiary_weapon_id": "pickaxe",
		"hotbar_slot": 0,
		"hotbar_items": ["axe_B", "sword_B", "pickaxe", "torch", "berries", "wood", "stone", "ore", ""],
		"hero_id": "Knight",
	}
	environment_data = {
		"day_time": 0.32,
		"weather_state": "CLEAR",
		"weather_timer": 45.0,
	}
	destroyed_objects.clear()
	built_objects.clear()
	progress_data = {
		"days_survived": 1,
		"biomes_discovered": [],
		"objects_harvested": 0,
		"structures_built": 0,
		"threats_defeated": 0,
	}


func has_save(custom_path: String = "") -> bool:
	var path := custom_path if custom_path != "" else save_path
	return FileAccess.file_exists(path)


func chunk_key(cx: int, cz: int) -> String:
	return "%d,%d" % [cx, cz]


func mark_object_destroyed(cx: int, cz: int, obj_id: String) -> void:
	var key := chunk_key(cx, cz)
	if not destroyed_objects.has(key):
		destroyed_objects[key] = []
	var arr: Array = destroyed_objects[key]
	if not arr.has(obj_id):
		arr.append(obj_id)
		progress_data["objects_harvested"] = int(progress_data.get("objects_harvested", 0)) + 1


func is_object_destroyed(cx: int, cz: int, obj_id: String) -> bool:
	var key := chunk_key(cx, cz)
	if not destroyed_objects.has(key):
		return false
	var arr: Array = destroyed_objects[key]
	return arr.has(obj_id)


func get_destroyed_set_for_chunk(cx: int, cz: int) -> Dictionary:
	var out: Dictionary = {}
	var key := chunk_key(cx, cz)
	if destroyed_objects.has(key):
		for item in (destroyed_objects[key] as Array):
			out[String(item)] = true
	return out


func add_built_object(cx: int, cz: int, kind: String, pos: Vector3, rot_y: float) -> Dictionary:
	var key := chunk_key(cx, cz)
	if not built_objects.has(key):
		built_objects[key] = []
	var arr: Array = built_objects[key]
	var entry := {
		"id": "b_%d_%d_%d" % [cx, cz, arr.size() + 1],
		"kind": kind,
		"pos": [pos.x, pos.y, pos.z],
		"rot_y": rot_y,
	}
	arr.append(entry)
	progress_data["structures_built"] = int(progress_data.get("structures_built", 0)) + 1
	return entry


func get_built_objects_for_chunk(cx: int, cz: int) -> Array:
	var key := chunk_key(cx, cz)
	if not built_objects.has(key):
		return []
	return (built_objects[key] as Array).duplicate(true)


func record_biome_discovered(biome_name: String) -> bool:
	var list: Array = progress_data.get("biomes_discovered", [])
	if not list.has(biome_name):
		list.append(biome_name)
		progress_data["biomes_discovered"] = list
		return true
	return false


func save_world(custom_path: String = "") -> bool:
	var path := custom_path if custom_path != "" else save_path
	var payload := {
		"schema_version": SAVE_SCHEMA_VERSION,
		"world_seed": world_seed,
		"player": player_data,
		"environment": environment_data,
		"destroyed_objects": destroyed_objects,
		"built_objects": built_objects,
		"progress": progress_data,
	}
	var json_text := JSON.stringify(payload, "  ")
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_error("SaveSystem: Cannot open %s for writing." % path)
		return false
	f.store_string(json_text)
	f.close()
	return true


func load_world(custom_path: String = "") -> bool:
	var path := custom_path if custom_path != "" else save_path
	if not FileAccess.file_exists(path):
		return false
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return false
	var text := f.get_as_text()
	f.close()

	var parsed: Variant = JSON.parse_string(text)
	if not (parsed is Dictionary):
		push_error("SaveSystem: Corrupted JSON in %s" % path)
		return false

	var data: Dictionary = parsed
	world_seed = int(data.get("world_seed", 20261203))
	player_data = (data.get("player", {}) as Dictionary).duplicate(true)
	environment_data = (data.get("environment", {}) as Dictionary).duplicate(true)
	destroyed_objects = (data.get("destroyed_objects", {}) as Dictionary).duplicate(true)
	built_objects = (data.get("built_objects", {}) as Dictionary).duplicate(true)
	progress_data = (data.get("progress", {}) as Dictionary).duplicate(true)
	return true


static func array_to_vec3(arr: Variant, fallback: Vector3 = Vector3.ZERO) -> Vector3:
	if arr is Array and (arr as Array).size() >= 3:
		var a: Array = arr
		return Vector3(float(a[0]), float(a[1]), float(a[2]))
	return fallback
