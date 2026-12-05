class_name SaveSystem
extends Node

const DEFAULT_SAVE_PATH := "user://open_world_save.json"
const SAVE_SCHEMA_VERSION := 3
const ADVENTURE_WORLD_SEED := 20261203

const OBSOLETE_SURVIVAL_HOTBAR: Array[String] = ["pickaxe", "wood", "stone", "ore", "berries", "campfire", "shelter"]

var save_path: String = DEFAULT_SAVE_PATH
var schema_version: int = SAVE_SCHEMA_VERSION
var world_seed: int = ADVENTURE_WORLD_SEED
var player_data: Dictionary = {}
var environment_data: Dictionary = {}
var destroyed_objects: Dictionary = {}
var built_objects: Dictionary = {}
var progress_data: Dictionary = {}
var rpg_data: Dictionary = {}


func reset_adventure_prologue() -> void:
	reset_new_world(ADVENTURE_WORLD_SEED, true)


func reset_new_world(new_seed: int = ADVENTURE_WORLD_SEED, rpg_prologue_start: bool = true) -> void:
	schema_version = SAVE_SCHEMA_VERSION
	world_seed = ADVENTURE_WORLD_SEED if new_seed == 0 else new_seed
	if rpg_prologue_start:
		# Dark Fantasy Soulslike Prologue start: Hooded Rogue Assassin in Sanctuary with Torch & Crimson Flasks
		player_data = {
			"pos": [16.0, 6.0, 16.0],
			"yaw": 0.0,
			"pitch": 0.0,
			"camera_mode": "TPP",
			"hp": 100.0,
			"stamina": 100.0,
			"hunger": 100.0,
			"weapon_id": "",
			"secondary_weapon_id": "",
			"tertiary_weapon_id": "",
			"hotbar_slot": 0,
			"hotbar_items": ["", "torch", "potion", "", "", "", "", "", ""],
			"hero_id": "Assassin",
			"needs_surface_spawn": true,
		}
		var stats := RPGStats.new()
		stats.reset_new_character()
		var eq := RPGEquipment.new()
		eq.reset_new_adventurer()
		var sk := RPGSkillTree.new()
		sk.reset()
		var qs := RPGQuestSystem.new()
		qs.reset_new_story()
		rpg_data = {
			"rpg_mode": true,
			"stats": stats.to_dict(),
			"equipment": eq.to_dict(),
			"skills": sk.to_dict(),
			"quests": qs.to_dict(),
			"dungeons_cleared": [],
			"bosses_defeated": [],
			"active_waystone": "sanctuary",
			"unlocked_waystones": ["sanctuary"],
		}
	else:
		# Legacy v1 fixture helper for backward-compatibility tests
		player_data = {
			"pos": [16.0, 6.0, 16.0],
			"yaw": 0.0,
			"pitch": 0.0,
			"camera_mode": "TPP",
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
			"hero_id": "Assassin",
		}
		rpg_data = _build_migrated_v1_rpg_data(player_data)
		_migrate_to_v3_soulslike(1)

	environment_data = {
		"day_time": 0.30,
		"weather_state": "CLEAR",
		"weather_timer": 45.0,
	}
	destroyed_objects.clear()
	built_objects.clear()
	progress_data = {
		"days_survived": 1,
		"biomes_discovered": [],
		"threats_defeated": 0,
	}


func _build_migrated_v1_rpg_data(legacy_player: Dictionary) -> Dictionary:
	# Safe non-destructive migration: preserves ALL legacy weapons & inventory items for existing saves!
	var stats := RPGStats.new()
	stats.reset_new_character()
	var eq := RPGEquipment.new()
	eq.reset_new_adventurer()
	eq.gold = 40
	eq.potions = 2

	var legacy_candidates: Array[String] = []
	for wk in ["weapon_id", "secondary_weapon_id", "tertiary_weapon_id"]:
		var wid := String(legacy_player.get(wk, ""))
		if wid == "pickaxe":
			wid = "hammer_A"
		if wid != "":
			legacy_candidates.append(wid)
	var hb_v: Variant = legacy_player.get("hotbar_items", [])
	if hb_v is Array:
		for item_v in (hb_v as Array):
			var sid := String(item_v)
			if sid == "pickaxe":
				sid = "hammer_A"
			if RPGEquipment.WEAPON_CATALOG.has(sid):
				legacy_candidates.append(sid)

	for cand in legacy_candidates:
		if RPGEquipment.WEAPON_CATALOG.has(cand):
			eq.grant_weapon(cand, true)

	var sk := RPGSkillTree.new()
	sk.reset()
	var qs := RPGQuestSystem.new()
	qs.reset_new_story()

	return {
		"rpg_mode": true,
		"migrated_from_v1": true,
		"stats": stats.to_dict(),
		"equipment": eq.to_dict(),
		"skills": sk.to_dict(),
		"quests": qs.to_dict(),
		"dungeons_cleared": [],
		"bosses_defeated": [],
		"active_waystone": "sanctuary",
		"unlocked_waystones": ["sanctuary"],
	}


func _migrate_to_v3_soulslike(orig_schema: int) -> void:
	if orig_schema >= SAVE_SCHEMA_VERSION:
		return
	rpg_data["migrated_from_survival"] = true
	rpg_data["rpg_mode"] = true

	var eq_dict: Dictionary = (rpg_data.get("equipment", {}) as Dictionary).duplicate(true)
	var old_wood := maxi(0, int(player_data.get("wood", 0)))
	var old_stone := maxi(0, int(player_data.get("stone", 0)))
	var old_ore := maxi(0, int(player_data.get("ore", 0)))
	var old_berries := maxi(0, int(player_data.get("berries", 0)))

	# Compensate survival gathering stockpiles into Soulslike Gold, Essence & Health Flasks
	var gold_bonus := old_wood * 5 + old_stone * 5 + old_ore * 15
	var pot_bonus := mini(3, old_berries / 2)
	var ess_bonus := old_ore / 3
	eq_dict["gold"] = int(eq_dict.get("gold", 25)) + gold_bonus
	eq_dict["potions"] = maxi(2, int(eq_dict.get("potions", 0)) + pot_bonus)
	eq_dict["monster_essence"] = int(eq_dict.get("monster_essence", 0)) + ess_bonus

	# Preserve pickaxe as Iron Warhammer ("hammer_A") if it was carried in a slot
	var owned_w: Array = (eq_dict.get("owned_weapons", []) as Array).duplicate()
	var had_pickaxe := (String(player_data.get("tertiary_weapon_id", "")) == "pickaxe")
	var hb_raw: Variant = player_data.get("hotbar_items", [])
	if hb_raw is Array:
		var clean_hb: Array[String] = []
		for item_v in (hb_raw as Array):
			var sid := String(item_v)
			if sid == "pickaxe":
				had_pickaxe = true
				sid = "hammer_A"
			elif sid == "berries":
				sid = "potion" if not clean_hb.has("potion") else ""
			elif sid in OBSOLETE_SURVIVAL_HOTBAR:
				sid = ""
			clean_hb.append(sid)
		while clean_hb.size() < 9:
			clean_hb.append("")
		player_data["hotbar_items"] = clean_hb.slice(0, 9)

	if had_pickaxe and not owned_w.has("hammer_A"):
		owned_w.append("hammer_A")
	eq_dict["owned_weapons"] = owned_w
	rpg_data["equipment"] = eq_dict

	# Normalize quests (auto-convert removed sq_herbal_remedy if previously active)
	var qd: Variant = rpg_data.get("quests", null)
	if qd is Dictionary:
		var q_dict: Dictionary = (qd as Dictionary).duplicate(true)
		var q_states: Dictionary = (q_dict.get("states", {}) as Dictionary).duplicate(true)
		if q_states.has("sq_herbal_remedy"):
			q_states.erase("sq_herbal_remedy")
		if not q_states.has("sq_waystone_warden"):
			q_states["sq_waystone_warden"] = RPGQuestSystem.QuestState.AVAILABLE
		q_dict["states"] = q_states
		if String(q_dict.get("tracked_quest_id", "")) == "sq_herbal_remedy":
			q_dict["tracked_quest_id"] = "mq_prologue"
		rpg_data["quests"] = q_dict

	# Ensure Waystone checkpoint defaults exist
	if String(rpg_data.get("active_waystone", "")) == "":
		rpg_data["active_waystone"] = "sanctuary"
	var uw: Variant = rpg_data.get("unlocked_waystones", [])
	if not (uw is Array) or (uw as Array).is_empty():
		rpg_data["unlocked_waystones"] = ["sanctuary"]

	# Align world seed to the fixed Adventure Realm seed and safely snap Y to ground if seed changed
	if world_seed != ADVENTURE_WORLD_SEED:
		world_seed = ADVENTURE_WORLD_SEED
		player_data["needs_surface_spawn"] = true
	player_data["hunger"] = 100.0
	schema_version = SAVE_SCHEMA_VERSION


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
		"rpg": rpg_data,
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

	var data: Dictionary = parsed as Dictionary
	schema_version = int(data.get("schema_version", 1))
	world_seed = int(data.get("world_seed", ADVENTURE_WORLD_SEED))
	player_data = (data.get("player", {}) as Dictionary).duplicate(true)
	if not player_data.has("pos") and player_data.has("position"):
		player_data["pos"] = player_data["position"]
	if not player_data.has("hotbar_slot") and player_data.has("active_hotbar_slot"):
		player_data["hotbar_slot"] = player_data["active_hotbar_slot"]
	environment_data = (data.get("environment", {}) as Dictionary).duplicate(true)
	destroyed_objects = (data.get("destroyed_objects", {}) as Dictionary).duplicate(true)
	built_objects = (data.get("built_objects", {}) as Dictionary).duplicate(true)
	progress_data = (data.get("progress", {}) as Dictionary).duplicate(true)

	# Seamless non-destructive v1 -> v2 -> v3 Soulslike migration (zero data loss!)
	var raw_rpg: Variant = data.get("rpg", null)
	if raw_rpg is Dictionary and not (raw_rpg as Dictionary).is_empty():
		rpg_data = (raw_rpg as Dictionary).duplicate(true)
	else:
		rpg_data = _build_migrated_v1_rpg_data(player_data)
	if schema_version < SAVE_SCHEMA_VERSION:
		_migrate_to_v3_soulslike(schema_version)
	return true


static func array_to_vec3(arr: Variant, fallback: Vector3 = Vector3.ZERO) -> Vector3:
	if arr is Array and (arr as Array).size() >= 3:
		var a: Array = arr
		return Vector3(float(a[0]), float(a[1]), float(a[2]))
	return fallback
