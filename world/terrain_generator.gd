class_name TerrainGenerator
extends RefCounted

const TERRAIN_TEXTURES: Dictionary = {
	"tex_grass_alb": "res://assets/textures/terrain/terrain_grass_albedo.png",
	"tex_grass_nrr": "res://assets/textures/terrain/terrain_grass_nrm_rgh.png",
	"tex_soil_alb": "res://assets/textures/terrain/terrain_soil_albedo.png",
	"tex_soil_nrr": "res://assets/textures/terrain/terrain_soil_nrm_rgh.png",
	"tex_road_alb": "res://assets/textures/terrain/terrain_road_albedo.png",
	"tex_road_nrr": "res://assets/textures/terrain/terrain_road_nrm_rgh.png",
	"tex_rock_alb": "res://assets/textures/terrain/terrain_rock_albedo.png",
	"tex_rock_nrr": "res://assets/textures/terrain/terrain_rock_nrm_rgh.png",
}

static var _tex_cache: Dictionary = {}

var biome_manager: BiomeManager = null
var config: TerrainConfig = null


func _init(p_biome_manager: BiomeManager) -> void:
	biome_manager = p_biome_manager
	config = p_biome_manager.config


static func load_terrain_texture(res_path: String) -> Texture2D:
	if _tex_cache.has(res_path):
		return _tex_cache[res_path] as Texture2D
	var tex: Texture2D = null
	if ResourceLoader.exists(res_path):
		tex = ResourceLoader.load(res_path) as Texture2D
	if tex == null:
		var abs_path := ProjectSettings.globalize_path(res_path)
		var img := Image.new()
		if img.load(abs_path) == OK:
			img.generate_mipmaps()
			tex = ImageTexture.create_from_image(img)
	_tex_cache[res_path] = tex
	return tex


static func apply_terrain_textures(mat: ShaderMaterial) -> void:
	if mat == null:
		return
	for param_name in TERRAIN_TEXTURES.keys():
		var t := load_terrain_texture(String(TERRAIN_TEXTURES[param_name]))
		if t != null:
			mat.set_shader_parameter(String(param_name), t)


# Thread-safe pure data builder (never touches SceneTree or GPU objects)
# edge_lod_mask bits: 1=(-Z far), 2=(+Z far), 4=(-X far), 8=(+X far)
func build_terrain_data(cx: int, cz: int, subdivisions: int, edge_lod_mask: int = 0) -> Dictionary:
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
	var uv2s := PackedVector2Array()
	uv2s.resize(vert_count)

	var heights := PackedFloat32Array()
	heights.resize(vert_count)

	var min_h := INF
	var max_h := -INF
	var has_water := false
	var biome_counts: Dictionary = {}

	var pad_row := row + 2
	var pad_heights := PackedFloat32Array()
	pad_heights.resize(pad_row * pad_row)
	for iz_p in range(pad_row):
		var wz_p := origin_z + float(iz_p - 1) * step
		var row_off := iz_p * pad_row
		for ix_p in range(pad_row):
			var wx_p := origin_x + float(ix_p - 1) * step
			pad_heights[row_off + ix_p] = biome_manager.sample_height(wx_p, wz_p)

	var two_step := 2.0 * step
	for iz in range(row):
		var lz := float(iz) * step
		var wz := origin_z + lz
		var p_row_off := (iz + 1) * pad_row + 1
		for ix in range(row):
			var lx := float(ix) * step
			var wx := origin_x + lx
			var idx := iz * row + ix
			var p_idx := p_row_off + ix

			var h := pad_heights[p_idx]
			heights[idx] = h
			if h < min_h:
				min_h = h
			if h > max_h:
				max_h = h
			if h < config.sea_level - 0.05:
				has_water = true

			# World-space finite-difference normal from padded grid guarantees seamless chunk borders
			var h_l := pad_heights[p_idx - 1]
			var h_r := pad_heights[p_idx + 1]
			var h_d := pad_heights[p_idx - pad_row]
			var h_u := pad_heights[p_idx + pad_row]
			var n := Vector3(h_l - h_r, two_step, h_d - h_u).normalized()

			vertices[idx] = Vector3(lx, h, lz)
			normals[idx] = n
			var bid := biome_manager.sample_biome_id(wx, wz, h)
			var splat := biome_manager.sample_surface_splat(wx, wz, h, n, int(bid))
			colors[idx] = splat["color"] as Color
			uvs[idx] = Vector2(float(ix) / float(subdivisions), float(iz) / float(subdivisions))
			uv2s[idx] = Vector2(float(splat["road"]), float(splat["soil"]))

			biome_counts[bid] = int(biome_counts.get(bid, 0)) + 1

	# Stitch odd edge vertices when bordering a 2:1 lower-LOD chunk (eliminates T-junction cracks)
	if edge_lod_mask != 0 and (subdivisions % 2) == 0:
		if (edge_lod_mask & 1) != 0:
			for ix in range(1, subdivisions, 2):
				_snap_midpoint(ix, ix - 1, ix + 1, vertices, normals, colors, uv2s, heights)
		if (edge_lod_mask & 2) != 0:
			var base_z := subdivisions * row
			for ix in range(1, subdivisions, 2):
				_snap_midpoint(base_z + ix, base_z + ix - 1, base_z + ix + 1, vertices, normals, colors, uv2s, heights)
		if (edge_lod_mask & 4) != 0:
			for iz in range(1, subdivisions, 2):
				var idx_l := iz * row
				_snap_midpoint(idx_l, idx_l - row, idx_l + row, vertices, normals, colors, uv2s, heights)
		if (edge_lod_mask & 8) != 0:
			for iz in range(1, subdivisions, 2):
				var idx_r := iz * row + subdivisions
				_snap_midpoint(idx_r, idx_r - row, idx_r + row, vertices, normals, colors, uv2s, heights)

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

			# Adaptive diamond triangulation along smaller height diagonal prevents sawtooth creases on slopes
			var diag_ad := absf(heights[a] - heights[d])
			var diag_bc := absf(heights[b] - heights[c])
			if diag_ad < diag_bc - 0.005 or (absf(diag_ad - diag_bc) <= 0.005 and ((ix + iz) & 1) == 0):
				indices[p] = a
				indices[p + 1] = b
				indices[p + 2] = d
				collision_faces[p] = vertices[a]
				collision_faces[p + 1] = vertices[b]
				collision_faces[p + 2] = vertices[d]
				p += 3

				indices[p] = a
				indices[p + 1] = d
				indices[p + 2] = c
				collision_faces[p] = vertices[a]
				collision_faces[p + 1] = vertices[d]
				collision_faces[p + 2] = vertices[c]
				p += 3
			else:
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

	_append_border_skirts(subdivisions, row, vertices, normals, colors, uvs, uv2s, indices)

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
		"uv2s": uv2s,
		"indices": indices,
		"collision_faces": collision_faces,
		"min_h": min_h,
		"max_h": max_h,
		"has_water": has_water,
		"water": water_data,
		"dominant_biome": dominant_biome,
	}


func _snap_midpoint(
	mid_i: int,
	p_i: int,
	n_i: int,
	vertices: PackedVector3Array,
	normals: PackedVector3Array,
	colors: PackedColorArray,
	uv2s: PackedVector2Array,
	heights: PackedFloat32Array
) -> void:
	var h := (heights[p_i] + heights[n_i]) * 0.5
	heights[mid_i] = h
	var v := vertices[mid_i]
	v.y = h
	vertices[mid_i] = v
	normals[mid_i] = (normals[p_i] + normals[n_i]).normalized()
	colors[mid_i] = colors[p_i].lerp(colors[n_i], 0.5)
	uv2s[mid_i] = uv2s[p_i].lerp(uv2s[n_i], 0.5)


func _append_border_skirts(
	subdivisions: int,
	row: int,
	vertices: PackedVector3Array,
	normals: PackedVector3Array,
	colors: PackedColorArray,
	uvs: PackedVector2Array,
	uv2s: PackedVector2Array,
	indices: PackedInt32Array
) -> void:
	const SKIRT_DROP := 0.55
	var emit_edge := func(edge_top_indices: Array[int], reverse_winding: bool) -> void:
		var base_v := vertices.size()
		for ti in edge_top_indices:
			var v := vertices[ti]
			v.y -= SKIRT_DROP
			vertices.append(v)
			normals.append(normals[ti])
			colors.append(colors[ti])
			uvs.append(uvs[ti])
			uv2s.append(uv2s[ti])
		for i in range(edge_top_indices.size() - 1):
			var t0 := edge_top_indices[i]
			var t1 := edge_top_indices[i + 1]
			var s0 := base_v + i
			var s1 := base_v + i + 1
			if reverse_winding:
				indices.append(t1); indices.append(t0); indices.append(s0)
				indices.append(t1); indices.append(s0); indices.append(s1)
			else:
				indices.append(t0); indices.append(t1); indices.append(s1)
				indices.append(t0); indices.append(s1); indices.append(s0)

	var north: Array[int] = []
	var south: Array[int] = []
	var west: Array[int] = []
	var east: Array[int] = []
	for i in range(row):
		north.append(i)
		south.append(subdivisions * row + i)
		west.append(i * row)
		east.append(i * row + subdivisions)
	emit_edge.call(north, true)
	emit_edge.call(south, false)
	emit_edge.call(west, false)
	emit_edge.call(east, true)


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
	if terrain_data.has("uv2s"):
		arrays[Mesh.ARRAY_TEX_UV2] = terrain_data["uv2s"]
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
