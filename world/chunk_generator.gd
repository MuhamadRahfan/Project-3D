class_name ChunkGenerator
extends RefCounted

var biome_manager: BiomeManager = null
var terrain_generator: TerrainGenerator = null
var veg_config: VegetationConfig = null


func _init(p_biome_manager: BiomeManager, p_terrain_gen: TerrainGenerator, p_veg_cfg: VegetationConfig) -> void:
	biome_manager = p_biome_manager
	terrain_generator = p_terrain_gen
	veg_config = p_veg_cfg


# Thread-safe deterministic chunk data generation
func generate_chunk_data(
	cx: int,
	cz: int,
	subdivisions: int,
	veg_density_mult: float,
	destroyed_set: Dictionary
) -> Dictionary:
	var terrain_data := terrain_generator.build_terrain_data(cx, cz, subdivisions)
	var size := biome_manager.config.chunk_size
	var origin_x := float(cx) * size
	var origin_z := float(cz) * size
	var sea_level := biome_manager.config.sea_level

	var rng := RandomNumberGenerator.new()
	rng.seed = _chunk_seed(biome_manager.config.world_seed, cx, cz)

	var multimesh_batches: Dictionary = {} # asset_path -> Array[Dictionary] {transform, obj_id, solid, radius, resource_kind}
	var structures: Array[Dictionary] = []
	var solid_items: Array[Dictionary] = []
	var used_spots: Array[Vector2] = []

	var dom_biome: BiomeData.BiomeId = terrain_data["dominant_biome"] as BiomeData.BiomeId
	var dom_data := biome_manager.get_biome_data(dom_biome)

	# 1. Trees (dense tall medieval forest + Giant Ancient Landmark Trees; clear roads & settlements)
	var tree_target := int(round(float(veg_config.max_trees_per_chunk) * dom_data.tree_density * veg_density_mult))
	var giant_placed := false
	for i in tree_target:
		var lx := rng.randf_range(1.6, size - 1.6)
		var lz := rng.randf_range(1.6, size - 1.6)
		var wx := origin_x + lx
		var wz := origin_z + lz
		if _is_settlement_or_road(wx, wz):
			continue
		var h := biome_manager.sample_height(wx, wz)
		if h <= sea_level + 0.55:
			continue
		var bid := biome_manager.sample_biome_id(wx, wz, h)
		if bid == BiomeData.BiomeId.LAKE or bid == BiomeData.BiomeId.RIVER or bid == BiomeData.BiomeId.BEACH:
			continue
		if _too_close(used_spots, Vector2(lx, lz), 3.6):
			continue

		var obj_id := "t_%d_%d_%d" % [cx, cz, i]
		var tree_path := _pick_tree_for_biome(bid, rng)
		var is_giant := (not giant_placed and i == 0 and (bid == BiomeData.BiomeId.DENSE_FOREST or bid == BiomeData.BiomeId.MOUNTAIN) and ((absi(cx * 7 + cz * 13)) % 5 == 0))
		var scale_v := rng.randf_range(1.30, 2.15)
		if is_giant:
			giant_placed = true
			tree_path = VegetationConfig.TREES_FOREST[0] if bid == BiomeData.BiomeId.DENSE_FOREST else VegetationConfig.TREES_TWISTED[0]
			scale_v = rng.randf_range(3.6, 4.6)
		elif tree_path.contains("TwistedTree"):
			scale_v = rng.randf_range(0.75, 1.15)
		if destroyed_set.has(obj_id):
			continue

		var xf := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * scale_v), Vector3(lx, h - 0.18, lz))
		_append_batch(multimesh_batches, tree_path, "tree", xf, obj_id)
		solid_items.append({
			"obj_id": obj_id,
			"local_pos": Vector3(lx, h, lz),
			"radius": 0.62 * scale_v,
			"height": 4.2 * scale_v,
		})
		used_spots.append(Vector2(lx, lz))

	# 2. Fallen trees (horizontal DeadTree props)
	var fallen_target := int(round(float(veg_config.max_fallen_per_chunk) * dom_data.fallen_tree_density * veg_density_mult))
	for i in fallen_target:
		var lx := rng.randf_range(3.0, size - 3.0)
		var lz := rng.randf_range(3.0, size - 3.0)
		var wx := origin_x + lx
		var wz := origin_z + lz
		if _is_settlement_or_road(wx, wz):
			continue
		var h := biome_manager.sample_height(wx, wz)
		if h <= sea_level + 0.8:
			continue
		if _too_close(used_spots, Vector2(lx, lz), 3.2):
			continue
		var obj_id := "f_%d_%d_%d" % [cx, cz, i]
		if destroyed_set.has(obj_id):
			continue
		var f_path := VegetationConfig.TREES_DEAD[rng.randi() % VegetationConfig.TREES_DEAD.size()]
		var sc := rng.randf_range(0.50, 0.78)
		var basis := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, deg_to_rad(86.0))
		basis = basis.scaled(Vector3.ONE * sc)
		var xf := Transform3D(basis, Vector3(lx, h + 0.32, lz))
		_append_batch(multimesh_batches, f_path, "prop", xf, obj_id)
		solid_items.append({
			"obj_id": obj_id,
			"local_pos": Vector3(lx, h, lz),
			"radius": 1.15,
			"height": 1.1,
		})
		used_spots.append(Vector2(lx, lz))

	# 3. Rocks & Boulders (environmental terrain detail & solid colliders)
	var rock_target := int(round(float(veg_config.max_rocks_per_chunk) * dom_data.rock_density * veg_density_mult))
	for i in rock_target:
		var lx := rng.randf_range(1.6, size - 1.6)
		var lz := rng.randf_range(1.6, size - 1.6)
		var wx := origin_x + lx
		var wz := origin_z + lz
		if _is_settlement_or_road(wx, wz):
			continue
		var h := biome_manager.sample_height(wx, wz)
		if h < sea_level - 0.25:
			continue
		if _too_close(used_spots, Vector2(lx, lz), 2.5):
			continue
		var obj_id := "r_%d_%d_%d" % [cx, cz, i]
		if destroyed_set.has(obj_id):
			continue
		var r_path := VegetationConfig.ROCKS[rng.randi() % VegetationConfig.ROCKS.size()]
		var sc := rng.randf_range(0.70, 1.55)
		var xf := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * sc), Vector3(lx, h - 0.14, lz))
		_append_batch(multimesh_batches, r_path, "prop", xf, obj_id)
		solid_items.append({
			"obj_id": obj_id,
			"local_pos": Vector3(lx, h, lz),
			"radius": 1.15 * sc,
			"height": 1.8 * sc,
		})
		used_spots.append(Vector2(lx, lz))

	# 4. Bushes & Ferns (MultiMesh, no StaticBody3D bloat)
	var bush_target := int(round(float(veg_config.max_bushes_per_chunk) * dom_data.bush_density * veg_density_mult))
	for i in bush_target:
		var lx := rng.randf_range(1.0, size - 1.0)
		var lz := rng.randf_range(1.0, size - 1.0)
		var wx := origin_x + lx
		var wz := origin_z + lz
		if _is_settlement_or_road(wx, wz):
			continue
		var h := biome_manager.sample_height(wx, wz)
		if h <= sea_level + 0.35:
			continue
		var b_path := VegetationConfig.BUSHES[rng.randi() % VegetationConfig.BUSHES.size()]
		var sc := rng.randf_range(0.24, 0.35) if b_path.contains("Fern") else rng.randf_range(0.75, 1.15)
		var xf := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * sc), Vector3(lx, h - 0.06, lz))
		_append_batch(multimesh_batches, b_path, "prop", xf, "")

	# 5. Grass (high-density MultiMesh, zero colliders)
	var grass_target := int(round(float(veg_config.max_grass_per_chunk) * dom_data.grass_density * veg_density_mult))
	for i in grass_target:
		var lx := rng.randf_range(0.6, size - 0.6)
		var lz := rng.randf_range(0.6, size - 0.6)
		var wx := origin_x + lx
		var wz := origin_z + lz
		if biome_manager.sample_road_factor(wx, wz) > 0.45 or Vector2(wx - 16.0, wz - 16.0).length() < 12.0:
			continue
		var h := biome_manager.sample_height(wx, wz)
		if h <= sea_level + 0.65:
			continue
		var bid := biome_manager.sample_biome_id(wx, wz, h)
		if bid == BiomeData.BiomeId.BEACH or bid == BiomeData.BiomeId.LAKE:
			continue
		var g_list := VegetationConfig.GRASS_WISPY if (bid == BiomeData.BiomeId.CAVE or bid == BiomeData.BiomeId.ABANDONED_AREA) else VegetationConfig.GRASS_COMMON
		var g_path := g_list[rng.randi() % g_list.size()]
		var sc := rng.randf_range(0.32, 0.50)
		var xf := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * sc), Vector3(lx, h - 0.04, lz))
		_append_batch(multimesh_batches, g_path, "grass", xf, "")

	# 6. Wildflowers, Mushrooms, & Pebbles (MultiMesh decoration, zero colliders)
	var flw_target := int(round(float(veg_config.max_flowers_per_chunk) * maxf(0.25, dom_data.flower_density) * veg_density_mult))
	for i in flw_target:
		var lx := rng.randf_range(0.8, size - 0.8)
		var lz := rng.randf_range(0.8, size - 0.8)
		var wx := origin_x + lx
		var wz := origin_z + lz
		if biome_manager.sample_road_factor(wx, wz) > 0.50:
			continue
		var h := biome_manager.sample_height(wx, wz)
		if h <= sea_level + 0.15:
			continue
		var bid := biome_manager.sample_biome_id(wx, wz, h)
		var d_path := ""
		var sc := 0.4
		if bid == BiomeData.BiomeId.CAVE:
			d_path = VegetationConfig.MUSHROOMS[rng.randi() % VegetationConfig.MUSHROOMS.size()]
			sc = rng.randf_range(1.1, 1.9)
		elif bid == BiomeData.BiomeId.BEACH or bid == BiomeData.BiomeId.RIVER or bid == BiomeData.BiomeId.MOUNTAIN:
			d_path = VegetationConfig.PEBBLES[rng.randi() % VegetationConfig.PEBBLES.size()]
			sc = rng.randf_range(0.9, 1.65)
		else:
			d_path = VegetationConfig.FLOWERS[rng.randi() % VegetationConfig.FLOWERS.size()]
			sc = rng.randf_range(0.8, 1.2) if d_path.contains("Petal") else rng.randf_range(0.28, 0.44)
		var xf := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * sc), Vector3(lx, h - 0.02, lz))
		_append_batch(multimesh_batches, d_path, "grass", xf, "")

	# 7. Distant Landmark Watchtowers & Ancient Ruins (clear of Sanctuary Village & major roads)
	var center_wx := origin_x + size * 0.5
	var center_wz := origin_z + size * 0.5
	var center_h := biome_manager.sample_height(center_wx, center_wz)
	if Vector2(center_wx - 16.0, center_wz - 16.0).length() > 54.0 and biome_manager.sample_road_factor(center_wx, center_wz) < 0.20:
		if dom_biome == BiomeData.BiomeId.CAVE and center_h > sea_level + 2.5:
			structures.append({
				"kind": "cave_arch",
				"local_pos": Vector3(size * 0.5, center_h, size * 0.5),
				"rot_y": rng.randf() * TAU,
			})
		elif dom_biome == BiomeData.BiomeId.ABANDONED_AREA and center_h > sea_level + 1.2:
			structures.append({
				"kind": "castle_keep" if rng.randf() < 0.40 else "abandoned_ruin",
				"local_pos": Vector3(size * 0.5, center_h, size * 0.5),
				"rot_y": rng.randf() * TAU,
			})
		elif dom_biome == BiomeData.BiomeId.MOUNTAIN and center_h > sea_level + 6.5 and (absi(cx) + absi(cz)) % 4 == 0:
			structures.append({
				"kind": "castle_keep",
				"local_pos": Vector3(size * 0.5, center_h, size * 0.5),
				"rot_y": rng.randf() * TAU,
			})

	return {
		"coord": Vector2i(cx, cz),
		"terrain": terrain_data,
		"multimesh_batches": multimesh_batches,
		"solid_items": solid_items,
		"structures": structures,
	}


func _pick_tree_for_biome(bid: BiomeData.BiomeId, rng: RandomNumberGenerator) -> String:
	match bid:
		BiomeData.BiomeId.MOUNTAIN:
			return VegetationConfig.TREES_MOUNTAIN[rng.randi() % VegetationConfig.TREES_MOUNTAIN.size()]
		BiomeData.BiomeId.CAVE:
			return VegetationConfig.TREES_TWISTED[rng.randi() % VegetationConfig.TREES_TWISTED.size()]
		BiomeData.BiomeId.ABANDONED_AREA:
			return VegetationConfig.TREES_DEAD[rng.randi() % VegetationConfig.TREES_DEAD.size()]
		_:
			return VegetationConfig.TREES_FOREST[rng.randi() % VegetationConfig.TREES_FOREST.size()]


func _append_batch(batches: Dictionary, asset_path: String, category: String, xf: Transform3D, obj_id: String) -> void:
	if not batches.has(asset_path):
		batches[asset_path] = {"category": category, "items": []}
	var arr: Array = (batches[asset_path] as Dictionary)["items"]
	arr.append({"transform": xf, "obj_id": obj_id})


func _is_settlement_or_road(wx: float, wz: float) -> bool:
	var p := Vector2(wx, wz)
	if p.distance_to(Vector2(16.0, 16.0)) < 28.5:
		return true
	if p.distance_to(Vector2(-46.0, -44.0)) < 16.5:
		return true
	if p.distance_to(Vector2(46.0, -24.0)) < 14.5:
		return true
	if p.distance_to(Vector2(-58.0, -14.0)) < 9.5 or p.distance_to(Vector2(12.0, 62.0)) < 9.5:
		return true
	if biome_manager.sample_road_factor(wx, wz) > 0.35:
		return true
	return false


func _too_close(spots: Array[Vector2], pt: Vector2, min_dist: float) -> bool:
	var md2 := min_dist * min_dist
	for s in spots:
		if s.distance_squared_to(pt) < md2:
			return true
	return false


func _chunk_seed(world_seed: int, cx: int, cz: int) -> int:
	return int((world_seed * 73856093) ^ (cx * 19349663) ^ (cz * 83492791))
