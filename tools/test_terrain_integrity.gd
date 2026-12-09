extends SceneTree

func _init() -> void:
	print("=== Open World Terrain Integrity Test ===")
	var ok := true
	var bm := BiomeManager.new()
	var tg := TerrainGenerator.new(bm)

	# 1. Check terrain PBR textures load cleanly
	for k in TerrainGenerator.TERRAIN_TEXTURES.keys():
		var path := String(TerrainGenerator.TERRAIN_TEXTURES[k])
		var tex := TerrainGenerator.load_terrain_texture(path)
		if tex == null:
			push_error("Missing/unreadable terrain texture: " + path)
			ok = false
	if ok:
		print("[OK] All %d terrain PBR textures loaded." % TerrainGenerator.TERRAIN_TEXTURES.size())

	# 2. Sample 4096 terrain heights across world bounds & check NaN/Inf + road factor bounds
	var min_h := INF
	var max_h := -INF
	var bad_vals := 0
	for ix in range(-32, 32):
		for iz in range(-32, 32):
			var wx := float(ix) * 6.0
			var wz := float(iz) * 6.0
			var h := bm.sample_height(wx, wz)
			var rf := bm.sample_road_factor(wx, wz)
			if is_nan(h) or is_inf(h) or is_nan(rf) or rf < -0.001 or rf > 1.001:
				bad_vals += 1
			min_h = minf(min_h, h)
			max_h = maxf(max_h, h)
	if bad_vals > 0 or max_h <= min_h:
		push_error("Terrain sampling invalid values=%d min=%.2f max=%.2f" % [bad_vals, min_h, max_h])
		ok = false
	else:
		print("[OK] 4096 world height/road samples finite (range=%.2f..%.2fm)." % [min_h, max_h])

	# 3. Verify chunk build integrity, vertex normals, and chunk-edge seam height match
	var subdiv := 24
	var c0 := tg.build_terrain_data(0, 0, subdiv, 0)
	var c1 := tg.build_terrain_data(1, 0, subdiv, 0)
	var v0: PackedVector3Array = c0["vertices"] as PackedVector3Array
	var n0: PackedVector3Array = c0["normals"] as PackedVector3Array
	var v1: PackedVector3Array = c1["vertices"] as PackedVector3Array
	var row := subdiv + 1
	var max_seam_diff := 0.0
	for iz in range(row):
		var h_right := v0[iz * row + subdiv].y
		var h_left := v1[iz * row + 0].y
		max_seam_diff = maxf(max_seam_diff, absf(h_right - h_left))
	var bad_normals := 0
	for n in n0:
		if is_nan(n.x) or is_nan(n.y) or is_nan(n.z) or n.length() < 0.95 or n.y <= 0.0:
			bad_normals += 1
	if max_seam_diff > 0.001 or bad_normals > 0:
		push_error("Chunk seam/normal check failed! max_seam=%.4f bad_normals=%d" % [max_seam_diff, bad_normals])
		ok = false
	else:
		print("[OK] Chunk mesh seam continuity (diff=%.5f) and normals (%d verts) verified." % [max_seam_diff, v0.size()])

	print("=== Terrain Integrity Test Complete (ok=%s) ===" % str(ok))
	quit(0 if ok else 1)
