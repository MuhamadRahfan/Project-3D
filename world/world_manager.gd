class_name WorldManager
extends Node3D

signal biome_changed(biome_name: String)
signal toast_message(msg: String)
signal world_saved(ok: bool)
signal npc_interaction_requested(npc_id: String)
signal quest_tracker_updated(info: Dictionary)
signal boss_hp_changed(boss_name: String, cur_hp: float, max_hp: float, phase: int, visible_bar: bool)

const MAX_SURVIVAL_ENEMIES := 6
const SANCTUARY_CENTER := Vector2(16.0, 16.0)
const SANCTUARY_SAFE_RADIUS := 20.0

const WAYSTONE_CATALOG: Dictionary = {
	"sanctuary": {"id": "sanctuary", "name": "Sanctuary Hearth", "xz": Vector2(16.0, 10.5)},
	"crypt_outpost": {"id": "crypt_outpost", "name": "Crypt Outpost", "xz": Vector2(40.0, -18.0)},
	"blighted_gate": {"id": "blighted_gate", "name": "Blighted Gate", "xz": Vector2(-38.0, -34.0)},
	"highland_keep": {"id": "highland_keep", "name": "Highland Watch", "xz": Vector2(56.0, 44.0)},
}

var terrain_config: TerrainConfig = null
var performance_manager: PerformanceManager = null
var save_system: SaveSystem = null
var biome_manager: BiomeManager = null
var vegetation_manager: VegetationManager = null
var chunk_manager: ChunkManager = null
var environment_manager: EnvironmentManager = null
var vfx_manager: VFXManager = null
var player: PlayerController = null
var quest_system: RPGQuestSystem = null
var dungeon_manager: DungeonManager = null

var active_world_id: String = ""
var active_world_name: String = "Bonefall Realm"
var active_waystone_id: String = "sanctuary"
var unlocked_waystones: Array[String] = ["sanctuary"]

var _sanctuary_root: Node3D = null
var _waystones_root: Node3D = null
var _waystone_nodes: Dictionary = {} # wid -> {"node": Node3D, "pos": Vector3, "label": Label3D, "mat": StandardMaterial3D}
var _npcs: Array[RPGNPC] = []
var _current_biome_id: int = -1
var _enemy_pool: Array[SurvivalEnemy] = []
var _threat_spawn_timer: float = 4.0
var _forage_cd: float = 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_build_subsystems()


func _build_subsystems() -> void:
	terrain_config = TerrainConfig.new()

	performance_manager = PerformanceManager.new()
	performance_manager.name = "PerformanceManager"
	add_child(performance_manager)

	save_system = SaveSystem.new()
	save_system.name = "SaveSystem"
	add_child(save_system)

	biome_manager = BiomeManager.new(terrain_config)

	vegetation_manager = VegetationManager.new()
	vegetation_manager.name = "VegetationManager"
	add_child(vegetation_manager)

	chunk_manager = ChunkManager.new()
	chunk_manager.name = "ChunkManager"
	add_child(chunk_manager)
	chunk_manager.setup(terrain_config, biome_manager, vegetation_manager, performance_manager, save_system)

	var env_sc := load("res://scenes/environment/WorldEnvironmentRig.tscn") as PackedScene
	environment_manager = env_sc.instantiate() as EnvironmentManager if env_sc != null else EnvironmentManager.new()
	environment_manager.name = "EnvironmentManager"
	add_child(environment_manager)

	vfx_manager = VFXManager.new()
	vfx_manager.name = "VFXManager"
	add_child(vfx_manager)

	quest_system = RPGQuestSystem.new()
	quest_system.reset_new_story()
	quest_system.quests_updated.connect(_on_quests_updated)
	quest_system.quest_started.connect(func(_qid: String, qtitle: String):
		toast_message.emit("NEW QUEST: " + qtitle)
	)
	quest_system.quest_completed.connect(func(_qid: String, qtitle: String, r_txt: String):
		toast_message.emit("QUEST COMPLETE: %s (%s)" % [qtitle, r_txt])
		AudioManager.play_sfx("upgrade", -2.0, 0.05)
	)
	quest_system.reward_granted.connect(func(reward: Dictionary):
		if player != null:
			player.grant_rpg_reward(reward)
	)

	dungeon_manager = DungeonManager.new()
	dungeon_manager.name = "DungeonManager"
	add_child(dungeon_manager)
	dungeon_manager.dungeon_entered.connect(func(dname: String):
		toast_message.emit("Entered Dungeon: " + dname)
	)
	dungeon_manager.dungeon_exited.connect(func(_rpos: Vector3):
		toast_message.emit("Returned to Bonefall Grove Overworld")
		boss_hp_changed.emit("", 0.0, 1.0, 1, false)
	)
	dungeon_manager.dungeon_cleared.connect(func(_did: String, boss_id: String):
		if quest_system != null and boss_id != "":
			quest_system.on_boss_defeated(boss_id)
		toast_message.emit("DUNGEON CLEARED! Use the Green Portal to return.")
	)
	dungeon_manager.boss_hp_changed.connect(func(bn: String, ch: float, mh: float, ph: int, vis: bool):
		boss_hp_changed.emit(bn, ch, mh, ph, vis)
	)

	var player_sc := load("res://scenes/player/SurvivalPlayer.tscn") as PackedScene
	player = player_sc.instantiate() as PlayerController if player_sc != null else PlayerController.new()
	player.name = "SurvivalPlayer"
	add_child(player)

	for i in MAX_SURVIVAL_ENEMIES:
		var e := SurvivalEnemy.new()
		add_child(e)
		e.defeated.connect(_on_enemy_defeated)
		_enemy_pool.append(e)

	_sanctuary_root = Node3D.new()
	_sanctuary_root.name = "SanctuaryHub"
	add_child(_sanctuary_root)

	_waystones_root = Node3D.new()
	_waystones_root.name = "WaystoneNetwork"
	add_child(_waystones_root)

	performance_manager.preset_changed.connect(_on_preset_changed)
	_apply_performance_to_all()


func start_new_world(world_seed: int) -> void:
	save_system.reset_new_world(world_seed, true)
	_initialize_from_save_system(true)


func load_or_start_world(default_seed: int = 20261203) -> bool:
	if save_system.has_save() and save_system.load_world():
		_initialize_from_save_system(false)
		toast_message.emit("Loaded World (Seed %d)" % save_system.world_seed)
		return true
	start_new_world(default_seed)
	toast_message.emit("Welcome to Bonefall Grove! Speak with Elder Rowan ahead.")
	return false


func load_registered_world(world_entry: Dictionary, game_settings: GameSettings = null) -> bool:
	if world_entry.is_empty():
		return false
	active_world_id = String(world_entry.get("id", ""))
	active_world_name = String(world_entry.get("name", "Bonefall Realm"))
	var target_path := String(world_entry.get("save_path", SaveSystem.DEFAULT_SAVE_PATH))
	save_system.save_path = target_path

	if game_settings != null and performance_manager != null:
		performance_manager.apply_game_settings(game_settings)

	var loaded := save_system.load_world(target_path)
	if not loaded:
		var fallback_seed := int(world_entry.get("seed", 20261203))
		save_system.reset_new_world(fallback_seed, true)
		save_system.player_data["hero_id"] = String(world_entry.get("hero_id", "Assassin"))
		save_system.player_data["camera_mode"] = String(world_entry.get("camera_mode", "TPP"))
		_initialize_from_save_system(true)
		save_current_world()
		toast_message.emit("Welcome to %s! Speak to Elder Rowan to begin." % active_world_name)
		return true

	var needs_surface := bool(save_system.player_data.get("needs_surface_spawn", false))
	if needs_surface:
		save_system.player_data.erase("needs_surface_spawn")
	_initialize_from_save_system(needs_surface)
	if needs_surface:
		save_current_world()
	toast_message.emit("Loaded: %s (Seed %d)" % [active_world_name, save_system.world_seed])
	return true


func save_current_world() -> bool:
	if dungeon_manager != null and dungeon_manager.is_in_dungeon:
		# Save safe overworld position if player saves inside dungeon
		dungeon_manager.exit_dungeon(player)
	if player != null:
		save_system.player_data = player.serialize_state()
		var rpg_blob := player.serialize_rpg_state()
		rpg_blob["quests"] = quest_system.to_dict() if quest_system != null else {}
		rpg_blob["dungeons_cleared"] = dungeon_manager.cleared_dungeons.duplicate() if dungeon_manager != null else []
		rpg_blob["bosses_defeated"] = dungeon_manager.bosses_defeated.duplicate() if dungeon_manager != null else []
		rpg_blob["active_waystone"] = active_waystone_id
		rpg_blob["unlocked_waystones"] = unlocked_waystones.duplicate()
		save_system.rpg_data = rpg_blob
	if environment_manager != null:
		save_system.environment_data = environment_manager.serialize_state()
		save_system.progress_data["days_survived"] = environment_manager.day_count
	var ok := save_system.save_world()
	if ok and active_world_id != "":
		var sess := get_node_or_null("/root/GameSession")
		if sess != null and sess.world_registry != null:
			var dc := environment_manager.day_count if environment_manager != null else 1
			(sess.world_registry as WorldRegistry).update_world_metadata(active_world_id, save_system, dc)
	world_saved.emit(ok)
	toast_message.emit("Adventure Saved!" if ok else "Save Failed!")
	return ok


func _initialize_from_save_system(place_on_surface: bool) -> void:
	chunk_manager.unload_all_chunks()
	for e in _enemy_pool:
		e.deactivate()

	biome_manager.configure_seed(save_system.world_seed)
	environment_manager.load_state(save_system.environment_data)

	var pdata: Dictionary = save_system.player_data.duplicate(true)
	var spawn_pos := SaveSystem.array_to_vec3(pdata.get("pos", [16.0, 6.0, 16.0]), Vector3(16.0, 6.0, 16.0))
	if place_on_surface:
		var gh := sample_ground_height(spawn_pos.x, spawn_pos.z)
		spawn_pos.y = maxf(gh, terrain_config.sea_level + 0.5) + 1.4
		pdata["pos"] = [spawn_pos.x, spawn_pos.y, spawn_pos.z]

	# Load RPG progression (v2 native or v1 migrated safely!)
	if player != null:
		player.load_rpg_data(save_system.rpg_data)
	if quest_system != null:
		var qd: Variant = save_system.rpg_data.get("quests", null)
		if qd is Dictionary and not (qd as Dictionary).is_empty():
			quest_system.from_dict(qd as Dictionary)
		else:
			quest_system.reset_new_story()
	if dungeon_manager != null:
		dungeon_manager.setup(self)
		var dc_v: Variant = save_system.rpg_data.get("dungeons_cleared", [])
		dungeon_manager.cleared_dungeons.clear()
		if dc_v is Array:
			for x in (dc_v as Array):
				dungeon_manager.cleared_dungeons.append(String(x))
		var bd_v: Variant = save_system.rpg_data.get("bosses_defeated", [])
		dungeon_manager.bosses_defeated.clear()
		if bd_v is Array:
			for x in (bd_v as Array):
				dungeon_manager.bosses_defeated.append(String(x))

	var aw := String(save_system.rpg_data.get("active_waystone", "sanctuary"))
	active_waystone_id = aw if WAYSTONE_CATALOG.has(aw) else "sanctuary"
	unlocked_waystones.clear()
	var uw_v: Variant = save_system.rpg_data.get("unlocked_waystones", ["sanctuary"])
	if uw_v is Array:
		for x in (uw_v as Array):
			var ws := String(x)
			if WAYSTONE_CATALOG.has(ws) and not unlocked_waystones.has(ws):
				unlocked_waystones.append(ws)
	if not unlocked_waystones.has("sanctuary"):
		unlocked_waystones.insert(0, "sanctuary")

	chunk_manager.ensure_immediate_area(spawn_pos, 0)
	player.setup_player(self, pdata)
	_build_sanctuary_hub()
	_build_waystone_network()
	_current_biome_id = -1
	_apply_performance_to_all()
	_on_quests_updated()


func _build_sanctuary_hub() -> void:
	if _sanctuary_root == null:
		return
	for ch in _sanctuary_root.get_children():
		ch.queue_free()
	_npcs.clear()

	# Place 3 RPG NPCs cleanly on terrain near Sanctuary spawn (16, 16)! (Sanctuary Waystone is built in _build_waystone_network)

	var npc_specs: Array[Dictionary] = [
		{
			"id": "elder_rowan",
			"name": "Elder Rowan",
			"role": "Story & Main Quests",
			"xz": Vector2(16.0, 12.2),
			"model": "res://assets/heroes/Mage.glb",
			"anim": "res://assets/anim_generated/Mage.res",
			"weapon": "res://assets/weapons/staff_A.gltf",
			"accent": Color(1.0, 0.86, 0.34),
		},
		{
			"id": "blacksmith_garrick",
			"name": "Blacksmith Garrick",
			"role": "Forge & Upgrades",
			"xz": Vector2(21.2, 14.0),
			"model": "res://assets/heroes/Barbarian.glb",
			"anim": "res://assets/anim_generated/Barbarian.res",
			"weapon": "res://assets/weapons/hammer_A.gltf",
			"accent": Color(0.98, 0.54, 0.24),
		},
		{
			"id": "scout_lyra",
			"name": "Scout Lyra",
			"role": "Side Quests & Dungeons",
			"xz": Vector2(11.0, 13.8),
			"model": "res://assets/heroes/Ranger.glb",
			"anim": "res://assets/anim_generated/Ranger.res",
			"weapon": "res://assets/weapons/bow_A_withString.gltf",
			"accent": Color(0.36, 0.88, 0.64),
		},
	]

	for spec in npc_specs:
		var npc := RPGNPC.new()
		var xz: Vector2 = spec["xz"] as Vector2
		var ny := maxf(sample_ground_height(xz.x, xz.y), terrain_config.sea_level + 0.5)
		npc.position = Vector3(xz.x, ny, xz.y)
		npc.rotation.y = atan2(16.0 - xz.x, 18.0 - xz.y)
		npc.setup_npc(
			String(spec["id"]),
			String(spec["name"]),
			String(spec["role"]),
			String(spec["model"]),
			String(spec["anim"]),
			String(spec["weapon"]),
			spec["accent"] as Color
		)
		_sanctuary_root.add_child(npc)
		_npcs.append(npc)

	_refresh_npc_markers()


func _build_waystone_network() -> void:
	if _waystones_root == null:
		return
	for ch in _waystones_root.get_children():
		ch.queue_free()
	_waystone_nodes.clear()

	for wid_v in WAYSTONE_CATALOG.keys():
		var wid := String(wid_v)
		var cfg: Dictionary = WAYSTONE_CATALOG[wid] as Dictionary
		var xz: Vector2 = cfg["xz"] as Vector2
		var wy := maxf(sample_ground_height(xz.x, xz.y), terrain_config.sea_level + 0.5)
		var shrine := _build_waystone_shrine(wid, String(cfg["name"]))
		shrine.position = Vector3(xz.x, wy, xz.y)
		_waystones_root.add_child(shrine)


func _build_waystone_shrine(wid: String, wname: String) -> Node3D:
	var root := Node3D.new()
	var base := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 1.1
	bm.bottom_radius = 1.35
	bm.height = 0.45
	bm.radial_segments = 8
	base.mesh = bm
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.28, 0.30, 0.34)
	smat.roughness = 0.88
	base.material_override = smat
	base.position = Vector3(0.0, 0.22, 0.0)
	root.add_child(base)

	var crystal := MeshInstance3D.new()
	var cm := PrismMesh.new()
	cm.size = Vector3(0.75, 1.9, 0.75)
	crystal.mesh = cm
	var cmat := StandardMaterial3D.new()
	cmat.emission_enabled = true
	cmat.emission_energy_multiplier = 2.0
	crystal.material_override = cmat
	crystal.position = Vector3(0.0, 1.45, 0.0)
	root.add_child(crystal)

	var light := OmniLight3D.new()
	light.light_color = Color(0.98, 0.78, 0.34) if wid == active_waystone_id else Color(0.32, 0.94, 0.74)
	light.light_energy = 1.4
	light.omni_range = 14.0
	light.shadow_enabled = false
	light.position = Vector3(0.0, 2.2, 0.0)
	root.add_child(light)

	var lbl := Label3D.new()
	lbl.font_size = 26
	lbl.pixel_size = 0.008
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.outline_modulate = Color(0.04, 0.04, 0.05, 0.94)
	lbl.outline_size = 8
	lbl.position = Vector3(0.0, 2.75, 0.0)
	root.add_child(lbl)

	_waystone_nodes[wid] = {
		"node": root,
		"name": wname,
		"mat": cmat,
		"light": light,
		"label": lbl,
	}
	_refresh_waystone_visuals()
	return root


func _refresh_waystone_visuals() -> void:
	for wid_v in _waystone_nodes.keys():
		var wid := String(wid_v)
		var info: Dictionary = _waystone_nodes[wid] as Dictionary
		var is_active := (wid == active_waystone_id)
		var is_unlocked := unlocked_waystones.has(wid)
		var cmat := info["mat"] as StandardMaterial3D
		var light := info["light"] as OmniLight3D
		var lbl := info["label"] as Label3D
		var wname := String(info["name"])
		if cmat != null:
			if is_active:
				cmat.albedo_color = Color(1.0, 0.84, 0.32)
				cmat.emission = Color(1.0, 0.72, 0.20)
			elif is_unlocked:
				cmat.albedo_color = Color(0.32, 0.94, 0.74)
				cmat.emission = Color(0.24, 0.86, 0.68)
			else:
				cmat.albedo_color = Color(0.45, 0.48, 0.54)
				cmat.emission = Color(0.24, 0.28, 0.36)
		if light != null and cmat != null:
			light.light_color = cmat.albedo_color
		if lbl != null:
			var tag := "[ACTIVE CHECKPOINT]" if is_active else ("[WAYSTONE]" if is_unlocked else "[DORMANT WAYSTONE]")
			lbl.text = "%s\n%s • [E / USE] Rest" % [tag, wname]
			lbl.modulate = Color(1.0, 0.90, 0.46) if is_active else Color(0.76, 0.94, 0.88)


func get_active_waystone_position() -> Vector3:
	var cfg: Dictionary = WAYSTONE_CATALOG.get(active_waystone_id, WAYSTONE_CATALOG["sanctuary"]) as Dictionary
	var xz: Vector2 = cfg["xz"] as Vector2
	var wy := maxf(sample_ground_height(xz.x, xz.y), terrain_config.sea_level + 0.5)
	return Vector3(xz.x, wy + 1.4, xz.y + 1.8)


func get_active_enemies() -> Array[SurvivalEnemy]:
	if dungeon_manager != null and dungeon_manager.is_in_dungeon:
		return dungeon_manager.get_dungeon_active_enemies()
	var out: Array[SurvivalEnemy] = []
	for e in _enemy_pool:
		if e != null and e.active and e.state != SurvivalEnemy.State.DYING:
			out.append(e)
	return out


func _refresh_npc_markers() -> void:
	if quest_system == null:
		return
	for npc in _npcs:
		npc.set_quest_marker(quest_system.get_npc_marker(npc.npc_id))


func _on_quests_updated() -> void:
	_refresh_npc_markers()
	if quest_system != null:
		quest_tracker_updated.emit(quest_system.get_tracked_quest_info())


func is_in_sanctuary(world_pos: Vector3) -> bool:
	if dungeon_manager != null and dungeon_manager.is_in_dungeon:
		return false
	return Vector2(world_pos.x, world_pos.z).distance_to(SANCTUARY_CENTER) <= SANCTUARY_SAFE_RADIUS


func _process(delta: float) -> void:
	if player == null:
		return

	_forage_cd = maxf(0.0, _forage_cd - delta)
	var ppos := player.global_position
	var in_dungeon := (dungeon_manager != null and dungeon_manager.is_in_dungeon)

	if not in_dungeon:
		chunk_manager.update_around_position(ppos, delta)

	var cur_biome := biome_manager.sample_biome_data(ppos.x, ppos.z)
	if in_dungeon:
		if _current_biome_id != -99:
			_current_biome_id = -99
			var dcfg: Dictionary = DungeonManager.DUNGEON_CATALOG.get(dungeon_manager.active_dungeon_id, {}) as Dictionary
			biome_changed.emit("Dungeon: " + String(dcfg.get("name", "Crypt")))
	elif int(cur_biome.biome_id) != _current_biome_id:
		_current_biome_id = int(cur_biome.biome_id)
		biome_changed.emit(cur_biome.display_name)
		if save_system.record_biome_discovered(cur_biome.display_name):
			toast_message.emit("Discovered Biome: " + cur_biome.display_name)
			if quest_system != null:
				quest_system.on_biome_discovered()

	environment_manager.update_environment(delta, ppos, cur_biome)

	var wm := environment_manager.weather_manager
	var wind_dir := wm.wind_direction if wm != null else Vector2(0.8, 0.5)
	var wind_str := wm.wind_strength if wm != null else 1.5
	var rain_f := wm.rain_intensity if wm != null else 0.0
	chunk_manager.update_shader_uniforms(
		rain_f,
		rain_f,
		environment_manager.night_factor,
		wind_dir,
		environment_manager.get_sun_direction(),
		environment_manager.get_sun_color(),
		environment_manager.get_sky_horizon_color(),
		environment_manager.get_sky_top_color(),
		ppos,
		player.water_ripple_strength
	)
	vegetation_manager.update_wind_uniforms(wind_dir, wind_str, ppos)
	if vfx_manager != null:
		vfx_manager.update_vfx(delta, ppos, cur_biome.biome_id, environment_manager.night_factor, wind_dir, wind_str)

	var near_water := (not in_dungeon) and ppos.y < (terrain_config.sea_level + 0.65)
	AudioManager.update_ambient(delta, int(cur_biome.biome_id), wind_str, environment_manager.night_factor, near_water)

	if not in_dungeon:
		_update_rpg_monster_spawns(delta, ppos, cur_biome)


func _update_rpg_monster_spawns(delta: float, ppos: Vector3, cur_biome: BiomeData) -> void:
	# Sanctuary Clearing stays peaceful; outside Sanctuary, RPG monsters roam day & night!
	if is_in_sanctuary(ppos):
		return
	_threat_spawn_timer -= delta
	if _threat_spawn_timer > 0.0:
		return
	_threat_spawn_timer = _rng.randf_range(5.5, 10.5)

	var slot: SurvivalEnemy = null
	for e in _enemy_pool:
		if not e.active:
			slot = e
			break
	if slot == null:
		return

	var ang := _rng.randf() * TAU
	var dist := _rng.randf_range(16.0, 26.0)
	var sx := ppos.x + cos(ang) * dist
	var sz := ppos.z + sin(ang) * dist
	if Vector2(sx, sz).distance_to(SANCTUARY_CENTER) < SANCTUARY_SAFE_RADIUS + 4.0:
		return
	var sy := sample_ground_height(sx, sz)
	if sy < terrain_config.sea_level + 0.3:
		return

	# Scale monster archetype & level by distance from Sanctuary and biome
	var dist_from_home := Vector2(sx, sz).distance_to(SANCTUARY_CENTER)
	var enemy_lvl := clampi(1 + int(dist_from_home / 42.0), 1, 10)
	var arch := "goblin"
	if cur_biome.biome_id == BiomeData.BiomeId.ABANDONED_AREA or cur_biome.biome_id == BiomeData.BiomeId.CAVE:
		var pool: Array[String] = ["goblin_raider", "warrior", "mage", "rogue", "goblin"]
		arch = pool[_rng.randi_range(0, pool.size() - 1)]
		enemy_lvl = maxi(enemy_lvl, 3)
	elif dist_from_home > 55.0:
		var pool2: Array[String] = ["goblin", "goblin_raider", "minion", "warrior", "rogue", "mage"]
		arch = pool2[_rng.randi_range(0, pool2.size() - 1)]
	else:
		var r := _rng.randf()
		if r < 0.45:
			arch = "goblin"
		elif r < 0.72:
			arch = "minion"
		elif r < 0.88:
			arch = "goblin_raider"
		else:
			arch = "rogue"

	slot.spawn_archetype(self, Vector3(sx, sy + 0.5, sz), arch, enemy_lvl, false)


func try_manual_attack_enemies(origin: Vector3, aim_dir: Vector3, reach: float, dmg: float, is_heavy: bool = false) -> bool:
	if dungeon_manager != null and dungeon_manager.is_in_dungeon:
		return dungeon_manager.try_attack_dungeon_enemies(origin, aim_dir, reach, dmg, is_heavy, false)
	var hit_any := false
	var flat_aim := Vector3(aim_dir.x, 0.0, aim_dir.z).normalized()
	for e in _enemy_pool:
		if not e.active or e.state == SurvivalEnemy.State.DYING:
			continue
		var diff := e.global_position - origin
		var d := diff.length()
		if d <= reach + 0.65:
			var dir_to_e := Vector3(diff.x, 0.0, diff.z).normalized() if d > 0.05 else flat_aim
			if flat_aim.dot(dir_to_e) > 0.25 or d < 1.8:
				e.take_damage(dmg, dir_to_e * (11.0 if is_heavy else 7.5))
				if vfx_manager != null:
					vfx_manager.spawn_combat_hit(e.global_position, is_heavy)
				hit_any = true
	return hit_any


func try_skill_cleave_enemies(origin: Vector3, reach: float, dmg: float) -> bool:
	if dungeon_manager != null and dungeon_manager.is_in_dungeon:
		return dungeon_manager.try_attack_dungeon_enemies(origin, Vector3.FORWARD, reach, dmg, true, true)
	var hit_any := false
	for e in _enemy_pool:
		if not e.active or e.state == SurvivalEnemy.State.DYING:
			continue
		var diff := e.global_position - origin
		if diff.length() <= reach + 0.75:
			var dir_to_e := Vector3(diff.x, 0.0, diff.z).normalized() if diff.length() > 0.05 else Vector3.FORWARD
			e.take_damage(dmg, dir_to_e * 12.5)
			if vfx_manager != null:
				vfx_manager.spawn_combat_hit(e.global_position, true)
			hit_any = true
	return hit_any


func try_harvest_world(world_pos: Vector3, reach: float, dmg: int = 1) -> Dictionary:
	if dungeon_manager != null and dungeon_manager.is_in_dungeon:
		return {}
	var res := chunk_manager.try_harvest_at(world_pos, reach, dmg)
	if not res.is_empty():
		var wpos: Vector3 = res.get("world_pos", world_pos) as Vector3
		var rk: String = String(res.get("resource_kind", "wood"))
		if rk == "wood":
			AudioManager.play_sfx("axe_chop", -3.0, 0.14)
		else:
			AudioManager.play_sfx("mining_hit", -3.5, 0.12)
		if vfx_manager != null:
			if rk == "wood":
				vfx_manager.spawn_wood_chips(wpos)
			else:
				vfx_manager.spawn_stone_sparks(wpos, rk == "ore")
		if bool(res.get("destroyed", false)):
			var coord: Vector2i = res["coord"] as Vector2i
			save_system.mark_object_destroyed(coord.x, coord.y, String(res["obj_id"]))
			if rk == "wood":
				AudioManager.play_sfx("tree_fall", -4.0, 0.10)
			AudioManager.play_sfx("pickup_chime", -5.0, 0.08)
			if vfx_manager != null:
				vfx_manager.spawn_pickup_burst(wpos)
	return res


func try_player_interact(p: PlayerController) -> String:
	# 1. Check Dungeon Portals / Exit / Treasure Chest
	if dungeon_manager != null:
		var portal_hit := dungeon_manager.find_nearby_portal(p.global_position)
		if portal_hit == "__EXIT__":
			dungeon_manager.exit_dungeon(p)
			return ""
		elif portal_hit == "__CHEST__":
			return dungeon_manager.open_dungeon_chest(p)
		elif portal_hit != "":
			dungeon_manager.enter_dungeon(portal_hit, p)
			return ""

	# 2. Check Sanctuary NPCs (Story, Forge, Side Quests)
	var nearest_npc: RPGNPC = null
	var best_d := 4.4
	for npc in _npcs:
		var d := p.global_position.distance_to(npc.global_position)
		if d < best_d:
			best_d = d
			nearest_npc = npc
	if nearest_npc != null:
		npc_interaction_requested.emit(nearest_npc.npc_id)
		return ""

	# 3. Waystone Checkpoint Network (Activate, Rest, Flask Refill, Respawn Anchor & Save)
	for wid_v in WAYSTONE_CATALOG.keys():
		var wid := String(wid_v)
		var wcfg: Dictionary = WAYSTONE_CATALOG[wid] as Dictionary
		var wxz: Vector2 = wcfg["xz"] as Vector2
		if Vector2(p.global_position.x, p.global_position.z).distance_to(wxz) < 4.4:
			var first_unlock := not unlocked_waystones.has(wid)
			if first_unlock:
				unlocked_waystones.append(wid)
			active_waystone_id = wid
			_refresh_waystone_visuals()
			p.hp = p.max_hp
			p.stamina = p.max_stamina
			p.ensure_rpg_initialized()
			if p.rpg_equipment.potions < 2:
				p.rpg_equipment.potions = 2
				if not p.hotbar_items.has("potion"):
					var ei := p.hotbar_items.find("")
					if ei >= 1:
						p.hotbar_items[ei] = "potion"
			for e in _enemy_pool:
				if e != null and e.active and not e.is_boss:
					e.deactivate()
			p._emit_all_state()
			spawn_heal_vfx(p.global_position)
			AudioManager.play_sfx("upgrade" if first_unlock else "pickup_chime", -2.5, 0.05)
			save_current_world()
			return "%s: %s! Full HP/Stamina & Flasks Restored." % [
				"WAYSTONE ATTUNED" if first_unlock else "WAYSTONE REST",
				String(wcfg["name"])
			]

	if is_near_campfire(p.global_position):
		p.hp = minf(p.max_hp, p.hp + p.max_hp * 0.35)
		p.stamina = p.max_stamina
		p.stats_changed.emit(p.hp, p.max_hp, p.stamina, p.max_stamina, p.hunger)
		spawn_heal_vfx(p.global_position)
		AudioManager.play_sfx("pickup_chime", -4.0, 0.06)
		return "Rested by Campfire (+35% HP, Full Stamina)"

	if _forage_cd > 0.0:
		return "Nothing nearby to interact with..."

	var biome := biome_manager.sample_biome_data(p.global_position.x, p.global_position.z)
	_forage_cd = 3.5
	if vfx_manager != null:
		vfx_manager.spawn_pickup_burst(p.global_position)
	AudioManager.play_sfx("pickup_chime", -4.0, 0.10)
	match biome.biome_id:
		BiomeData.BiomeId.DENSE_FOREST, BiomeData.BiomeId.GRASSLAND:
			AudioManager.play_sfx("grass_rustle", -10.0, 0.14)
			p.add_resource("berries", 2)
			return "Gathered +2 Healing Herbs"
		BiomeData.BiomeId.BEACH, BiomeData.BiomeId.RIVER, BiomeData.BiomeId.MOUNTAIN:
			p.add_resource("ore", 1)
			p.add_resource("stone", 1)
			return "Collected +1 Iron Ore & +1 Stone"
		BiomeData.BiomeId.CAVE:
			p.add_resource("ore", 2)
			return "Mined +2 Cave Iron Ore"
		BiomeData.BiomeId.ABANDONED_AREA:
			if p.rpg_equipment != null:
				p.rpg_equipment.add_gold(18)
			p.add_resource("ore", 1)
			return "Looted +18 Gold & +1 Ore from Ruins"
		_:
			p.add_resource("berries", 1)
			return "Gathered +1 Healing Herb"


func notify_resource_collected(res_kind: String, amount: int) -> void:
	if quest_system != null:
		quest_system.on_resource_collected(res_kind, amount)


func notify_equipment_upgraded() -> void:
	if quest_system != null:
		quest_system.on_equipment_upgraded()


func grant_enemy_loot(enemy: SurvivalEnemy, drop_pos: Vector3) -> void:
	save_system.progress_data["threats_defeated"] = int(save_system.progress_data.get("threats_defeated", 0)) + 1
	if vfx_manager != null:
		vfx_manager.spawn_combat_hit(drop_pos, true)
		vfx_manager.spawn_pickup_burst(drop_pos)
	if player != null and enemy != null:
		var exp_g := enemy.exp_reward
		var gold_g := enemy.gold_reward
		var ess_g := 2 if enemy.is_boss else (1 if enemy.archetype_id in ["warrior", "mage"] or _rng.randf() < 0.45 else 0)
		var pot_g := 1 if (enemy.is_boss or _rng.randf() < 0.25) else 0
		var reward := {"exp": exp_g, "gold": gold_g, "essence": ess_g, "potions": pot_g}
		player.grant_rpg_reward(reward)
		if _rng.randf() < 0.35 or enemy.is_boss:
			player.add_resource("ore", 2 if enemy.is_boss else 1)
		toast_message.emit("Defeated %s! (+%d EXP, +%dG%s)" % [
			enemy.display_name.split(" — ")[0],
			exp_g,
			gold_g,
			(", +1 Potion" if pot_g > 0 else "")
		])
	if quest_system != null and enemy != null and not enemy.is_boss:
		quest_system.on_enemy_defeated(enemy.archetype_id)


func on_boss_phase_two(boss: SurvivalEnemy) -> void:
	toast_message.emit("%s ENTERS PHASE 2!" % boss.display_name.split(" — ")[0])
	AudioManager.play_sfx("explosion", -3.0, 0.06)
	if vfx_manager != null:
		vfx_manager.spawn_combat_hit(boss.global_position, true)


func spawn_combat_vfx(pos: Vector3, heavy: bool) -> void:
	if vfx_manager != null:
		vfx_manager.spawn_combat_hit(pos, heavy)


func place_built_structure(kind: String, world_pos: Vector3, rot_y: float) -> Dictionary:
	var coord := chunk_manager.world_to_chunk_coord(world_pos)
	var entry := save_system.add_built_object(coord.x, coord.y, kind, world_pos, rot_y)
	chunk_manager.add_built_structure_to_chunk(world_pos, entry)
	if vfx_manager != null:
		vfx_manager.spawn_build_burst(world_pos)
	return entry


func spawn_step_vfx(pos: Vector3, in_water: bool) -> void:
	if vfx_manager != null:
		vfx_manager.spawn_step_puff(pos, in_water)


func spawn_heal_vfx(pos: Vector3) -> void:
	if vfx_manager != null:
		vfx_manager.spawn_heal_sparkle(pos)


func spawn_swing_vfx(pos: Vector3, aim_dir: Vector3, heavy: bool, style: int) -> void:
	if vfx_manager != null:
		vfx_manager.spawn_swing_arc(pos, aim_dir, heavy, style)


func get_surface_type(world_pos: Vector3) -> String:
	if dungeon_manager != null and dungeon_manager.is_in_dungeon:
		return "stone"
	if world_pos.y < terrain_config.sea_level - 0.12:
		return "water"
	var bid := biome_manager.sample_biome_id(world_pos.x, world_pos.z)
	match bid:
		BiomeData.BiomeId.BEACH:
			return "sand"
		BiomeData.BiomeId.MOUNTAIN, BiomeData.BiomeId.CAVE:
			return "stone"
		BiomeData.BiomeId.ABANDONED_AREA:
			return "wood"
		BiomeData.BiomeId.RIVER, BiomeData.BiomeId.LAKE:
			return "water" if world_pos.y < terrain_config.sea_level + 0.45 else "sand"
		_:
			return "grass"


func is_near_campfire(world_pos: Vector3) -> bool:
	if dungeon_manager != null and dungeon_manager.is_in_dungeon:
		return false
	return chunk_manager.is_near_campfire(world_pos, 5.5)


func sample_ground_height(wx: float, wz: float) -> float:
	return biome_manager.sample_height(wx, wz)


func get_sea_level() -> float:
	return terrain_config.sea_level


func _on_enemy_defeated(enemy: SurvivalEnemy, drop_pos: Vector3) -> void:
	grant_enemy_loot(enemy, drop_pos)


func _on_preset_changed(_preset_name: String, _settings: Dictionary) -> void:
	_apply_performance_to_all()


func _apply_performance_to_all() -> void:
	if environment_manager != null:
		environment_manager.apply_performance_settings(performance_manager)
	if vfx_manager != null:
		vfx_manager.apply_performance_settings(performance_manager)
	if player != null and player.camera_manager != null:
		player.camera_manager.apply_performance_settings(performance_manager)
