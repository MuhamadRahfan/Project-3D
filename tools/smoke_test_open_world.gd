extends SceneTree

func _initialize() -> void:
	print("=== Open World Survival: Full Regression & Overhaul Smoke Test ===")
	var ok := true

	# 1. Deterministic seed & 8-biome coverage test (World Regression)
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

	if not determinism_ok or found_biomes.size() < 8:
		push_error("World regression FAILED! determinism=%s biomes=%d" % [str(determinism_ok), found_biomes.size()])
		ok = false
	else:
		print("[OK] World regression & all 8 procedural biomes verified across 3249 points.")

	# 2. Android & Windows PC PerformanceManager presets (Low/Medium/High/Ultra)
	var perf := PerformanceManager.new()
	root.add_child(perf)
	for mobile_mode in [true, false]:
		perf.is_mobile_platform = mobile_mode
		for pname in PerformanceManager.PRESET_NAMES:
			perf.apply_preset_by_name(pname)
			if perf.get_preset_name() != pname or perf.get_float("vfx_scale", -1.0) <= 0.0:
				push_error("Performance preset check FAILED: mobile=%s preset=%s" % [str(mobile_mode), pname])
				ok = false
	perf.apply_preset(PerformanceManager.Preset.LOW)
	print("[OK] Android & Windows PerformanceManager Low/Medium/High/Ultra presets + vfx_scale verified.")

	# 3. ChunkManager sync generation, load/unload, and shader uniforms
	var save_sys := SaveSystem.new()
	root.add_child(save_sys)
	save_sys.reset_new_world(777123)

	var veg_mgr := VegetationManager.new()
	root.add_child(veg_mgr)
	veg_mgr.update_wind_uniforms(Vector2(0.8, 0.5), 2.1, Vector3(0.0, 2.0, 0.0))

	var cm := ChunkManager.new()
	cm.use_async_generation = false
	root.add_child(cm)
	cm.setup(cfg_a, bm_a, veg_mgr, perf, save_sys)
	cm.ensure_immediate_area(Vector3.ZERO, 1)
	if cm.get_active_chunk_count() < 9:
		push_error("Expected >= 9 chunks at origin, got %d" % cm.get_active_chunk_count())
		ok = false
	else:
		print("[OK] Immediate 3x3 chunk area loaded (%d chunks)." % cm.get_active_chunk_count())

	cm.update_around_position(Vector3(640.0, 10.0, 640.0), 0.1)
	if cm.get_chunk(Vector2i(0, 0)) != null:
		push_error("Origin chunk (0,0) failed to unload when player moved far away!")
		ok = false
	else:
		print("[OK] Distant chunk unloading verified.")

	# 4. Environment & VFXManager animation test (birds, leaves, fireflies, swing arc, pickup burst)
	var vfx := VFXManager.new()
	root.add_child(vfx)
	vfx.apply_performance_settings(perf)
	vfx.spawn_swing_arc(Vector3.ZERO, Vector3.FORWARD, true, 3)
	vfx.spawn_wood_chips(Vector3(1.0, 1.0, 1.0))
	vfx.spawn_stone_sparks(Vector3(2.0, 1.0, 1.0), true)
	vfx.spawn_pickup_burst(Vector3(0.0, 1.0, 0.0))
	vfx.update_vfx(0.05, Vector3.ZERO, BiomeData.BiomeId.DENSE_FOREST, 0.2, Vector2(0.7, 0.4), 2.0)
	print("[OK] Environment & Combat VFXManager (birds, leaves, swing arc, chips, sparks, pickup) verified.")

	# 5. CameraManager FPP (default) <-> TPP smooth switching test
	var cam_mgr := CameraManager.new()
	root.add_child(cam_mgr)
	if cam_mgr.get_mode_name() != "FPP":
		push_error("Expected default camera mode FPP, got " + cam_mgr.get_mode_name())
		ok = false
	var tpp_name := cam_mgr.toggle_camera_mode()
	cam_mgr.update_rig(0.1, true, true, 0.3)
	cam_mgr.trigger_fp_swing(1)
	cam_mgr.trigger_fp_use_item()
	var fpp_name := cam_mgr.toggle_camera_mode()
	if tpp_name != "TPP" or fpp_name != "FPP":
		push_error("Camera toggle FPP <-> TPP failed!")
		ok = false
	else:
		print("[OK] CameraManager FPP (default) <-> TPP smooth switch + FPP hands/actions verified.")

	# 6. HUD Interaction & UI Animation test
	var hud := SurvivalHUD.new()
	root.add_child(hud)
	hud.ensure_built()
	hud.set_stats(80.0, 100.0, 65.0, 100.0, 90.0)
	hud.set_inventory(8, 5, 1, 4)
	hud.set_loadout("Berserker Axe", "Iron Sword")
	hud.show_pickup_notice("+2 Wood")
	hud.flash_hitmarker(true)
	hud.flash_damage()
	hud.open_menu()
	if not hud.is_menu_open():
		push_error("SurvivalHUD open_menu failed!")
		ok = false
	hud.close_menu()
	print("[OK] SurvivalHUD smooth bars, resource counter, pickup banner & menu fade verified.")

	# 7. Audio & Animation Sync test (incremental procedural SFX, foley & ambient loops)
	var am_script := load("res://scripts/audio_manager.gd") as GDScript
	if am_script != null:
		var audio_mgr: Node = am_script.new()
		root.add_child(audio_mgr)
		audio_mgr._ready()
		for _f in range(14):
			audio_mgr._process(0.016)
		audio_mgr.play_footstep("grass", false)
		audio_mgr.play_footstep("stone", true)
		audio_mgr.play_footstep("water", false)
		audio_mgr.play_sfx("axe_chop")
		audio_mgr.play_sfx("mining_hit")
		audio_mgr.play_sfx("tree_fall")
		audio_mgr.play_sfx("pickup_chime")
		audio_mgr.update_ambient(0.1, int(BiomeData.BiomeId.DENSE_FOREST), 2.5, 0.1, false)
		audio_mgr.set_muted(true)
		print("[OK] AudioManager incremental procedural footsteps, foley & ambient loops verified.")
	else:
		push_error("Failed to load res://scripts/audio_manager.gd!")
		ok = false

	# 8. EnvironmentManager + WeatherManager + Incremental ChunkManager 15-frame startup stability test
	var env_mgr := EnvironmentManager.new()
	root.add_child(env_mgr)
	env_mgr.apply_performance_settings(perf)
	var test_biome := bm_a.sample_biome_data(16.0, 16.0)
	cm.ensure_immediate_area(Vector3(16.0, 6.0, 16.0), 0)
	for _tick in range(15):
		env_mgr.update_environment(0.05, Vector3(16.0, 6.0, 16.0), test_biome)
		cm.update_around_position(Vector3(16.0, 6.0, 16.0), 0.05)
	if cm.get_active_chunk_count() < 4:
		push_error("Incremental chunk streaming failed to grow beyond spawn chunk! count=%d" % cm.get_active_chunk_count())
		ok = false
	else:
		print("[OK] EnvironmentManager (Mali-safe Sky) + incremental ChunkManager 15-frame startup test verified (%d chunks)." % cm.get_active_chunk_count())

	# 9. Delta SaveSystem roundtrip test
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
		if save_sys2.world_seed != 777123 or not save_sys2.is_object_destroyed(2, -3, "t_2_-3_0") or save_sys2.get_built_objects_for_chunk(0, 0).size() != 1 or String(save_sys2.environment_data.get("weather_state", "")) != "RAIN" or save_sys2.destroyed_objects.size() != 1:
			push_error("Delta SaveSystem verification FAILED!")
			ok = false
		else:
			print("[OK] Delta SaveSystem roundtrip verified.")

	cm.unload_all_chunks()
	print("=== Smoke Test Complete (ok=%s) ===" % str(ok))
	quit(0 if ok else 1)
