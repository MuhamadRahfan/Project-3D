extends SceneTree

func _initialize() -> void:
	print("=== Open World Survival: Headless Smoke Test ===")
	var ok := true

	# 1. Deterministic seed & 8-biome coverage test
	var cfg_a := TerrainConfig.new()
	cfg_a.world_seed = 777123
	var bm_a := BiomeManager.new(cfg_a)

	var cfg_b := TerrainConfig.new()
	cfg_b.world_seed = 777123
	var bm_b := BiomeManager.new(cfg_b)

	var found_biomes: Dictionary = {}
	var determinism_ok := true
	for gz in range(-28, 29):
		for gx in range(-28, 29):
			var wx := float(gx) * 14.0
			var wz := float(gz) * 14.0
			var ha := bm_a.sample_height(wx, wz)
			var hb := bm_b.sample_height(wx, wz)
			if absf(ha - hb) > 0.0001:
				determinism_ok = false
			var ba := bm_a.sample_biome_id(wx, wz, ha)
			var bb := bm_b.sample_biome_id(wx, wz, hb)
			if ba != bb:
				determinism_ok = false
			found_biomes[int(ba)] = true

	if not determinism_ok:
		push_error("Seed determinism check FAILED!")
		ok = false
	else:
		print("[OK] Deterministic seed verified across 3249 sample points.")

	print("[INFO] Distinct biomes discovered: %d / 8" % found_biomes.size())
	if found_biomes.size() < 8:
		push_error("Expected all 8 biomes, found only %d" % found_biomes.size())
		ok = false
	else:
		print("[OK] All 8 procedural biomes verified!")

	# 2. ChunkManager sync generation, load/unload, and PerformanceManager presets
	var perf := PerformanceManager.new()
	root.add_child(perf)
	for pname in PerformanceManager.PRESET_NAMES:
		perf.apply_preset_by_name(pname)
		if perf.get_preset_name() != pname:
			push_error("Performance preset mismatch: " + pname)
			ok = false
	perf.apply_preset(PerformanceManager.Preset.LOW)
	print("[OK] PerformanceManager Low/Medium/High/Ultra presets verified.")

	var save_sys := SaveSystem.new()
	root.add_child(save_sys)
	save_sys.reset_new_world(777123)

	var veg_mgr := VegetationManager.new()
	root.add_child(veg_mgr)

	var cm := ChunkManager.new()
	cm.use_async_generation = false
	root.add_child(cm)
	cm.setup(cfg_a, bm_a, veg_mgr, perf, save_sys)

	cm.ensure_immediate_area(Vector3.ZERO, 1)
	var loaded_origin := cm.get_active_chunk_count()
	if loaded_origin < 9:
		push_error("Expected >= 9 chunks at origin, got %d" % loaded_origin)
		ok = false
	else:
		print("[OK] Immediate 3x3 chunk area loaded (%d chunks)." % loaded_origin)

	# Move far away and verify unloading of old chunks
	cm.update_around_position(Vector3(640.0, 10.0, 640.0), 0.1)
	if cm.get_chunk(Vector2i(0, 0)) != null:
		push_error("Origin chunk (0,0) failed to unload when player moved far away!")
		ok = false
	else:
		print("[OK] Distant chunk unloading verified.")

	# 3. CameraManager FPP default & TPP toggle check
	var cam_mgr := CameraManager.new()
	root.add_child(cam_mgr)
	if cam_mgr.get_mode_name() != "FPP":
		push_error("Expected default camera mode FPP, got " + cam_mgr.get_mode_name())
		ok = false
	var tpp_name := cam_mgr.toggle_camera_mode()
	var fpp_name := cam_mgr.toggle_camera_mode()
	if tpp_name != "TPP" or fpp_name != "FPP":
		push_error("Camera toggle FPP <-> TPP failed!")
		ok = false
	else:
		print("[OK] CameraManager FPP (default) <-> TPP toggle verified.")

	# 4. Delta SaveSystem roundtrip test
	var test_save_path := "user://smoke_test_world_save.json"
	save_sys.mark_object_destroyed(2, -3, "t_2_-3_0")
	save_sys.add_built_object(0, 0, "campfire", Vector3(4.0, 2.0, -3.0), 1.2)
	save_sys.player_data["pos"] = [12.5, 4.0, -8.5]
	save_sys.environment_data["weather_state"] = "RAIN"
	if not save_sys.save_world(test_save_path):
		push_error("SaveSystem.save_world failed!")
		ok = false

	var save_sys2 := SaveSystem.new()
	root.add_child(save_sys2)
	if not save_sys2.load_world(test_save_path):
		push_error("SaveSystem.load_world failed!")
		ok = false
	else:
		if save_sys2.world_seed != 777123:
			push_error("Loaded world_seed mismatch!")
			ok = false
		if not save_sys2.is_object_destroyed(2, -3, "t_2_-3_0"):
			push_error("Destroyed object delta not persisted!")
			ok = false
		if save_sys2.get_built_objects_for_chunk(0, 0).size() != 1:
			push_error("Built object delta not persisted!")
			ok = false
		if String(save_sys2.environment_data.get("weather_state", "")) != "RAIN":
			push_error("Weather state not persisted!")
			ok = false
		if save_sys2.destroyed_objects.size() != 1:
			push_error("Untouched chunks should not be stored in destroyed_objects!")
			ok = false
		print("[OK] Delta SaveSystem roundtrip verified (seed, destroyed, built, weather, untouched chunks omitted).")

	cm.unload_all_chunks()
	print("=== Smoke Test Complete (ok=%s) ===" % str(ok))
	quit(0 if ok else 1)
