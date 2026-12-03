class_name TerrainGenerator
extends RefCounted

var biome_manager: BiomeManager = null
var config: TerrainConfig = null


func _init(p_biome_manager: BiomeManager) -> void:
	biome_manager = p_biome_manager
	config = p_biome_manager.config


# Thread-safe pure data builder (never touches SceneTree or GPU objects)
func build_terrain_data(cx: int, cz: int, subdivisions: int) -> Dictionary:
	var size := config.chunk_size
	var origin_x := float(cx) * size
	var origin_z := float(cz) * size
	var step := size / float(subdivisions)
	var row := subdivisions + 1
	var vert_count := row * row

	var vertices := PackedVector3Array()
	vertices.resize(vert_count)
	var normals := PackedVector3Array()
	normals.resize(vert_count)
	var colors := PackedColorArray()
	colors.resize(vert_count)
	var uvs := PackedVector2Array()
	uvs.resize(vert_count)

	var heights := PackedFloat32Array()
	heights.resize(vert_count)

	var min_h := INF
	var max_h := -INF
	var has_water := false
	var biome_counts: Dictionary = {}

	var eps := maxf(0.45, step * 0.45)

	for iz in range(row):
		var lz := float(iz) * step
		var wz := origin_z + lz
		for ix in range(row):
			var lx := float(ix) * step
			var wx := origin_x + lx
			var idx := iz * row + ix

			var h := biome_manager.sample_height(wx, wz)
			heights[idx] = h
			if h < min_h:
				min_h = h
			if h > max_h:
				max_h = h
			if h < config.sea_level - 0.05:
				has_water = true

			# World-space finite-difference normal guarantees seamless chunk borders
			var h_l := biome_manager.sample_height(wx - eps, wz)
			var h_r := biome_manager.sample_height(wx + eps, wz)
			var h_d := biome_manager.sample_height(wx, wz - eps)
			var h_u := biome_manager.sample_height(wx, wz + eps)
			var n := Vector3(h_l - h_r, 2.0 * eps, h_d - h_u).normalized()

			vertices[idx] = Vector3(lx, h, lz)
			normals[idx] = n
			colors[idx] = biome_manager.sample_surface_color(wx, wz, h, n)
			uvs[idx] = Vector2(float(ix) / float(subdivisions), float(iz) / float(subdivisions))

			var bid := biome_manager.sample_biome_id(wx, wz, h)
			biome_counts[bid] = int(biome_counts.get(bid, 0)) + 1

	var tri_count := subdivisions * subdivisions * 2
	var indices := PackedInt32Array()
	indices.resize(tri_count * 3)
	var collision_faces := PackedVector3Array()
	collision_faces.resize(tri_count * 3)

	var p := 0
	for iz in range(subdivisions):
		for ix in range(subdivisions):
			var a := iz * row + ix
			var b := a + 1
			var c := (iz + 1) * row + ix
			var d := c + 1

			indices[p] = a
			indices[p + 1] = b
			indices[p + 2] = c
			collision_faces[p] = vertices[a]
			collision_faces[p + 1] = vertices[b]
			collision_faces[p + 2] = vertices[c]
			p += 3

			indices[p] = b
			indices[p + 1] = d
			indices[p + 2] = c
			collision_faces[p] = vertices[b]
			collision_faces[p + 1] = vertices[d]
			collision_faces[p + 2] = vertices[c]
			p += 3

	var dominant_biome := BiomeData.BiomeId.GRASSLAND
	var best_cnt := -1
	for bid_v in biome_counts.keys():
		var cnt: int = int(biome_counts[bid_v])
		if cnt > best_cnt:
			best_cnt = cnt
			dominant_biome = bid_v as BiomeData.BiomeId

	var water_data: Dictionary = {}
	if has_water:
		water_data = _build_water_mesh_data(origin_x, origin_z, step, subdivisions, heights)

	return {
		"vertices": vertices,
		"normals": normals,
		"colors": colors,
		"uvs": uvs,
		"indices": indices,
		"collision_faces": collision_faces,
		"min_h": min_h,
		"max_h": max_h,
		"has_water": has_water,
		"water": water_data,
		"dominant_biome": dominant_biome,
	}


func _build_water_mesh_data(
	origin_x: float,
	origin_z: float,
	step: float,
	subdivisions: int,
	heights: PackedFloat32Array
) -> Dictionary:
	var row := subdivisions + 1
	var sea := config.sea_level
	var shore_margin := sea + 0.65

	# Sparse cell mask: only emit quads covering water + 1-cell shoreline tuck
	var active_indices := PackedInt32Array()
	var vert_remap := PackedInt32Array()
	vert_remap.resize(row * row)
	vert_remap.fill(-1)

	var w_verts := PackedVector3Array()
	var w_norms := PackedVector3Array()
	var w_cols := PackedColorArray()
	var w_uvs := PackedVector2Array()
	var w_uv2s := PackedVector2Array()

	for iz in range(subdivisions):
		for ix in range(subdivisions):
			var a := iz * row + ix
			var b := a + 1
			var c := (iz + 1) * row + ix
			var d := c + 1
			if heights[a] >= shore_margin and heights[b] >= shore_margin and heights[c] >= shore_margin and heights[d] >= shore_margin:
				continue

			var corners: Array[int] = [a, b, c, d]
			for ci in corners:
				if vert_remap[ci] == -1:
					var vx := ci % row
					var vz := ci / row
					var lx := float(vx) * step
					var lz := float(vz) * step
					var wx := origin_x + lx
					var wz := origin_z + lz
					var h := heights[ci]
					var raw_depth := maxf(0.0, sea - h)
					var depth_norm := clampf(raw_depth / 4.8, 0.0, 1.0)
					var shore_prox := clampf(1.0 - raw_depth / 1.15, 0.0, 1.0)
					var river_mask := biome_manager.sample_river_mask(wx, wz)
					var wave_damp := clampf(raw_depth / 0.85, 0.0, 1.0)
					var flow := biome_manager.sample_river_flow(wx, wz)

					vert_remap[ci] = w_verts.size()
					w_verts.append(Vector3(lx, sea, lz))
					w_norms.append(Vector3.UP)
					w_cols.append(Color(depth_norm, shore_prox, river_mask, wave_damp))
					w_uvs.append(Vector2(float(vx) / float(subdivisions), float(vz) / float(subdivisions)))
					w_uv2s.append(flow)

			var ra := vert_remap[a]
			var rb := vert_remap[b]
			var rc := vert_remap[c]
			var rd := vert_remap[d]
			active_indices.append(ra)
			active_indices.append(rb)
			active_indices.append(rc)
			active_indices.append(rb)
			active_indices.append(rd)
			active_indices.append(rc)

	return {
		"vertices": w_verts,
		"normals": w_norms,
		"colors": w_cols,
		"uvs": w_uvs,
		"uv2s": w_uv2s,
		"indices": active_indices,
	}


static func create_array_mesh(terrain_data: Dictionary) -> ArrayMesh:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = terrain_data["vertices"]
	arrays[Mesh.ARRAY_NORMAL] = terrain_data["normals"]
	arrays[Mesh.ARRAY_COLOR] = terrain_data["colors"]
	arrays[Mesh.ARRAY_TEX_UV] = terrain_data["uvs"]
	arrays[Mesh.ARRAY_INDEX] = terrain_data["indices"]

	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


static func create_water_mesh(terrain_data: Dictionary) -> ArrayMesh:
	var wdata: Dictionary = terrain_data.get("water", {}) as Dictionary
	if wdata.is_empty():
		return null
	var verts: PackedVector3Array = wdata["vertices"] as PackedVector3Array
	if verts.is_empty():
		return null
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = wdata["normals"]
	arrays[Mesh.ARRAY_COLOR] = wdata["colors"]
	arrays[Mesh.ARRAY_TEX_UV] = wdata["uvs"]
	arrays[Mesh.ARRAY_TEX_UV2] = wdata["uv2s"]
	arrays[Mesh.ARRAY_INDEX] = wdata["indices"]

	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
