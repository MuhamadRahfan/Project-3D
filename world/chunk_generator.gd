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
	destroyed_set: Dictionary,
	edge_lod_mask: int = 0
) -> Dictionary:
	var terrain_data := terrain_generator.build_terrain_data(cx, cz, subdivisions, edge_lod_mask)
	var size := biome_manager.config.chunk_size
	var origin_x := float(cx) * size
	var origin_z := float(cz) * size
	var sea_level := biome_manager.config.sea_level

	var rng := RandomNumberGenerator.new()
	rng.seed = _chunk_seed(biome_manager.config.world_seed, cx, cz)

	var multimesh_batches: Dictionary = {} # asset_path -> {category, items}
	var structures: Array[Dictionary] = []
	var solid_items: Array[Dictionary] = []
	var used_spots: Array[Vector2] = []
	var tree_spots: Array[Vector2] = []

	var dom_biome: BiomeData.BiomeId = terrain_data["dominant_biome"] as BiomeData.BiomeId
	var dom_data := biome_manager.get_biome_data(dom_biome)

	# 1. Trees (dense tall medieval forest + Giant Ancient Landmark Trees; clear roads, cliffs & settlements)
	var tree_target := int(round(float(veg_config.max_trees_per_chunk) * dom_data.tree_density * veg_density_mult))
	var giant_placed := false
	for i in tree_target:
		var lx := rng.randf_range(1.8, size - 1.8)
		var lz := rng.randf_range(1.8, size - 1.8)
		var wx := origin_x + lx
		var wz := origin_z + lz
		if _is_settlement_or_road(wx, wz):
			continue
		var h := biome_manager.sample_height(wx, wz)
		if h <= sea_level + 0.55:
			continue
		var n := _sample_terrain_normal(wx, wz, h)
		if n.y < 0.72:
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

		var sink := 0.22 + (1.0 - n.y) * 0.90
		var xf := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * scale_v), Vector3(lx, h - sink, lz))
		_append_batch(multimesh_batches, tree_path, "tree", xf, obj_id)
		solid_items.append({
			"obj_id": obj_id,
			"local_pos": Vector3(lx, h, lz),
			"radius": 0.62 * scale_v,
			"height": 4.2 * scale_v,
		})
		used_spots.append(Vector2(lx, lz))
		tree_spots.append(Vector2(lx, lz))

	# 2. Fallen trees (horizontal DeadTree props, slope-grounded)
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
		var n := _sample_terrain_normal(wx, wz, h)
		if n.y < 0.82:
			continue
		if _too_close(used_spots, Vector2(lx, lz), 3.2):
			continue
		var obj_id := "f_%d_%d_%d" % [cx, cz, i]
		if destroyed_set.has(obj_id):
			continue
		var f_path := VegetationConfig.TREES_DEAD[rng.randi() % VegetationConfig.TREES_DEAD.size()]
		var sc := rng.randf_range(0.50, 0.78)
		var basis := _slope_aligned_basis(n, rng.randf() * TAU) * Basis(Vector3.RIGHT, deg_to_rad(88.0))
		basis = basis.scaled(Vector3.ONE * sc)
		var xf := Transform3D(basis, Vector3(lx, h + 0.14, lz))
		_append_batch(multimesh_batches, f_path, "prop", xf, obj_id)
		solid_items.append({
			"obj_id": obj_id,
			"local_pos": Vector3(lx, h, lz),
			"radius": 1.15,
			"height": 1.1,
		})
		used_spots.append(Vector2(lx, lz))

	# 3. Rocks & Boulders (embedded cleanly into slopes so none hover)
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
		var n := _sample_terrain_normal(wx, wz, h)
		if n.y < 0.68:
			continue
		if _too_close(used_spots, Vector2(lx, lz), 2.5):
			continue
		var obj_id := "r_%d_%d_%d" % [cx, cz, i]
		if destroyed_set.has(obj_id):
			continue
		var r_path := VegetationConfig.ROCKS[rng.randi() % VegetationConfig.ROCKS.size()]
		var sc := rng.randf_range(0.66, 1.40)
		# Sink deeper on steeper slopes so boulder base stays firmly rooted in earth
		var sink := (0.38 + (1.0 - n.y) * 1.85) * sc
		var r_basis := _slope_aligned_basis(n.lerp(Vector3.UP, 0.55).normalized(), rng.randf() * TAU).scaled(Vector3.ONE * sc)
		var xf := Transform3D(r_basis, Vector3(lx, h - sink, lz))
		_append_batch(multimesh_batches, r_path, "prop", xf, obj_id)
		solid_items.append({
			"obj_id": obj_id,
			"local_pos": Vector3(lx, h, lz),
			"radius": 1.10 * sc,
			"height": 1.6 * sc,
		})
		used_spots.append(Vector2(lx, lz))

	# 4. Bushes, Ferns & Forest Underbrush (MultiMesh, no StaticBody3D bloat, skip steep cliffs)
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
		var n := _sample_terrain_normal(wx, wz, h)
		if n.y < 0.78:
			continue
		var b_path := VegetationConfig.BUSHES[rng.randi() % VegetationConfig.BUSHES.size()]
		var sc := rng.randf_range(0.24, 0.34) if b_path.contains("Fern") else rng.randf_range(0.68, 1.08)
		var sink := 0.08 + (1.0 - n.y) * 0.25
		var xf := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * sc), Vector3(lx, h - sink, lz))
		_append_batch(multimesh_batches, b_path, "prop", xf, "")

	# 5. Clustered Grass Patches (organic meadow clumps + roadside borders, zero cliff floating)
	var grass_target := int(round(float(veg_config.max_grass_per_chunk) * dom_data.grass_density * veg_density_mult))
	for i in grass_target:
		var lx := rng.randf_range(0.6, size - 0.6)
		var lz := rng.randf_range(0.6, size - 0.6)
		var wx := origin_x + lx
		var wz := origin_z + lz
		if _is_inside_village_structure(wx, wz):
			continue
		var rf := biome_manager.sample_road_factor(wx, wz)
		if rf > 0.38:
			continue
		var h := biome_manager.sample_height(wx, wz)
		if h <= sea_level + 0.55:
			continue
		var n := _sample_terrain_normal(wx, wz, h)
		if n.y < 0.80:
			continue
		var bid := biome_manager.sample_biome_id(wx, wz, h)
		if bid == BiomeData.BiomeId.BEACH or bid == BiomeData.BiomeId.LAKE:
			continue

		# Cluster grass naturally into organic patches & roadside borders
		var patch_w := _grass_cluster_weight(wx, wz, rf)
		if rng.randf() > patch_w:
			continue

		var g_list := VegetationConfig.GRASS_WISPY if (bid == BiomeData.BiomeId.CAVE or bid == BiomeData.BiomeId.ABANDONED_AREA) else VegetationConfig.GRASS_COMMON
		var g_path := g_list[rng.randi() % g_list.size()]
		var sc := rng.randf_range(0.28, 0.46) * (0.85 + patch_w * 0.28)
		var sink := 0.05 + (1.0 - n.y) * 0.18
		var g_basis := _slope_aligned_basis(n.lerp(Vector3.UP, 0.65).normalized(), rng.randf() * TAU).scaled(Vector3.ONE * sc)
		var xf := Transform3D(g_basis, Vector3(lx, h - sink, lz))
		_append_batch(multimesh_batches, g_path, "grass", xf, "")

	# 6. Small Rocks, Pebbles & Village Roadside Stones (natural transitions between roads, grass & rocks)
	var pebble_target := int(round(float(veg_config.max_pebbles_per_chunk) * maxf(0.45, dom_data.rock_density + 0.30) * veg_density_mult))
	for i in pebble_target:
		var lx := rng.randf_range(0.8, size - 0.8)
		var lz := rng.randf_range(0.8, size - 0.8)
		var wx := origin_x + lx
		var wz := origin_z + lz
		if _is_inside_village_structure(wx, wz):
			continue
		var h := biome_manager.sample_height(wx, wz)
		if h <= sea_level + 0.05:
			continue
		var n := _sample_terrain_normal(wx, wz, h)
		if n.y < 0.74:
			continue
		var rf := biome_manager.sample_road_factor(wx, wz)
		var bid := biome_manager.sample_biome_id(wx, wz, h)
		var near_road := (rf >= 0.08 and rf <= 0.62)
		var rocky_area := (bid == BiomeData.BiomeId.MOUNTAIN or bid == BiomeData.BiomeId.BEACH or bid == BiomeData.BiomeId.RIVER or bid == BiomeData.BiomeId.ABANDONED_AREA or n.y < 0.90)
		if not near_road and not rocky_area and rng.randf() > 0.24:
			continue

		var p_path := VegetationConfig.PEBBLES[rng.randi() % VegetationConfig.PEBBLES.size()]
		var sc := rng.randf_range(0.65, 1.35)
		if near_road and Vector2(wx - 16.0, wz - 16.0).length() < 34.0 and rng.randf() < 0.28:
			p_path = VegetationConfig.PATH_STONES[rng.randi() % VegetationConfig.PATH_STONES.size()]
			sc = rng.randf_range(0.42, 0.70)
		var p_basis := _slope_aligned_basis(n, rng.randf() * TAU).scaled(Vector3.ONE * sc)
		var xf := Transform3D(p_basis, Vector3(lx, h - 0.025, lz))
		_append_batch(multimesh_batches, p_path, "grass", xf, "")

	# 7. Fallen Leaves, Clovers, Wildflowers & Mushrooms (MultiMesh, grounded & slope-checked)
	var leaf_target := int(round(float(veg_config.max_leaves_per_chunk) * veg_density_mult))
	if dom_biome == BiomeData.BiomeId.DENSE_FOREST or dom_biome == BiomeData.BiomeId.ABANDONED_AREA or not tree_spots.is_empty():
		for i in leaf_target:
			var lx: float
			var lz: float
			if not tree_spots.is_empty() and rng.randf() < 0.65:
				var ts := tree_spots[rng.randi() % tree_spots.size()]
				var ang := rng.randf() * TAU
				var rad := rng.randf_range(0.8, 3.6)
				lx = clampf(ts.x + cos(ang) * rad, 0.6, size - 0.6)
				lz = clampf(ts.y + sin(ang) * rad, 0.6, size - 0.6)
			else:
				lx = rng.randf_range(0.8, size - 0.8)
				lz = rng.randf_range(0.8, size - 0.8)
			var wx := origin_x + lx
			var wz := origin_z + lz
			if _is_inside_village_structure(wx, wz) or biome_manager.sample_road_factor(wx, wz) > 0.55:
				continue
			var h := biome_manager.sample_height(wx, wz)
			if h <= sea_level + 0.35:
				continue
			var n := _sample_terrain_normal(wx, wz, h)
			if n.y < 0.82:
				continue
			var l_path := VegetationConfig.FALLEN_LEAVES[rng.randi() % VegetationConfig.FALLEN_LEAVES.size()]
			var sc := rng.randf_range(0.85, 1.35)
			var l_basis := _slope_aligned_basis(n, rng.randf() * TAU).scaled(Vector3(sc, sc * 0.35, sc))
			var xf := Transform3D(l_basis, Vector3(lx, h + 0.005, lz))
			_append_batch(multimesh_batches, l_path, "grass", xf, "")

	var flw_target := int(round(float(veg_config.max_flowers_per_chunk) * maxf(0.18, dom_data.flower_density) * veg_density_mult))
	for i in flw_target:
		var lx := rng.randf_range(0.8, size - 0.8)
		var lz := rng.randf_range(0.8, size - 0.8)
		var wx := origin_x + lx
		var wz := origin_z + lz
		if _is_inside_village_structure(wx, wz) or biome_manager.sample_road_factor(wx, wz) > 0.42:
			continue
		var h := biome_manager.sample_height(wx, wz)
		if h <= sea_level + 0.35:
			continue
		var n := _sample_terrain_normal(wx, wz, h)
		if n.y < 0.82:
			continue
		var bid := biome_manager.sample_biome_id(wx, wz, h)
		if bid == BiomeData.BiomeId.BEACH or bid == BiomeData.BiomeId.LAKE:
			continue
		var d_path := ""
		var sc := 0.36
		if bid == BiomeData.BiomeId.CAVE:
			d_path = VegetationConfig.MUSHROOMS[rng.randi() % VegetationConfig.MUSHROOMS.size()]
			sc = rng.randf_range(1.0, 1.6)
		else:
			d_path = VegetationConfig.FLOWERS[rng.randi() % VegetationConfig.FLOWERS.size()]
			sc = rng.randf_range(0.24, 0.38)
		var xf := Transform3D(_slope_aligned_basis(n.lerp(Vector3.UP, 0.5).normalized(), rng.randf() * TAU).scaled(Vector3.ONE * sc), Vector3(lx, h - 0.03, lz))
		_append_batch(multimesh_batches, d_path, "grass", xf, "")

	# 8. Distant Landmark Watchtowers & Ancient Ruins (clear of Sanctuary Village, major roads & steep cliffs)
	var center_wx := origin_x + size * 0.5
	var center_wz := origin_z + size * 0.5
	var center_h := biome_manager.sample_height(center_wx, center_wz)
	var center_n := _sample_terrain_normal(center_wx, center_wz, center_h)
	if Vector2(center_wx - 16.0, center_wz - 16.0).length() > 54.0 and biome_manager.sample_road_factor(center_wx, center_wz) < 0.20 and center_n.y >= 0.84:
		if dom_biome == BiomeData.BiomeId.CAVE and center_h > sea_level + 2.5:
			structures.append({
				"kind": "cave_arch",
				"local_pos": Vector3(size * 0.5, center_h - 0.22, size * 0.5),
				"rot_y": rng.randf() * TAU,
			})
		elif dom_biome == BiomeData.BiomeId.ABANDONED_AREA and center_h > sea_level + 1.2:
			structures.append({
				"kind": "castle_keep" if rng.randf() < 0.40 else "abandoned_ruin",
				"local_pos": Vector3(size * 0.5, center_h - 0.12, size * 0.5),
				"rot_y": rng.randf() * TAU,
			})
		elif dom_biome == BiomeData.BiomeId.MOUNTAIN and center_h > sea_level + 6.5 and (absi(cx) + absi(cz)) % 4 == 0:
			structures.append({
				"kind": "castle_keep",
				"local_pos": Vector3(size * 0.5, center_h - 0.12, size * 0.5),
				"rot_y": rng.randf() * TAU,
			})

	return {
		"coord": Vector2i(cx, cz),
		"terrain": terrain_data,
		"multimesh_batches": multimesh_batches,
		"solid_items": solid_items,
		"structures": structures,
	}


func _sample_terrain_normal(wx: float, wz: float, cached_h: float = INF) -> Vector3:
	const EPS := 0.85
	if cached_h != INF:
		var hr := biome_manager.sample_height(wx + EPS, wz)
		var hu := biome_manager.sample_height(wx, wz + EPS)
		return Vector3(cached_h - hr, EPS, cached_h - hu).normalized()
	var hl := biome_manager.sample_height(wx - EPS, wz)
	var hr := biome_manager.sample_height(wx + EPS, wz)
	var hd := biome_manager.sample_height(wx, wz - EPS)
	var hu := biome_manager.sample_height(wx, wz + EPS)
	return Vector3(hl - hr, 2.0 * EPS, hd - hu).normalized()


func _slope_aligned_basis(n: Vector3, yaw: float) -> Basis:
	var up := n.normalized()
	var fwd := Vector3(sin(yaw), 0.0, cos(yaw))
	var right := up.cross(fwd)
	if right.length_squared() < 0.0001:
		right = Vector3.RIGHT
	else:
		right = right.normalized()
	var aligned_fwd := right.cross(up).normalized()
	return Basis(right, up, aligned_fwd)


func _grass_cluster_weight(wx: float, wz: float, road_factor: float) -> float:
	# Organic multi-wave cluster field so grass forms natural tufts & borders around dirt paths
	var w1 := sin(wx * 0.17 + cos(wz * 0.13) * 1.4) * cos(wz * 0.19 - sin(wx * 0.11) * 1.2)
	var w2 := sin(wx * 0.38 - wz * 0.31) * 0.5 + 0.5
	var base := clampf(0.44 + w1 * 0.34 + w2 * 0.24, 0.15, 0.96)
	# Extra grass tufts along dirt road borders (natural road-to-grass transition)
	if road_factor >= 0.06 and road_factor <= 0.36:
		base = clampf(base + 0.28, 0.25, 0.98)
	return base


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


func _is_inside_village_structure(wx: float, wz: float) -> bool:
	if wx < -2.0 or wx > 34.0 or wz < -10.0 or wz > 39.0:
		return false
	var p := Vector2(wx, wz)
	if p.distance_squared_to(Vector2(5.0, 11.5)) < 38.44:
		return true
	if p.distance_squared_to(Vector2(16.0, 6.2)) < 20.25:
		return true
	if p.distance_squared_to(Vector2(26.5, 12.0)) < 25.0:
		return true
	if p.distance_squared_to(Vector2(27.5, 22.0)) < 27.04:
		return true
	if p.distance_squared_to(Vector2(6.0, 24.5)) < 20.25:
		return true
	if p.distance_squared_to(Vector2(16.0, 10.5)) < 10.24:
		return true
	if p.distance_squared_to(Vector2(21.2, 22.8)) < 17.64 or p.distance_squared_to(Vector2(9.2, 17.2)) < 10.24:
		return true
	if p.distance_squared_to(Vector2(16.0, -3.5)) < 23.04 or p.distance_squared_to(Vector2(16.0, 32.5)) < 23.04:
		return true
	return false


func _is_settlement_or_road(wx: float, wz: float) -> bool:
	if wx < -70.0 or wx > 66.0 or wz < -62.0 or wz > 73.0:
		return false
	var p := Vector2(wx, wz)
	if p.distance_squared_to(Vector2(16.0, 16.0)) < 812.25:
		return true
	if p.distance_squared_to(Vector2(-46.0, -44.0)) < 272.25:
		return true
	if p.distance_squared_to(Vector2(46.0, -24.0)) < 210.25:
		return true
	if p.distance_squared_to(Vector2(-58.0, -14.0)) < 90.25 or p.distance_squared_to(Vector2(12.0, 62.0)) < 90.25:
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
