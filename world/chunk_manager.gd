class_name ChunkManager
extends Node3D

signal chunk_loaded(coord: Vector2i)
signal chunk_unloaded(coord: Vector2i)

var terrain_config: TerrainConfig = null
var biome_manager: BiomeManager = null
var terrain_generator: TerrainGenerator = null
var chunk_generator: ChunkGenerator = null
var vegetation_manager: VegetationManager = null
var performance_manager: PerformanceManager = null
var save_system: SaveSystem = null

# Time-sliced main-thread streaming avoids Godot 4.x ARM64 WorkerThreadPool races on shared BiomeManager/Resource data
var use_async_generation: bool = false

var _active_chunks: Dictionary = {} # Vector2i -> WorldChunk
var _pending_coords: Dictionary = {} # Vector2i -> bool
var _request_queue: Array[Vector2i] = []
var _completed_data: Array[Dictionary] = []
var _task_ids: Array[int] = []
var _mutex := Mutex.new()
var _chunk_pool: ObjectPool = null
var _chunk_scene: PackedScene = null
var _terrain_mat: Material = null
var _water_mat: Material = null
var _last_center_coord: Vector2i = Vector2i(999999, 999999)
var _active_tasks: int = 0
const MAX_CONCURRENT_TASKS := 1


func setup(
	p_terrain_cfg: TerrainConfig,
	p_biome_mgr: BiomeManager,
	p_veg_mgr: VegetationManager,
	p_perf_mgr: PerformanceManager,
	p_save_sys: SaveSystem
) -> void:
	terrain_config = p_terrain_cfg
	biome_manager = p_biome_mgr
	vegetation_manager = p_veg_mgr
	performance_manager = p_perf_mgr
	save_system = p_save_sys

	terrain_generator = TerrainGenerator.new(biome_manager)
	chunk_generator = ChunkGenerator.new(biome_manager, terrain_generator, VegetationConfig.new())
	_chunk_scene = load("res://scenes/chunks/WorldChunk.tscn") as PackedScene

	var t_shader := load("res://shaders/stylized_terrain.gdshader") as Shader
	if t_shader != null:
		var tsm := ShaderMaterial.new()
		tsm.shader = t_shader
		tsm.set_shader_parameter("sea_level", terrain_config.sea_level)
		tsm.set_shader_parameter("rain_wetness", 0.0)
		tsm.set_shader_parameter("quality_level", performance_manager.get_int("terrain_quality", 1) if performance_manager != null else 1)
		TerrainGenerator.apply_terrain_textures(tsm)
		_terrain_mat = tsm
	else:
		var fallback_t := StandardMaterial3D.new()
		fallback_t.vertex_color_use_as_albedo = true
		fallback_t.roughness = 0.92
		_terrain_mat = fallback_t

	var w_shader := load("res://shaders/stylized_water.gdshader") as Shader
	if w_shader != null:
		var wsm := ShaderMaterial.new()
		wsm.shader = w_shader
		wsm.set_shader_parameter("quality_level", performance_manager.get_int("water_quality", 1) if performance_manager != null else 1)
		_water_mat = wsm
	else:
		var fallback_w := StandardMaterial3D.new()
		fallback_w.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		fallback_w.albedo_color = Color(0.14, 0.50, 0.62, 0.80)
		_water_mat = fallback_w

	_chunk_pool = ObjectPool.new(_create_chunk_instance, 80)
	if performance_manager != null and not performance_manager.preset_changed.is_connected(_on_preset_changed):
		performance_manager.preset_changed.connect(_on_preset_changed)


func update_shader_uniforms(
	rain_wetness: float,
	storm_factor: float,
	night_factor: float,
	wind_dir: Vector2,
	sun_dir: Vector3 = Vector3(-0.45, -0.75, -0.48),
	sun_color: Color = Color(1.0, 0.95, 0.84),
	sky_horizon: Color = Color(0.66, 0.80, 0.88),
	sky_top: Color = Color(0.24, 0.50, 0.84),
	player_pos: Vector3 = Vector3(0.0, -999.0, 0.0),
	player_ripple: float = 0.0
) -> void:
	if _terrain_mat is ShaderMaterial:
		var tsm := _terrain_mat as ShaderMaterial
		tsm.set_shader_parameter("rain_wetness", rain_wetness)
		tsm.set_shader_parameter("night_factor", night_factor)
	if _water_mat is ShaderMaterial:
		var wsm := _water_mat as ShaderMaterial
		wsm.set_shader_parameter("storm_factor", storm_factor)
		wsm.set_shader_parameter("night_factor", night_factor)
		wsm.set_shader_parameter("wind_dir", wind_dir)
		wsm.set_shader_parameter("sun_dir", sun_dir)
		wsm.set_shader_parameter("sun_color", Vector3(sun_color.r, sun_color.g, sun_color.b))
		wsm.set_shader_parameter("sky_horizon_color", Vector3(sky_horizon.r, sky_horizon.g, sky_horizon.b))
		wsm.set_shader_parameter("sky_top_color", Vector3(sky_top.r, sky_top.g, sky_top.b))
		wsm.set_shader_parameter("player_pos", player_pos)
		wsm.set_shader_parameter("player_ripple", player_ripple)


func _create_chunk_instance() -> WorldChunk:
	var ch: WorldChunk = _chunk_scene.instantiate() as WorldChunk if _chunk_scene != null else WorldChunk.new()
	ch.visible = false
	add_child(ch)
	return ch


func world_to_chunk_coord(world_pos: Vector3) -> Vector2i:
	var cs := terrain_config.chunk_size
	return Vector2i(int(floor(world_pos.x / cs)), int(floor(world_pos.z / cs)))


func update_around_position(world_pos: Vector3, _delta: float) -> void:
	if terrain_config == null:
		return

	var center := world_to_chunk_coord(world_pos)
	if center != _last_center_coord:
		_last_center_coord = center
		_refresh_chunk_queues(center)
		_update_collider_culling(center)

	_dispatch_async_tasks()
	_commit_completed_chunks()


func ensure_immediate_area(world_pos: Vector3, radius: int = 1) -> void:
	var center := world_to_chunk_coord(world_pos)
	_last_center_coord = center
	for dz in range(-radius, radius + 1):
		for dx in range(-radius, radius + 1):
			ensure_chunk_sync(Vector2i(center.x + dx, center.y + dz))
	_refresh_chunk_queues(center)
	_update_collider_culling(center)


func ensure_chunk_sync(coord: Vector2i) -> WorldChunk:
	if _active_chunks.has(coord):
		return _active_chunks[coord] as WorldChunk
	var subdiv := _get_subdiv_for_coord(coord, _last_center_coord)
	var edge_mask := _get_edge_lod_mask(coord, _last_center_coord)
	var veg_mult := performance_manager.get_float("vegetation_density", 0.75) if performance_manager != null else 0.75
	var destroyed := save_system.get_destroyed_set_for_chunk(coord.x, coord.y) if save_system != null else {}
	var data := chunk_generator.generate_chunk_data(coord.x, coord.y, subdiv, veg_mult, destroyed, edge_mask)
	return _commit_single_chunk(data)


func unload_all_chunks() -> void:
	_mutex.lock()
	_completed_data.clear()
	_mutex.unlock()
	_request_queue.clear()
	_pending_coords.clear()

	for coord_v in _active_chunks.keys():
		var coord: Vector2i = coord_v
		var ch: WorldChunk = _active_chunks[coord]
		ch.reset_for_pool()
		_chunk_pool.release(ch)
	_active_chunks.clear()
	_last_center_coord = Vector2i(999999, 999999)


func get_active_chunk_count() -> int:
	return _active_chunks.size()


func get_chunk(coord: Vector2i) -> WorldChunk:
	return _active_chunks.get(coord, null) as WorldChunk


func _refresh_chunk_queues(center: Vector2i) -> void:
	var render_dist := performance_manager.get_int("render_distance", 3) if performance_manager != null else 3
	var unload_dist := render_dist + (performance_manager.get_int("unload_margin", 1) if performance_manager != null else 1)

	# 1. Unload chunks outside unload_dist
	var to_unload: Array[Vector2i] = []
	for coord_v in _active_chunks.keys():
		var c: Vector2i = coord_v
		if maxi(absi(c.x - center.x), absi(c.y - center.y)) > unload_dist:
			to_unload.append(c)
	for c in to_unload:
		var ch: WorldChunk = _active_chunks[c]
		_active_chunks.erase(c)
		ch.reset_for_pool()
		_chunk_pool.release(ch)
		chunk_unloaded.emit(c)

	# 2. Enqueue missing chunks within render_dist, prioritized nearest first
	_request_queue.clear()
	for dz in range(-render_dist, render_dist + 1):
		for dx in range(-render_dist, render_dist + 1):
			var c := Vector2i(center.x + dx, center.y + dz)
			if _active_chunks.has(c) or _pending_coords.has(c):
				continue
			if dx * dx + dz * dz <= (render_dist + 1) * (render_dist + 1):
				_request_queue.append(c)

	_request_queue.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		var da := (a.x - center.x) * (a.x - center.x) + (a.y - center.y) * (a.y - center.y)
		var db := (b.x - center.x) * (b.x - center.x) + (b.y - center.y) * (b.y - center.y)
		return da < db
	)


func _dispatch_async_tasks() -> void:
	if _request_queue.is_empty():
		return
	var veg_mult := performance_manager.get_float("vegetation_density", 0.75) if performance_manager != null else 0.75

	while not _request_queue.is_empty() and _active_tasks < MAX_CONCURRENT_TASKS:
		var coord: Vector2i = _request_queue.pop_front()
		if _active_chunks.has(coord) or _pending_coords.has(coord):
			continue
		_pending_coords[coord] = true
		var subdiv := _get_subdiv_for_coord(coord, _last_center_coord)
		var edge_mask := _get_edge_lod_mask(coord, _last_center_coord)
		var destroyed := save_system.get_destroyed_set_for_chunk(coord.x, coord.y) if save_system != null else {}

		if use_async_generation:
			_active_tasks += 1
			var tid := WorkerThreadPool.add_task(_worker_generate_chunk.bind(coord, subdiv, veg_mult, destroyed, edge_mask))
			_task_ids.append(tid)
		else:
			_active_tasks += 1
			var data := chunk_generator.generate_chunk_data(coord.x, coord.y, subdiv, veg_mult, destroyed, edge_mask)
			_mutex.lock()
			_completed_data.append(data)
			_mutex.unlock()
			break


func _worker_generate_chunk(coord: Vector2i, subdiv: int, veg_mult: float, destroyed: Dictionary, edge_mask: int = 0) -> void:
	var data := chunk_generator.generate_chunk_data(coord.x, coord.y, subdiv, veg_mult, destroyed, edge_mask)
	_mutex.lock()
	_completed_data.append(data)
	_mutex.unlock()


func _exit_tree() -> void:
	for tid in _task_ids:
		WorkerThreadPool.wait_for_task_completion(tid)
	_task_ids.clear()


func _commit_completed_chunks() -> void:
	var budget := performance_manager.get_int("commits_per_frame", 1) if performance_manager != null else 1
	var committed := 0
	var render_dist := performance_manager.get_int("render_distance", 3) if performance_manager != null else 3
	var unload_dist := render_dist + 2

	while committed < budget:
		_mutex.lock()
		if _completed_data.is_empty():
			_mutex.unlock()
			break
		var data: Dictionary = _completed_data.pop_front()
		_mutex.unlock()

		_active_tasks = maxi(0, _active_tasks - 1)
		var coord: Vector2i = data["coord"] as Vector2i
		_pending_coords.erase(coord)

		if _active_chunks.has(coord):
			continue
		if maxi(absi(coord.x - _last_center_coord.x), absi(coord.y - _last_center_coord.y)) > unload_dist:
			continue

		_commit_single_chunk(data)
		committed += 1


func _commit_single_chunk(data: Dictionary) -> WorldChunk:
	var coord: Vector2i = data["coord"] as Vector2i
	var ch: WorldChunk = _chunk_pool.acquire() as WorldChunk
	var built: Array = save_system.get_built_objects_for_chunk(coord.x, coord.y) if save_system != null else []
	ch.populate_from_data(
		data,
		terrain_config.chunk_size,
		terrain_config.sea_level,
		_terrain_mat,
		_water_mat,
		vegetation_manager,
		performance_manager,
		built
	)
	var col_r := performance_manager.get_int("collider_chunk_radius", 2) if performance_manager != null else 2
	var dist := maxi(absi(coord.x - _last_center_coord.x), absi(coord.y - _last_center_coord.y))
	ch.set_prop_colliders_enabled(dist <= col_r)
	ch.set_terrain_collider_enabled(dist <= col_r + 1)
	ch.set_chunk_distance_lod(dist, performance_manager)
	_active_chunks[coord] = ch
	chunk_loaded.emit(coord)
	return ch


func _update_collider_culling(center: Vector2i) -> void:
	var col_r := performance_manager.get_int("collider_chunk_radius", 2) if performance_manager != null else 2
	for coord_v in _active_chunks.keys():
		var c: Vector2i = coord_v
		var ch: WorldChunk = _active_chunks[c]
		var dist := maxi(absi(c.x - center.x), absi(c.y - center.y))
		ch.set_prop_colliders_enabled(dist <= col_r)
		ch.set_terrain_collider_enabled(dist <= col_r + 1)
		ch.set_chunk_distance_lod(dist, performance_manager)


func _get_subdiv_for_coord(coord: Vector2i, center: Vector2i) -> int:
	var near_s := performance_manager.get_int("terrain_subdiv_near", 20) if performance_manager != null else 20
	var far_s := performance_manager.get_int("terrain_subdiv_far", 10) if performance_manager != null else 10
	var dist := maxi(absi(coord.x - center.x), absi(coord.y - center.y))
	return near_s if dist <= 1 else far_s


func _get_edge_lod_mask(coord: Vector2i, center: Vector2i) -> int:
	if center.x > 900000:
		return 0
	var dist := maxi(absi(coord.x - center.x), absi(coord.y - center.y))
	if dist > 1:
		return 0
	var mask := 0
	if maxi(absi(coord.x - center.x), absi(coord.y - 1 - center.y)) > 1:
		mask |= 1
	if maxi(absi(coord.x - center.x), absi(coord.y + 1 - center.y)) > 1:
		mask |= 2
	if maxi(absi(coord.x - 1 - center.x), absi(coord.y - center.y)) > 1:
		mask |= 4
	if maxi(absi(coord.x + 1 - center.x), absi(coord.y - center.y)) > 1:
		mask |= 8
	return mask


func _on_preset_changed(_preset_name: String, _settings: Dictionary) -> void:
	if _terrain_mat is ShaderMaterial and performance_manager != null:
		(_terrain_mat as ShaderMaterial).set_shader_parameter("quality_level", performance_manager.get_int("terrain_quality", 1))
	if _water_mat is ShaderMaterial and performance_manager != null:
		(_water_mat as ShaderMaterial).set_shader_parameter("quality_level", performance_manager.get_int("water_quality", 1))
	for ch_v in _active_chunks.values():
		var ch: WorldChunk = ch_v
		ch.update_visibility_ranges(vegetation_manager, performance_manager)
	if _last_center_coord.x < 900000:
		_refresh_chunk_queues(_last_center_coord)
		_update_collider_culling(_last_center_coord)
