class_name WorldRegistry
extends RefCounted

signal registry_changed

const WORLDS_DIR := "user://worlds"
const INDEX_PATH := "user://worlds/index.json"
const LEGACY_SAVE_PATH := "user://open_world_save.json"
const SCHEMA_VERSION := 1

var worlds_dir: String = WORLDS_DIR
var index_path: String = INDEX_PATH
var selected_world_id: String = ""
var _worlds: Array[Dictionary] = []


func _init(p_worlds_dir: String = WORLDS_DIR, p_index_path: String = INDEX_PATH) -> void:
	worlds_dir = p_worlds_dir
	index_path = p_index_path


func load_registry(migrate_legacy: bool = true) -> void:
	_ensure_worlds_dir()
	_worlds.clear()
	selected_world_id = ""

	if FileAccess.file_exists(index_path):
		var f := FileAccess.open(index_path, FileAccess.READ)
		if f != null:
			var parsed: Variant = JSON.parse_string(f.get_as_text())
			f.close()
			if parsed is Dictionary:
				var data: Dictionary = parsed as Dictionary
				selected_world_id = String(data.get("selected_world_id", ""))
				var raw_list: Variant = data.get("worlds", [])
				if raw_list is Array:
					for item_v in (raw_list as Array):
						if item_v is Dictionary:
							var entry: Dictionary = (item_v as Dictionary).duplicate(true)
							var sp: String = String(entry.get("save_path", ""))
							if sp != "" and FileAccess.file_exists(sp):
								_worlds.append(entry)

	# Auto-migrate legacy single-world save (never lose existing player progress!)
	if migrate_legacy and _worlds.is_empty() and FileAccess.file_exists(LEGACY_SAVE_PATH):
		_migrate_legacy_save()

	_sort_worlds_desc()
	if selected_world_id == "" or get_world(selected_world_id).is_empty():
		selected_world_id = String(_worlds[0].get("id", "")) if not _worlds.is_empty() else ""
	save_registry()


func _migrate_legacy_save() -> void:
	var ss := SaveSystem.new()
	if not ss.load_world(LEGACY_SAVE_PATH):
		return
	var wid := _generate_unique_id("my_survival_world")
	var target_path := "%s/%s.json" % [worlds_dir, wid]
	ss.save_world(target_path)
	var now_unix := int(Time.get_unix_time_from_system())
	var entry := {
		"id": wid,
		"name": "My Survival World",
		"seed": ss.world_seed,
		"hero_id": String(ss.player_data.get("hero_id", "Knight")),
		"camera_mode": String(ss.player_data.get("camera_mode", "FPP")),
		"save_path": target_path,
		"created_at": now_unix,
		"last_played": now_unix,
		"day_count": int(ss.progress_data.get("days_survived", 1)),
		"structures_built": int(ss.progress_data.get("structures_built", 0)),
		"biomes_count": (ss.progress_data.get("biomes_discovered", []) as Array).size() if ss.progress_data.get("biomes_discovered", []) is Array else 0,
	}
	_worlds.append(entry)
	selected_world_id = wid


func _ensure_worlds_dir() -> void:
	var abs_dir := ProjectSettings.globalize_path(worlds_dir)
	DirAccess.make_dir_recursive_absolute(abs_dir)


func _sort_worlds_desc() -> void:
	_worlds.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("last_played", 0)) > int(b.get("last_played", 0))
	)


func save_registry() -> bool:
	_ensure_worlds_dir()
	var payload := {
		"schema_version": SCHEMA_VERSION,
		"selected_world_id": selected_world_id,
		"worlds": _worlds,
	}
	var f := FileAccess.open(index_path, FileAccess.WRITE)
	if f == null:
		push_error("WorldRegistry: Cannot write " + index_path)
		return false
	f.store_string(JSON.stringify(payload, "  "))
	f.close()
	return true


func list_worlds() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for w in _worlds:
		out.append(w.duplicate(true))
	return out


func get_world_count() -> int:
	return _worlds.size()


func has_worlds() -> bool:
	return not _worlds.is_empty()


func get_world(world_id: String) -> Dictionary:
	for w in _worlds:
		if String(w.get("id", "")) == world_id:
			return w.duplicate(true)
	return {}


func get_selected_world() -> Dictionary:
	if selected_world_id != "":
		var found := get_world(selected_world_id)
		if not found.is_empty():
			return found
	if not _worlds.is_empty():
		selected_world_id = String(_worlds[0].get("id", ""))
		return _worlds[0].duplicate(true)
	return {}


func select_world(world_id: String) -> bool:
	if get_world(world_id).is_empty():
		return false
	selected_world_id = world_id
	save_registry()
	registry_changed.emit()
	return true


func create_world(world_name: String, world_seed: int, hero_id: String = "Assassin", camera_mode: String = "TPP") -> Dictionary:
	_ensure_worlds_dir()
	var clean_name := world_name.strip_edges()
	if clean_name == "":
		clean_name = "Bonefall Realm %d" % (_worlds.size() + 1)
	var final_seed := world_seed
	if final_seed == 0:
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		final_seed = rng.randi_range(100000, 99999999)

	var wid := _generate_unique_id(clean_name)
	var save_path := "%s/%s.json" % [worlds_dir, wid]

	var ss := SaveSystem.new()
	ss.reset_new_world(final_seed)
	ss.player_data["hero_id"] = hero_id if hero_id != "" else "Assassin"
	ss.player_data["camera_mode"] = "FPP" if camera_mode.to_upper() == "FPP" else "TPP"
	# Mark initial spawn as requiring ground placement on first load
	ss.player_data["needs_surface_spawn"] = true
	if not ss.save_world(save_path):
		return {}

	var now_unix := int(Time.get_unix_time_from_system())
	var entry := {
		"id": wid,
		"name": clean_name,
		"seed": final_seed,
		"hero_id": String(ss.player_data["hero_id"]),
		"camera_mode": String(ss.player_data["camera_mode"]),
		"save_path": save_path,
		"created_at": now_unix,
		"last_played": now_unix,
		"day_count": 1,
		"structures_built": 0,
		"biomes_count": 0,
	}
	_worlds.insert(0, entry)
	selected_world_id = wid
	save_registry()
	registry_changed.emit()
	return entry.duplicate(true)


func update_world_metadata(world_id: String, save_sys: SaveSystem, day_count_override: int = -1) -> void:
	for i in _worlds.size():
		var w: Dictionary = _worlds[i]
		if String(w.get("id", "")) == world_id:
			w["last_played"] = int(Time.get_unix_time_from_system())
			if save_sys != null:
				w["seed"] = save_sys.world_seed
				w["hero_id"] = String(save_sys.player_data.get("hero_id", w.get("hero_id", "Knight")))
				w["camera_mode"] = String(save_sys.player_data.get("camera_mode", w.get("camera_mode", "FPP")))
				w["structures_built"] = int(save_sys.progress_data.get("structures_built", 0))
				var biomes_v: Variant = save_sys.progress_data.get("biomes_discovered", [])
				w["biomes_count"] = (biomes_v as Array).size() if biomes_v is Array else 0
				if day_count_override > 0:
					w["day_count"] = day_count_override
				else:
					w["day_count"] = int(save_sys.progress_data.get("days_survived", w.get("day_count", 1)))
			_worlds[i] = w
			_sort_worlds_desc()
			selected_world_id = world_id
			save_registry()
			registry_changed.emit()
			return


func delete_world(world_id: String) -> bool:
	var idx := -1
	var save_path := ""
	for i in _worlds.size():
		if String(_worlds[i].get("id", "")) == world_id:
			idx = i
			save_path = String(_worlds[i].get("save_path", ""))
			break
	if idx == -1:
		return false

	_worlds.remove_at(idx)
	if save_path != "" and FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))

	if selected_world_id == world_id:
		selected_world_id = String(_worlds[0].get("id", "")) if not _worlds.is_empty() else ""

	save_registry()
	registry_changed.emit()
	return true


func _generate_unique_id(base_name: String) -> String:
	var slug := ""
	var lower := base_name.to_lower()
	for i in lower.length():
		var ch := lower[i]
		if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9"):
			slug += ch
		elif ch == " " or ch == "-" or ch == "_":
			if slug != "" and not slug.ends_with("_"):
				slug += "_"
	if slug == "":
		slug = "world"
	slug = slug.left(24)
	var candidate := "%s_%d" % [slug, int(Time.get_unix_time_from_system())]
	var suffix := 1
	while not get_world(candidate).is_empty() or FileAccess.file_exists("%s/%s.json" % [worlds_dir, candidate]):
		candidate = "%s_%d_%d" % [slug, int(Time.get_unix_time_from_system()), suffix]
		suffix += 1
	return candidate


static func format_timestamp(unix_time: int) -> String:
	if unix_time <= 0:
		return "Never"
	var dt := Time.get_datetime_dict_from_unix_time(unix_time)
	return "%04d-%02d-%02d %02d:%02d" % [
		int(dt.get("year", 2026)),
		int(dt.get("month", 1)),
		int(dt.get("day", 1)),
		int(dt.get("hour", 0)),
		int(dt.get("minute", 0)),
	]
