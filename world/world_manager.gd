class_name WorldManager
extends Node3D

signal biome_changed(biome_name: String)
signal toast_message(msg: String)
signal world_saved(ok: bool)

const MAX_SURVIVAL_ENEMIES := 5

var terrain_config: TerrainConfig = null
var performance_manager: PerformanceManager = null
var save_system: SaveSystem = null
var biome_manager: BiomeManager = null
var vegetation_manager: VegetationManager = null
var chunk_manager: ChunkManager = null
var environment_manager: EnvironmentManager = null
var vfx_manager: VFXManager = null
var player: PlayerController = null

var _current_biome_id: int = -1
var _enemy_pool: Array[SurvivalEnemy] = []
var _threat_spawn_timer: float = 12.0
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

	var player_sc := load("res://scenes/player/SurvivalPlayer.tscn") as PackedScene
	player = player_sc.instantiate() as PlayerController if player_sc != null else PlayerController.new()
	player.name = "SurvivalPlayer"
	add_child(player)

	for i in MAX_SURVIVAL_ENEMIES:
		var e := SurvivalEnemy.new()
		add_child(e)
		e.defeated.connect(_on_enemy_defeated)
		_enemy_pool.append(e)

	performance_manager.preset_changed.connect(_on_preset_changed)
	_apply_performance_to_all()


var active_world_id: String = ""
var active_world_name: String = "Survival World"


func start_new_world(world_seed: int) -> void:
	save_system.reset_new_world(world_seed)
	_initialize_from_save_system(true)


func load_or_start_world(default_seed: int = 20261203) -> bool:
	if save_system.has_save() and save_system.load_world():
		_initialize_from_save_system(false)
		toast_message.emit("Loaded World (Seed %d)" % save_system.world_seed)
		return true
	start_new_world(default_seed)
	toast_message.emit("Generated New World (Seed %d)" % default_seed)
	return false


func load_registered_world(world_entry: Dictionary, game_settings: GameSettings = null) -> bool:
	if world_entry.is_empty():
		return false
	active_world_id = String(world_entry.get("id", ""))
	active_world_name = String(world_entry.get("name", "Survival World"))
	var target_path := String(world_entry.get("save_path", SaveSystem.DEFAULT_SAVE_PATH))
	save_system.save_path = target_path

	if game_settings != null and performance_manager != null:
		performance_manager.apply_game_settings(game_settings)

	var loaded := save_system.load_world(target_path)
	if not loaded:
		var fallback_seed := int(world_entry.get("seed", 20261203))
		save_system.reset_new_world(fallback_seed)
		save_system.player_data["hero_id"] = String(world_entry.get("hero_id", "Knight"))
		save_system.player_data["camera_mode"] = String(world_entry.get("camera_mode", "FPP"))
		_initialize_from_save_system(true)
		save_current_world()
		toast_message.emit("Created World: %s" % active_world_name)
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
	if player != null:
		save_system.player_data = player.serialize_state()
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
	toast_message.emit("World Saved!" if ok else "Save Failed!")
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

	# Build only the spawn chunk synchronously at boot; surrounding chunks stream 1/frame after Frame 1
	chunk_manager.ensure_immediate_area(spawn_pos, 0)
	player.setup_player(self, pdata)
	_current_biome_id = -1
	_apply_performance_to_all()


func _process(delta: float) -> void:
	if player == null:
		return

	_forage_cd = maxf(0.0, _forage_cd - delta)
	var ppos := player.global_position
	chunk_manager.update_around_position(ppos, delta)

	var cur_biome := biome_manager.sample_biome_data(ppos.x, ppos.z)
	if int(cur_biome.biome_id) != _current_biome_id:
		_current_biome_id = int(cur_biome.biome_id)
		biome_changed.emit(cur_biome.display_name)
		if save_system.record_biome_discovered(cur_biome.display_name):
			toast_message.emit("Discovered Biome: " + cur_biome.display_name)

	environment_manager.update_environment(delta, ppos, cur_biome)

	# Drive live Terrain, Water, Foliage Wind shaders & 3D VFX from Weather + Day/Night + Player Ripples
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

	var near_water := ppos.y < (terrain_config.sea_level + 0.65)
	AudioManager.update_ambient(delta, int(cur_biome.biome_id), wind_str, environment_manager.night_factor, near_water)

	_update_survival_threats(delta, ppos, cur_biome)


func _update_survival_threats(delta: float, ppos: Vector3, cur_biome: BiomeData) -> void:
	var is_danger_zone := (
		environment_manager.night_factor > 0.55
		or cur_biome.biome_id == BiomeData.BiomeId.CAVE
		or cur_biome.biome_id == BiomeData.BiomeId.ABANDONED_AREA
	)
	if not is_danger_zone:
		return
	_threat_spawn_timer -= delta
	if _threat_spawn_timer > 0.0:
		return
	_threat_spawn_timer = _rng.randf_range(16.0, 26.0)

	if is_near_campfire(ppos):
		return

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
	var sy := sample_ground_height(sx, sz)
	if sy < terrain_config.sea_level + 0.3:
		return
	slot.spawn_at(self, Vector3(sx, sy + 0.5, sz))


func try_manual_attack_enemies(origin: Vector3, aim_dir: Vector3, reach: float, dmg: float, is_heavy: bool = false) -> bool:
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


func try_harvest_world(world_pos: Vector3, reach: float, dmg: int = 1) -> Dictionary:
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
	if is_near_campfire(p.global_position):
		p.hp = minf(p.max_hp, p.hp + 25.0)
		p.stamina = p.max_stamina
		p.stats_changed.emit(p.hp, p.max_hp, p.stamina, p.max_stamina, p.hunger)
		spawn_heal_vfx(p.global_position)
		AudioManager.play_sfx("pickup_chime", -4.0, 0.06)
		return "Warmed by Campfire (+25 HP, Full Stamina)"

	if _forage_cd > 0.0:
		return "Nothing more to forage here right now..."

	var biome := biome_manager.sample_biome_data(p.global_position.x, p.global_position.z)
	_forage_cd = 4.0
	if vfx_manager != null:
		vfx_manager.spawn_pickup_burst(p.global_position)
	AudioManager.play_sfx("pickup_chime", -4.0, 0.10)
	match biome.biome_id:
		BiomeData.BiomeId.DENSE_FOREST, BiomeData.BiomeId.GRASSLAND:
			AudioManager.play_sfx("grass_rustle", -10.0, 0.14)
			p.add_resource("berries", 2)
			return "Foraged +2 Wild Berries"
		BiomeData.BiomeId.BEACH, BiomeData.BiomeId.RIVER, BiomeData.BiomeId.MOUNTAIN:
			p.add_resource("stone", 2)
			return "Gathered +2 Smooth Stones"
		BiomeData.BiomeId.CAVE:
			p.add_resource("ore", 1)
			p.add_resource("berries", 1)
			return "Found +1 Cave Ore & +1 Edible Mushroom"
		BiomeData.BiomeId.ABANDONED_AREA:
			p.add_resource("wood", 2)
			p.add_resource("stone", 1)
			return "Scavenged +2 Wood & +1 Stone from Ruins"
		_:
			p.add_resource("berries", 1)
			return "Foraged +1 Wild Berry"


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
	return chunk_manager.is_near_campfire(world_pos, 5.5)


func sample_ground_height(wx: float, wz: float) -> float:
	return biome_manager.sample_height(wx, wz)


func get_sea_level() -> float:
	return terrain_config.sea_level


func _on_enemy_defeated(_enemy: SurvivalEnemy, drop_pos: Vector3) -> void:
	save_system.progress_data["threats_defeated"] = int(save_system.progress_data.get("threats_defeated", 0)) + 1
	if vfx_manager != null:
		vfx_manager.spawn_combat_hit(drop_pos, true)
	if player != null:
		player.add_resource("stone", 1)
		player.add_resource("berries", 1)
		toast_message.emit("Threat Defeated! (+1 Stone, +1 Berry)")


func _on_preset_changed(_preset_name: String, _settings: Dictionary) -> void:
	_apply_performance_to_all()


func _apply_performance_to_all() -> void:
	if environment_manager != null:
		environment_manager.apply_performance_settings(performance_manager)
	if vfx_manager != null:
		vfx_manager.apply_performance_settings(performance_manager)
	if player != null and player.camera_manager != null:
		player.camera_manager.apply_performance_settings(performance_manager)
