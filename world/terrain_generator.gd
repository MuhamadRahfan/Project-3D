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
		"dominant_biome": dominant_biome,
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
