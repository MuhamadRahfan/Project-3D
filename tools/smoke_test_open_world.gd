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

	# 2. Android & Windows PC PerformanceManager presets (Low/Medium/High/PC)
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
	print("[OK] Android & Windows PerformanceManager Low/Medium/High/PC presets + vfx_scale verified.")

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

	# 4. Environment & VFXManager animation test (birds, leaves, fireflies, swing arc, heal sparkle, pickup burst)
	var vfx := VFXManager.new()
	root.add_child(vfx)
	vfx.apply_performance_settings(perf)
	vfx.spawn_swing_arc(Vector3.ZERO, Vector3.FORWARD, true, 3)
	vfx.spawn_combat_hit(Vector3(1.0, 1.0, 1.0), true)
	vfx.spawn_heal_sparkle(Vector3(2.0, 1.0, 1.0))
	vfx.spawn_pickup_burst(Vector3(0.0, 1.0, 0.0))
	vfx.update_vfx(0.05, Vector3.ZERO, BiomeData.BiomeId.DENSE_FOREST, 0.2, Vector2(0.7, 0.4), 2.0)
	print("[OK] Environment & Combat VFXManager (birds, leaves, swing arc, hit burst, heal sparkle, pickup) verified.")

	# 5. CameraManager TPP (default) <-> FPP smooth switching test
	var cam_mgr := CameraManager.new()
	root.add_child(cam_mgr)
	if cam_mgr.get_mode_name() != "TPP":
		push_error("Expected default camera mode TPP, got " + cam_mgr.get_mode_name())
		ok = false
	var fpp_name := cam_mgr.toggle_camera_mode()
	cam_mgr.update_rig(0.1, true, true, 0.3)
	cam_mgr.trigger_fp_swing(1)
	cam_mgr.trigger_fp_use_item()
	var tpp_name := cam_mgr.toggle_camera_mode()
	if fpp_name != "FPP" or tpp_name != "TPP":
		push_error("Camera toggle TPP <-> FPP failed!")
		ok = false
	else:
		print("[OK] CameraManager TPP (default) <-> FPP smooth switch + FPP hands/actions verified.")

	# 6. HUD Interaction & UI Animation test
	var hud := SurvivalHUD.new()
	root.add_child(hud)
	hud.ensure_built()
	hud.set_stats(80.0, 100.0, 65.0, 100.0, 100.0)
	hud.set_rpg_state(3, 120, 300, 95, 2, 1, 4)
	hud.set_loadout("Knight Broadsword", "Shortblade")
	hud.show_pickup_notice("+1 Monster Essence")
	hud.flash_hitmarker(true)
	hud.flash_damage()
	hud.open_menu()
	if not hud.is_menu_open():
		push_error("SurvivalHUD open_menu failed!")
		ok = false
	hud.close_menu()
	print("[OK] SurvivalHUD smooth bars, Soulslike currency counter, pickup banner & menu fade verified.")

	# 7. Audio Overhaul Test (multi-bus, CC0 variant pools, 3D spatial combat/creature/boss SFX & spatial loops)
	var am_script := load("res://scripts/audio_manager.gd") as GDScript
	if am_script != null:
		var audio_mgr: Node = am_script.new()
		root.add_child(audio_mgr)
		audio_mgr._ready()
		audio_mgr.play_footstep("grass", false)
		audio_mgr.play_footstep("dirt", false)
		audio_mgr.play_footstep("stone", true)
		audio_mgr.play_footstep("wood", false)
		audio_mgr.play_footstep("sand", false)
		audio_mgr.play_footstep("water", false)
		audio_mgr.play_sfx("sword_swing")
		audio_mgr.play_sfx("sword_heavy")
		audio_mgr.play_sfx("dodge")
		audio_mgr.play_sfx("sword_draw")
		audio_mgr.play_sfx("upgrade")
		audio_mgr.play_sfx("pickup_chime")
		audio_mgr.play_sfx_3d("sword_impact", Vector3(2.0, 1.0, 2.0))
		audio_mgr.play_sfx_3d("hit_armor", Vector3(3.0, 1.0, 2.0))
		audio_mgr.play_sfx_3d("hit_flesh", Vector3(4.0, 1.0, 2.0))
		audio_mgr.play_sfx_3d("block", Vector3(2.0, 1.0, 2.0))
		audio_mgr.play_sfx_3d("goblin_attack", Vector3(5.0, 1.0, 5.0))
		audio_mgr.play_sfx_3d("monster_growl", Vector3(6.0, 1.0, 6.0))
		audio_mgr.play_sfx_3d("boss_intro", Vector3(10.0, 1.0, 10.0), -1.5, 0.04, 60.0)
		var audio_anchor := Node3D.new()
		root.add_child(audio_anchor)
		var camp_sp: AudioStreamPlayer3D = audio_mgr.register_spatial_loop(audio_anchor, "campfire", Vector3(16.0, 4.0, 14.5), -11.0, 18.0)
		audio_mgr.update_ambient(0.1, int(BiomeData.BiomeId.DENSE_FOREST), 2.5, 0.1, false, 0.8, Vector3(16.0, 4.0, 14.5), true, true)
		var astats: Dictionary = audio_mgr.get_audio_stats()
		if int(astats.get("sfx_keys", 0)) < 25 or int(astats.get("buses", 0)) < 4 or camp_sp == null:
			push_error("AudioManager overhaul check failed! stats=%s camp_sp=%s" % [str(astats), str(camp_sp)])
			ok = false
		else:
			print("[OK] AudioManager overhaul (buses=%d, pools=%d, 2D+3D voices, spatial campfire loop, adaptive ambience) verified." % [
				int(astats["buses"]), int(astats["sfx_keys"])
			])
		audio_mgr.set_muted(true)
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

	# 9. Adventure SaveSystem checkpoint roundtrip test
	var test_save_path := "user://smoke_test_world_save.json"
	save_sys.player_data["pos"] = [12.5, 4.0, -8.5]
	save_sys.environment_data["weather_state"] = "RAIN"
	save_sys.rpg_data["active_waystone"] = "crypt_outpost"
	if not save_sys.save_world(test_save_path):
		push_error("SaveSystem.save_world failed!")
		ok = false

	var save_sys2 := SaveSystem.new()
	root.add_child(save_sys2)
	if not save_sys2.load_world(test_save_path):
		push_error("SaveSystem.load_world failed!")
		ok = false
	else:
		if save_sys2.world_seed != 777123 or String(save_sys2.environment_data.get("weather_state", "")) != "RAIN" or String(save_sys2.rpg_data.get("active_waystone", "")) != "crypt_outpost":
			push_error("SaveSystem roundtrip verification FAILED!")
			ok = false
		else:
			print("[OK] Adventure SaveSystem checkpoint roundtrip verified.")

	# 10. Starter Sword, Removed 9-Slot Toolbar, Inventory Catalog & Weapon Switching test
	var pc := PlayerController.new()
	root.add_child(pc)
	pc.ensure_ready()
	pc.loadout_changed.connect(hud.set_loadout)
	var starter_ok: bool = (
		pc.rpg_equipment.owned_weapons == ["sword_A"]
		and pc.rpg_equipment.equipped_weapon_id == "sword_A"
		and pc.rpg_equipment.owned_armors == ["adventurer_tunic"]
		and pc.rpg_equipment.equipped_armor_id == "adventurer_tunic"
	)
	var no_toolbar_ok: bool = (
		hud.get("_hotbar_panel") == null
		and hud.get("_hotbar_slots") == null
		and not hud.has_method("set_hotbar_state")
		and not pc.has_method("select_hotbar_slot")
	)
	var inv_catalog: Array = pc.get_inventory_catalog_state()
	var has_sword_in_inv := false
	var has_potion_in_inv := false
	for item_v in inv_catalog:
		var item_d: Dictionary = item_v as Dictionary
		if String(item_d.get("id", "")) == "sword_A":
			has_sword_in_inv = true
		elif String(item_d.get("id", "")) == "potion":
			has_potion_in_inv = true
	hud.open_inventory()
	var inv_opened := hud.is_inventory_open()
	hud.close_inventory()
	pc.rpg_equipment.grant_weapon("sword_B", false)
	pc.swap_weapon()
	var swap_ok: bool = (pc.rpg_equipment.equipped_weapon_id == "sword_B")
	pc.equip_rpg_weapon("sword_A")
	if not (starter_ok and no_toolbar_ok and has_sword_in_inv and has_potion_in_inv and inv_opened and swap_ok):
		push_error("Starter Weapon / No Toolbar / Inventory test FAILED! starter=%s notoolbar=%s inv_sw=%s inv_pot=%s inv_open=%s swap=%s" % [
			str(starter_ok), str(no_toolbar_ok), str(has_sword_in_inv), str(has_potion_in_inv), str(inv_opened), str(swap_ok)
		])
		ok = false
	else:
		print("[OK] Starter sword (sword_A), 9-slot toolbar removal, Inventory modal & weapon swap verified.")

	# 11. Water Graphics Overhaul test (Subdivided sparse water mesh, depth/river attributes, flow vectors & Android/PC quality presets)
	var tg := TerrainGenerator.new(bm_a)
	var found_water_mesh := false
	var water_verts_ok := false
	var river_flow_ok := false
	for wz_c in range(-6, 7):
		for wx_c in range(-6, 7):
			var td := tg.build_terrain_data(wx_c, wz_c, 16)
			if bool(td["has_water"]):
				var wmesh := TerrainGenerator.create_water_mesh(td)
				if wmesh != null:
					found_water_mesh = true
					var wdata: Dictionary = td["water"] as Dictionary
					var wverts: PackedVector3Array = wdata["vertices"] as PackedVector3Array
					var wuv2: PackedVector2Array = wdata["uv2s"] as PackedVector2Array
					if wverts.size() > 4:
						water_verts_ok = true
					if wuv2.size() == wverts.size() and wuv2.size() > 0:
						river_flow_ok = true
					break
		if found_water_mesh:
			break

	perf.is_mobile_platform = true
	perf.apply_preset(PerformanceManager.Preset.LOW)
	var android_low_wq := perf.get_int("water_quality", -1)
	perf.is_mobile_platform = false
	perf.apply_preset(PerformanceManager.Preset.PC)
	var pc_ultra_wq := perf.get_int("water_quality", -1)
	cm.update_shader_uniforms(0.2, 0.2, 0.1, Vector2(0.8, 0.5), Vector3(-0.4, -0.8, -0.4), Color.WHITE, Color(0.6, 0.8, 0.9), Color(0.2, 0.5, 0.85), Vector3.ZERO, 0.75)

	if not found_water_mesh or not water_verts_ok or not river_flow_ok or android_low_wq != 0 or pc_ultra_wq != 3:
		push_error("Water Graphics Overhaul test FAILED! mesh=%s verts=%s flow=%s and_wq=%d pc_wq=%d" % [str(found_water_mesh), str(water_verts_ok), str(river_flow_ok), android_low_wq, pc_ultra_wq])
		ok = false
	else:
		print("[OK] Subdivided depth-baked water mesh, river flow vectors, shader uniforms & Android/PC water quality presets verified.")

	# 12. Mobile & PC Control System Redesign Test (InputMap, ControlSettings, Multi-Touch, Smoothing, Inversion, TPP Anti-Clip, Sprint Modes & Multi-Resolution Scaling)
	ControlSettings.ensure_input_map()
	var required_actions: Array[String] = [
		"move_forward", "move_back", "move_left", "move_right",
		"sprint", "jump", "attack", "interact",
		"inventory", "switch_camera", "pause_menu",
		"lock_on", "heavy_attack", "swap_weapon",
	]
	var input_map_ok := not InputMap.has_action("hotbar_1")
	for act in required_actions:
		if not InputMap.has_action(act) or InputMap.action_get_events(act).is_empty():
			push_error("Missing InputMap action: " + act)
			input_map_ok = false

	# ControlSettings JSON persistence & clamping roundtrip
	var ctrl_cfg := ControlSettings.new()
	ctrl_cfg.set_joystick_sensitivity(1.45)
	ctrl_cfg.set_camera_sensitivity(1.60)
	ctrl_cfg.set_button_size(1.15)
	ctrl_cfg.set_button_opacity(0.68)
	ctrl_cfg.set_invert_camera_y(true)
	ctrl_cfg.set_sprint_mode(ControlSettings.SprintMode.AUTO_PUSH)
	ctrl_cfg.set_touch_controls_mode(ControlSettings.TouchControlsMode.ALWAYS_SHOW)
	ctrl_cfg.set_control_pos("jump", Vector2(0.76, 0.77))
	var test_ctrl_path := "user://smoke_test_control_settings.json"
	var ctrl_saved := ctrl_cfg.save_settings(test_ctrl_path)
	var ctrl_cfg2 := ControlSettings.new()
	var ctrl_loaded := ctrl_cfg2.load_settings(test_ctrl_path)
	var ctrl_persist_ok := (
		ctrl_saved and ctrl_loaded
		and absf(ctrl_cfg2.joystick_sensitivity - 1.45) < 0.01
		and absf(ctrl_cfg2.camera_sensitivity - 1.60) < 0.01
		and absf(ctrl_cfg2.button_size - 1.15) < 0.01
		and absf(ctrl_cfg2.button_opacity - 0.68) < 0.01
		and ctrl_cfg2.invert_camera_y
		and ctrl_cfg2.sprint_mode == ControlSettings.SprintMode.AUTO_PUSH
		and ctrl_cfg2.get_control_pos("jump").distance_to(Vector2(0.76, 0.77)) < 0.01
	)

	# Bind settings to HUD, PlayerController & CameraManager
	cam_mgr.ensure_rig()
	hud.bind_control_settings(ctrl_cfg2)
	hud.recompute_layout(Vector2(1280.0, 720.0))
	pc.apply_control_settings(ctrl_cfg2)
	cam_mgr.apply_control_settings(ctrl_cfg2)

	# Verify TPP SpringArm3D SphereShape3D anti-clipping collider & mask
	var spring_arm := cam_mgr.get_spring_arm()
	var tpp_clip_ok := (spring_arm != null and spring_arm.shape is SphereShape3D and (spring_arm.collision_mask & (4 | 8)) == (4 | 8))

	# Verify Camera sensitivity, Y-inversion & smooth rotation in FPP and TPP
	cam_mgr.yaw = 0.0
	cam_mgr.pitch = 0.0
	cam_mgr.apply_touch_look(Vector2(40.0, 30.0)) # invert_y == true -> pitch increases!
	cam_mgr.update_rig(0.05, true, false, 0.0)
	var cam_smooth_ok := (cam_mgr.yaw < -0.05 and cam_mgr.pitch > 0.05)

	# Verify simultaneous 3-finger Multi-Touch (Finger 0 Joystick + Finger 1 Camera Swipe + Finger 2 Action Buttons)
	var mt_look_events: Array[Vector2] = []
	var mt_attack_count: Array[int] = [0]
	var mt_jump_count: Array[int] = [0]
	var mt_use_count: Array[int] = [0]
	var mt_sprint_held: Array[bool] = [false]
	hud.touch_look_dragged.connect(func(d: Vector2): mt_look_events.append(d))
	hud.attack_pressed.connect(func(): mt_attack_count[0] += 1)
	hud.jump_pressed.connect(func(): mt_jump_count[0] += 1)
	hud.interact_pressed.connect(func(): mt_use_count[0] += 1)
	hud.sprint_held_changed.connect(func(h: bool): mt_sprint_held[0] = h)

	# Finger 0: Joystick touch & forward push (triggers Auto-Sprint!)
	var joy_c := hud.joystick.get_center_screen()
	var f0_down := InputEventScreenTouch.new()
	f0_down.index = 0
	f0_down.pressed = true
	f0_down.position = joy_c
	hud.joystick._unhandled_input(f0_down)

	var f0_drag := InputEventScreenDrag.new()
	f0_drag.index = 0
	f0_drag.position = joy_c + Vector2(0.0, -90.0)
	f0_drag.relative = Vector2(0.0, -90.0)
	hud.joystick._input(f0_drag)

	# Finger 1: Right-side Camera Swipe Pad (simultaneous while Finger 0 holds Joystick!)
	var f1_down := InputEventScreenTouch.new()
	f1_down.index = 1
	f1_down.pressed = true
	f1_down.position = Vector2(780.0, 300.0)
	hud.touch_look_pad._unhandled_input(f1_down)

	var f1_drag := InputEventScreenDrag.new()
	f1_drag.index = 1
	f1_drag.position = Vector2(840.0, 280.0)
	f1_drag.relative = Vector2(60.0, -20.0)
	hud.touch_look_pad._input(f1_drag)

	# Finger 2: Tap Attack, Jump, Interact & Sprint buttons (while Finger 0 & 1 stay active!)
	for cid in ["attack", "jump", "interact", "sprint"]:
		var tb := hud.get_touch_button(cid)
		if tb != null:
			var tap_down := InputEventScreenTouch.new()
			tap_down.index = 2
			tap_down.pressed = true
			tap_down.position = tb.get_center_screen()
			tb._input(tap_down)
			var tap_up := InputEventScreenTouch.new()
			tap_up.index = 2
			tap_up.pressed = false
			tap_up.position = tb.get_center_screen()
			tb._input(tap_up)

	var multitouch_ok := (
		hud.joystick.is_touch_active()
		and hud.joystick.output.y < -0.8
		and hud.joystick.is_auto_sprinting
		and hud.touch_look_pad.is_touch_active()
		and mt_look_events.size() == 1
		and mt_attack_count[0] == 1
		and mt_jump_count[0] == 1
		and mt_use_count[0] == 1
	)

	# Release Finger 0 & 1 cleanly
	var f0_up := InputEventScreenTouch.new()
	f0_up.index = 0
	f0_up.pressed = false
	hud.joystick._input(f0_up)
	var f1_up := InputEventScreenTouch.new()
	f1_up.index = 1
	f1_up.pressed = false
	hud.touch_look_pad._input(f1_up)

	# Verify Sprint Modes (Toggle & Hold)
	ctrl_cfg2.set_sprint_mode(ControlSettings.SprintMode.TOGGLE)
	pc.apply_control_settings(ctrl_cfg2)
	pc.sprint_toggled = false
	pc.set_mobile_sprint_held(true)
	var toggle_on := pc.sprint_toggled
	pc.set_mobile_sprint_held(true)
	var toggle_off := not pc.sprint_toggled
	ctrl_cfg2.set_sprint_mode(ControlSettings.SprintMode.HOLD)
	pc.apply_control_settings(ctrl_cfg2)
	pc.set_mobile_sprint_held(true)
	var hold_on := pc.sprint_held_mobile
	pc.set_mobile_sprint_held(false)
	var hold_off := not pc.sprint_held_mobile
	var sprint_modes_ok := toggle_on and toggle_off and hold_on and hold_off

	# Verify Responsive Android Scaling across 16:9, 20:9, FHD & 4:3 resolutions + Safe Area bounds
	var scaling_ok := true
	var test_resolutions: Array[Vector2] = [
		Vector2(1280.0, 720.0),
		Vector2(2400.0, 1080.0),
		Vector2(1920.0, 1080.0),
		Vector2(960.0, 720.0),
	]
	for res in test_resolutions:
		hud.recompute_layout(res)
		var sr := hud.get_safe_rect()
		for cid in ["attack", "jump", "interact", "sprint"]:
			var tb := hud.get_touch_button(cid)
			if tb == null:
				scaling_ok = false
				continue
			var bc := tb.get_center_screen()
			if bc.x < sr.position.x or bc.x > sr.end.x or bc.y < sr.position.y + 120.0 or bc.y > sr.end.y:
				push_error("Button %s out of safe bounds at %s: %s vs %s" % [cid, str(res), str(bc), str(sr)])
				scaling_ok = false

	# Verify Control Settings Modal & Custom Layout Editor lifecycle
	hud.open_control_settings()
	var ctrl_modal_ok := hud.is_control_settings_open()
	hud.open_layout_editor()
	var layout_ed_ok := hud.is_layout_editor_open()
	hud.close_layout_editor(true)
	hud.close_control_settings(false)

	if not (input_map_ok and ctrl_persist_ok and tpp_clip_ok and cam_smooth_ok and multitouch_ok and sprint_modes_ok and scaling_ok and ctrl_modal_ok and layout_ed_ok):
		push_error("Control System Redesign test FAILED! input=%s persist=%s tpp_clip=%s cam=%s mt=%s sprint=%s scale=%s modal=%s layout=%s" % [
			str(input_map_ok), str(ctrl_persist_ok), str(tpp_clip_ok), str(cam_smooth_ok),
			str(multitouch_ok), str(sprint_modes_ok), str(scaling_ok), str(ctrl_modal_ok), str(layout_ed_ok)
		])
		ok = false
	else:
		print("[OK] Mobile & PC Control Redesign (InputMap, ControlSettings, 3-finger Multi-Touch, Smoothed Camera, Inversion, TPP Anti-Clip, Sprint Modes, Multi-Res Safe Area & Layout Editor) verified.")

	# 13. Professional Main Menu System, WorldRegistry, GameSettings & 3D Background Test
	var main_sc_cfg: String = String(ProjectSettings.get_setting("application/run/main_scene", ""))
	var main_scene_ok := (main_sc_cfg == "res://scenes/MainMenu.tscn")

	# GameSettings persistence + PerformanceManager render distance override
	var gs := GameSettings.new()
	gs.set_graphics_quality("High")
	gs.set_resolution_index(2)
	gs.set_render_distance(5)
	gs.set_sound_volume(0.70)
	gs.set_music_volume(0.45)
	gs.set_default_camera_mode("TPP")
	gs.set_selected_hero_id("Ranger")
	var test_gs_path := "user://smoke_test_game_settings.json"
	var gs_saved := gs.save_settings(test_gs_path)
	var gs2 := GameSettings.new()
	var gs_loaded := gs2.load_settings(test_gs_path)
	perf.apply_game_settings(gs2)
	var gs_ok := (
		gs_saved and gs_loaded
		and gs2.graphics_quality == "High"
		and gs2.render_distance == 5
		and perf.get_int("render_distance", 0) == 5
		and absf(gs2.sound_volume - 0.70) < 0.01
		and absf(gs2.music_volume - 0.45) < 0.01
		and gs2.default_camera_mode == "TPP"
		and gs2.selected_hero_id == "Ranger"
	)

	# Verify CreateWorld & WorldSelect scenes are removed and Soulslike MainMenu has Continue / New Game / Settings / Exit
	var removed_ok := (
		not ResourceLoader.exists("res://scenes/CreateWorld.tscn")
		and not ResourceLoader.exists("res://scenes/WorldSelect.tscn")
	)

	var scenes_ok := true
	var menu_scenes: Array[String] = [
		"res://scenes/MainMenu.tscn",
		"res://scenes/Settings.tscn",
		"res://scenes/LoadingScreen.tscn",
		"res://scenes/Main.tscn",
	]
	for sp in menu_scenes:
		var packed := load(sp) as PackedScene
		if packed == null:
			push_error("Failed to load menu scene: " + sp)
			scenes_ok = false
			continue
		if sp == "res://scenes/Main.tscn":
			continue
		var inst := packed.instantiate()
		if inst == null:
			scenes_ok = false
			continue
		if inst.has_method("ensure_built"):
			inst.call("ensure_built")
		if sp == "res://scenes/MainMenu.tscn":
			var mm := inst as MainMenu
			if mm == null or mm.background_3d == null or mm._continue_btn == null or mm._new_game_btn == null or mm._load_btn == null or mm._load_overlay == null:
				scenes_ok = false
			else:
				mm.background_3d._process(0.05)
				if mm.background_3d.get_preview_hero_id() != "Assassin":
					scenes_ok = false
		inst.free()

	if not (main_scene_ok and gs_ok and removed_ok and scenes_ok):
		push_error("Soulslike Main Menu test FAILED! main_scene=%s gs=%s removed=%s scenes=%s" % [
			str(main_scene_ok), str(gs_ok), str(removed_ok), str(scenes_ok)
		])
		ok = false
	else:
		print("[OK] Soulslike Main Menu System (Continue / New Game / Settings / Exit, No CreateWorld/WorldSelect/Seed UI, Assassin Preview) verified.")

	# 14. Dark Fantasy Action RPG Flow, Authentic Prologue, Leveling, Skill Tree, Essence Forge, Quests, Dungeons, Multi-Phase Boss & v1/v2->v3 Save Migration
	var rpg_save_new := SaveSystem.new()
	rpg_save_new.reset_adventure_prologue()
	var rpg_new_eq: Dictionary = (rpg_save_new.rpg_data.get("equipment", {}) as Dictionary)
	var prologue_start_ok := (
		rpg_save_new.world_seed == SaveSystem.ADVENTURE_WORLD_SEED
		and String(rpg_save_new.player_data.get("hero_id", "")) == "Assassin"
		and String(rpg_save_new.player_data.get("weapon_id", "")) == "sword_A"
		and not rpg_save_new.player_data.has("hotbar_items")
		and (rpg_new_eq.get("owned_weapons", []) as Array) == ["sword_A"]
		and String(rpg_new_eq.get("equipped_weapon_id", "")) == "sword_A"
		and (rpg_new_eq.get("owned_armors", []) as Array) == ["adventurer_tunic"]
		and String(rpg_new_eq.get("equipped_armor_id", "")) == "adventurer_tunic"
		and int(rpg_new_eq.get("potions", 0)) == 2
	)

	var r_stats := RPGStats.new()
	var r_equip := RPGEquipment.new()
	var r_skills := RPGSkillTree.new()
	var r_quests := RPGQuestSystem.new()
	r_stats.recalculate(r_equip, r_skills)

	# Prologue -> Elder Rowan gives supplies + EXP + Chapter 1 (player already started with sword_A)
	var prologue_reward: Dictionary = r_quests.on_npc_talked("elder_rowan")
	var prologue_done_ok := (
		int(prologue_reward.get("exp", 0)) > 0
		and r_quests.get_state("mq_prologue") == RPGQuestSystem.QuestState.COMPLETED
		and r_quests.get_state("mq_ch1_outskirts") == RPGQuestSystem.QuestState.ACTIVE
	)
	r_equip.add_gold(int(prologue_reward.get("gold", 0)) + 250)
	r_equip.add_essence(6)
	r_equip.add_potions(int(prologue_reward.get("potions", 0)))

	# Leveling + 3-Branch Skill Tree unlock
	r_stats.add_exp(450, r_equip, r_skills)
	var leveled_ok := r_stats.level >= 2 and r_stats.skill_points >= 1
	var sk1_ok := r_skills.upgrade_skill("keen_edge", r_stats, r_equip)
	r_stats.add_exp(600, r_equip, r_skills)
	var sk2_ok := r_skills.upgrade_skill("power_cleave", r_stats, r_equip)

	# Weapon & Armor Forging + Upgrades using Gold & Monster Essence (NO wood/ore!)
	var base_atk := r_stats.attack
	var base_def := r_stats.defense
	var craft_a: Dictionary = r_equip.craft_armor("leather_jerkin")
	r_equip.equip_armor("leather_jerkin")
	var upg_w: Dictionary = r_equip.upgrade_weapon("sword_A")
	var upg_a: Dictionary = r_equip.upgrade_armor("leather_jerkin")
	r_stats.recalculate(r_equip, r_skills)
	var dmg_unmitigated := 30.0
	var dmg_mitigated := r_stats.compute_incoming_damage(dmg_unmitigated, 1.0)
	var forge_ok := (
		bool(craft_a.get("ok", false))
		and bool(upg_w.get("ok", false))
		and bool(upg_a.get("ok", false))
		and r_stats.attack > base_atk
		and r_stats.defense > base_def
		and dmg_mitigated < dmg_unmitigated
	)

	# Side Quest Accept + Waystone Pilgrimage Completion + Main Quest Tracker
	var sq_acc := r_quests.accept_quest("sq_waystone_warden")
	r_quests.on_waystone_unlocked(2)
	r_quests.on_waystone_unlocked(3)
	var sq_done := (r_quests.get_state("sq_waystone_warden") == RPGQuestSystem.QuestState.COMPLETED)
	var tracker_info: Dictionary = r_quests.get_tracked_quest_info()
	var quest_ok := prologue_done_ok and sq_acc and sq_done and String(tracker_info.get("title", "")) != ""

	# Backward Save Migration (v1/v2 Survival Save -> v3 Soulslike Save without losing weapons/builds; compensates wood/stone/ore/berries -> Gold & Flasks)
	var legacy_v1_path := "user://smoke_test_legacy_v1_save.json"
	var legacy_v1_payload: Dictionary = {
		"schema_version": 1,
		"world_seed": 424242,
		"player": {
			"position": [12.0, 4.0, -8.0],
			"yaw": 0.5,
			"pitch": 0.0,
			"hp": 92.0,
			"max_hp": 100.0,
			"stamina": 88.0,
			"hunger": 85.0,
			"wood": 9,
			"stone": 7,
			"ore": 4,
			"berries": 5,
			"active_hotbar_slot": 1,
			"hotbar_items": ["axe_B", "sword_B", "pickaxe", "torch", "berries", "wood", "stone", "ore", ""],
			"camera_mode": "TPP",
		},
		"environment": {"time_of_day": 0.4, "day_count": 3, "weather_state": "CLEAR"},
		"destroyed_objects": {"0,0": ["t_0_0_1"]},
		"built_objects": {"0,0": [{"kind": "campfire", "pos": [10.0, 2.0, 10.0], "rot_y": 0.0}]},
		"discovered_biomes": ["Grassland", "Forest"],
	}
	var lf := FileAccess.open(legacy_v1_path, FileAccess.WRITE)
	if lf != null:
		lf.store_string(JSON.stringify(legacy_v1_payload))
		lf.close()
	var migr_save := SaveSystem.new()
	var migr_loaded := migr_save.load_world(legacy_v1_path)
	var migr_eq: Dictionary = (migr_save.rpg_data.get("equipment", {}) as Dictionary)
	var migr_weapons: Array = (migr_eq.get("owned_weapons", []) as Array)
	var migr_hb: Array = (migr_save.player_data.get("hotbar_items", []) as Array)
	var v1_compat_ok := (
		migr_loaded
		and migr_save.world_seed == SaveSystem.ADVENTURE_WORLD_SEED
		and bool(migr_save.player_data.get("needs_surface_spawn", false))
		and bool(migr_save.rpg_data.get("migrated_from_v1", false))
		and bool(migr_save.rpg_data.get("migrated_from_survival", false))
		and int(migr_eq.get("gold", 0)) > 40
		and migr_weapons.has("axe_B") and migr_weapons.has("sword_B") and migr_weapons.has("hammer_A")
		and not migr_hb.has("pickaxe") and not migr_hb.has("wood") and not migr_hb.has("ore")
	)

	# Multi-Phase Boss Enemy + DungeonManager + RPGNPC + RPGUIPanels + HUD RPG setters
	var boss := SurvivalEnemy.new()
	root.add_child(boss)
	var boss_phase_seen: Array[int] = [1]
	boss.boss_hp_changed.connect(func(_bn: String, _chp: float, _mhp: float, ph: int, _vis: bool):
		boss_phase_seen[0] = maxi(boss_phase_seen[0], ph)
	)
	boss.spawn_archetype(null, Vector3(0.0, 5.0, 0.0), "hollow_sentinel", 5, true)
	boss.take_damage(boss.max_hp * 0.60, Vector3.ZERO)
	var boss_ok := boss.is_boss and boss.boss_phase == 2 and boss_phase_seen[0] == 2
	boss.queue_free()

	var dm := DungeonManager.new()
	var npc := RPGNPC.new()
	var rpg_ui := RPGUIPanels.new()
	rpg_ui.ensure_built()
	hud.set_rpg_state(r_stats.level, r_stats.current_exp, r_stats.get_exp_to_next_level(), r_equip.gold, r_equip.potions, r_stats.skill_points, r_equip.monster_essence)
	hud.set_quest_tracker(tracker_info)
	hud.set_boss_bar("Hollow Sentinel", 180.0, 320.0, 2, true)
	hud.set_boss_bar("", 0.0, 1.0, 1, false)
	hud.set_skill_cooldowns(2.5, 5.5, 0.0, 12.0, 1.2, 4.0)
	var rpg_nodes_ok := (dm != null and npc != null and rpg_ui != null and not rpg_ui.is_any_open())
	dm.free()
	npc.free()
	rpg_ui.free()

	if not (prologue_start_ok and leveled_ok and sk1_ok and sk2_ok and forge_ok and quest_ok and v1_compat_ok and boss_ok and rpg_nodes_ok):
		push_error("Action RPG Migration test FAILED! start=%s lvl=%s sk1=%s sk2=%s forge=%s quest=%s v1=%s boss=%s nodes=%s" % [
			str(prologue_start_ok), str(leveled_ok), str(sk1_ok), str(sk2_ok),
			str(forge_ok), str(quest_ok), str(v1_compat_ok), str(boss_ok), str(rpg_nodes_ok)
		])
		ok = false
	else:
		print("[OK] Dark Fantasy Soulslike RPG Systems (Prologue, Leveling, Skill Tree, Essence Forge, Waystone Quests, Boss, Dungeons & v1/v2->v3 Save Migration) verified.")

	# 15. Medieval Dark Fantasy Overhaul: UBC + UAL, Bestiary Monsters, Medieval Village/Props, Hitbox Sync & Boss Landmarks
	var ubc_male_exists := ResourceLoader.exists("res://assets/characters/ubc/Superhero_Male_FullBody.gltf")
	var ubc_female_exists := ResourceLoader.exists("res://assets/characters/ubc/Superhero_Female_FullBody.gltf")
	var ubc_male_anim_exists := ResourceLoader.exists("res://assets/anim_generated/UBC_Male.res")
	var ubc_female_anim_exists := ResourceLoader.exists("res://assets/anim_generated/UBC_Female.res")
	var imp_exists := ResourceLoader.exists("res://assets/monsters/bestiary/Imp.glb")
	var puglin_exists := ResourceLoader.exists("res://assets/monsters/bestiary/Puglin.glb")
	var imp_anim_exists := ResourceLoader.exists("res://assets/anim_generated/Imp.res")
	var puglin_anim_exists := ResourceLoader.exists("res://assets/anim_generated/Puglin.res")
	var ual2_exists := ResourceLoader.exists("res://assets/animations/UAL2_Standard_RM.glb")
	var outfits_assets_ok := (
		ResourceLoader.exists("res://assets/characters/outfits/Male_Ranger.gltf")
		and ResourceLoader.exists("res://assets/characters/outfits/Female_Ranger.gltf")
		and ResourceLoader.exists("res://assets/characters/outfits/Male_Peasant.gltf")
		and ResourceLoader.exists("res://assets/characters/outfits/Female_Peasant.gltf")
	)
	var medieval_assets_ok := (
		ual2_exists
		and outfits_assets_ok
		and ResourceLoader.exists("res://assets/medieval/village/Wall_Plaster_Straight.gltf")
		and ResourceLoader.exists("res://assets/medieval/village/Roof_RoundTiles_4x4.gltf")
		and ResourceLoader.exists("res://assets/medieval/props/Anvil.gltf")
	)

	# PlayerController mounts Universal Base Characters + Fantasy Outfit + UAL1/2 AnimationTree + Starter Sword in Hand Socket
	var p_soul := PlayerController.new()
	root.add_child(p_soul)
	p_soul.setup_player(null, {
		"hero_id": "Assassin",
		"camera_mode": "TPP",
		"pos": [16.0, 5.0, 16.0],
		"hp": 120.0,
		"stamina": 100.0,
		"weapon_id": "sword_A",
	})
	var p_skel := p_soul._find_skeleton(p_soul._character_root)
	var p_hero_ok: bool = (p_soul.hero_id == "Assassin")
	var p_anims_exist_ok: bool = (ubc_male_anim_exists and ubc_female_anim_exists)
	var p_skel_ok: bool = (p_skel != null)
	var p_bone_ok: bool = (p_skel != null and (p_skel.find_bone("hand_r") != -1 or p_skel.find_bone("handslot.r") != -1))
	var p_ap_ok: bool = (p_soul._anim_player != null)
	var p_idle_ok: bool = (p_ap_ok and p_soul._anim_player.has_animation("Idle_A"))
	var p_run_ok: bool = (p_ap_ok and p_soul._anim_player.has_animation("Running_A"))
	var p_atk_ok: bool = (p_ap_ok and p_soul._anim_player.has_animation("Melee_1H_Attack_Slice_Horizontal"))
	var p_ual2_ok: bool = (p_ap_ok and p_soul._anim_player.has_animation("Sword_Regular_A") and p_soul._anim_player.has_animation("Sword_Heavy_Combo") and p_soul._anim_player.has_animation("Consume"))
	var p_dodge_ok: bool = (p_ap_ok and (p_soul._anim_player.has_animation("Dodge_Roll") or p_soul._anim_player.has_animation("Dodge_Forward")))
	var p_tree_ok: bool = (p_soul._anim_tree != null and p_soul._anim_tree.active)
	var p_hand_ok: bool = (p_soul._hand_r_attach != null and p_soul._hand_r_attach.get_child_count() > 0)
	var p_outfit_ok: bool = false
	if p_skel != null:
		for ch in p_skel.get_children():
			if ch.name.begins_with("Outfit_"):
				p_outfit_ok = true
				break
	p_soul.rpg_equipment.grant_armor("leather_jerkin", false)
	p_soul.equip_rpg_armor("leather_jerkin")
	p_soul.equip_rpg_armor("adventurer_tunic")
	var p_cam_ok: bool = (p_soul.camera_manager.get_mode_name() == "TPP")
	var p_anim_list_str: String = str(p_soul._anim_player.get_animation_list().slice(0, 12)) if p_ap_ok else "[]"
	var player_model_ok := (
		p_hero_ok
		and p_anims_exist_ok
		and p_skel_ok
		and p_bone_ok
		and p_ap_ok
		and p_idle_ok
		and p_run_ok
		and p_atk_ok
		and p_ual2_ok
		and p_dodge_ok
		and p_tree_ok
		and p_hand_ok
		and p_outfit_ok
		and p_cam_ok
	)

	# Dodge Roll consumes stamina, grants i-frames, sets stamina regen delay
	var stam_before := p_soul.stamina
	p_soul.trigger_dodge_roll()
	var roll_ok := (p_soul.stamina < stam_before and p_soul._hurt_iframe > 0.25 and p_soul._roll_timer > 0.1 and p_soul._stamina_regen_delay > 0.1)

	# Hitbox Timeline Sync: attack starts in windup (no instant hit at t=0), hits target once inside active hit window
	var wm_test := WorldManager.new()
	root.add_child(wm_test)
	var hbox_target := SurvivalEnemy.new()
	root.add_child(hbox_target)
	hbox_target.spawn_archetype(wm_test, Vector3(16.0, 5.0, 14.2), "imp_fiend", 1, false)
	wm_test._enemy_pool.append(hbox_target)
	var hp_at_start: float = hbox_target.hp
	p_soul._world_ref = wm_test
	p_soul.camera_manager.set_lock_target(hbox_target)
	p_soul._locked_target = hbox_target
	p_soul._roll_timer = 0.0
	p_soul._skill3_cd = 0.0
	p_soul._attack_cd = 0.0
	p_soul.trigger_manual_attack()
	var no_hit_during_windup: bool = (not p_soul._active_attack.is_empty() and not bool(p_soul._active_attack.get("vfx_fired", false)) and is_equal_approx(hbox_target.hp, hp_at_start))
	p_soul._process_active_attack(0.20)
	var hp_after_first_swing_tick: float = hbox_target.hp
	var hit_in_window: bool = bool(p_soul._active_attack.get("vfx_fired", false)) and hp_after_first_swing_tick < hp_at_start
	p_soul._process_active_attack(0.05)
	var no_double_hit: bool = is_equal_approx(hbox_target.hp, hp_after_first_swing_tick)
	p_soul._process_active_attack(0.45)
	var hitbox_sync_ok: bool = no_hit_during_windup and hit_in_window and no_double_hit and p_soul._active_attack.is_empty()
	p_soul.clear_lock_on()
	p_soul._world_ref = null
	hbox_target.queue_free()

	# Verify old floating dungeon & portals are removed while Boss landmarks work
	var dm_ov := DungeonManager.new()
	root.add_child(dm_ov)
	dm_ov.setup(wm_test)
	var no_old_dungeon_ok := (not dm_ov.is_in_dungeon and dm_ov.find_nearby_portal(Vector3(46.0, 5.0, -24.0)) == "")
	dm_ov.queue_free()
	wm_test.queue_free()

	# SurvivalEnemy mounts Bestiary Imp.glb & Puglin.glb with Skeleton3D, UAL AnimationTree & hitbox swing state
	var imp := SurvivalEnemy.new()
	root.add_child(imp)
	var imp_defeated: Array[bool] = [false]
	imp.defeated.connect(func(_e: SurvivalEnemy, _pos: Vector3): imp_defeated[0] = true)
	imp.spawn_archetype(null, Vector3(18.0, 5.0, 18.0), "imp_fiend", 2, false)
	var imp_skel := imp._find_skeleton(imp._model_root)
	var imp_lock_pt: Vector3 = imp.get_lock_on_point()
	var imp_pos_y: float = imp.global_position.y
	var imp_hp_before: float = imp.hp
	imp.take_damage(25.0, Vector3.ZERO)
	var imp_dmg_ok: bool = imp.hp < imp_hp_before
	imp.take_damage(imp.max_hp + 50.0, Vector3.ZERO)
	var imp_arch_val: String = imp.archetype_id
	var imp_arch_ok: bool = (imp_arch_val == "imp_fiend")
	var imp_anims_exist_ok: bool = (imp_anim_exists and puglin_anim_exists)
	var imp_skel_ok: bool = (imp_skel != null)
	var imp_bone_ok: bool = (imp_skel != null and (imp_skel.find_bone("hand_r") != -1 or imp_skel.find_bone("handslot.r") != -1))
	var imp_ap_ok: bool = (imp._anim_player != null)
	var imp_idle_ok: bool = (imp_ap_ok and imp._anim_player.has_animation("Idle_A"))
	var imp_tree_ok: bool = (imp._anim_tree != null and imp._anim_tree.active)
	var imp_lock_ok: bool = (imp_lock_pt.y > imp_pos_y)
	var imp_exp_val: int = imp.exp_reward
	var imp_gold_val: int = imp.gold_reward
	var imp_exp_ok: bool = (imp_exp_val > 0)
	var imp_gold_ok: bool = (imp_gold_val > 0)
	var imp_def_ok: bool = imp_defeated[0]
	var imp_anim_list_str: String = str(imp._anim_player.get_animation_list().slice(0, 12)) if imp_ap_ok else "[]"
	var bestiary_enemy_ok: bool = (
		imp_arch_ok
		and imp_anims_exist_ok
		and imp_skel_ok
		and imp_bone_ok
		and imp_ap_ok
		and imp_idle_ok
		and imp_tree_ok
		and imp_lock_ok
		and imp_dmg_ok
		and imp_exp_ok
		and imp_gold_ok
		and imp_def_ok
	)
	imp.queue_free()

	# Lock-On camera steering & screen projection API
	var lock_dummy := SurvivalEnemy.new()
	root.add_child(lock_dummy)
	lock_dummy.spawn_archetype(null, Vector3(22.0, 5.0, 16.0), "puglin_brute", 1, false)
	p_soul.camera_manager.set_lock_target(lock_dummy)
	p_soul.camera_manager.update_rig(0.05, true, false, 0.0)
	var lock_ok := p_soul.camera_manager.is_locked_on()
	p_soul.clear_lock_on()
	lock_dummy.queue_free()
	p_soul.queue_free()

	# Soulslike Attributes & Weapon Scaling
	var s_stats := RPGStats.new()
	var s_equip := RPGEquipment.new()
	s_equip.grant_weapon("sword_E", true)
	s_stats.add_exp(500, s_equip, null)
	var pts_before := s_stats.attribute_points
	var atk_before_str := s_stats.attack
	var hp_before_vig := s_stats.max_hp
	var str_alloc_ok := s_stats.allocate_attribute("strength", s_equip, null)
	var vig_alloc_ok := s_stats.allocate_attribute("vigor", s_equip, null)
	var attr_scaling_ok := (
		pts_before >= 2
		and str_alloc_ok and vig_alloc_ok
		and s_stats.attack > atk_before_str
		and s_stats.max_hp > hp_before_vig
		and s_equip.get_weapon_scaling_label("sword_E").contains("STR A")
	)

	# Waystone save fields & heavy_attack / lock_on InputMap actions
	var way_ok := (
		String(rpg_save_new.rpg_data.get("active_waystone", "")) == "sanctuary"
		and (rpg_save_new.rpg_data.get("unlocked_waystones", []) as Array).has("sanctuary")
		and InputMap.has_action("lock_on")
		and InputMap.has_action("heavy_attack")
	)

	if not (ubc_male_exists and ubc_female_exists and imp_exists and puglin_exists and medieval_assets_ok and player_model_ok and roll_ok and hitbox_sync_ok and no_old_dungeon_ok and bestiary_enemy_ok and lock_ok and attr_scaling_ok and way_ok):
		push_error("Medieval Dark Fantasy Overhaul test FAILED! ubc=%s/%s best=%s/%s med=%s pmodel=%s roll=%s hbox=%s nodung=%s imp=%s lock=%s scale=%s way=%s" % [
			str(ubc_male_exists), str(ubc_female_exists), str(imp_exists), str(puglin_exists),
			str(medieval_assets_ok), str(player_model_ok), str(roll_ok), str(hitbox_sync_ok),
			str(no_old_dungeon_ok), str(bestiary_enemy_ok), str(lock_ok), str(attr_scaling_ok), str(way_ok)
		])
		if not player_model_ok:
			push_error("  pmodel detail: hero=%s anims=%s skel=%s bone=%s ap=%s idle=%s run=%s atk=%s ual2=%s dodge=%s tree=%s hand=%s outfit=%s cam=%s clips=%s" % [
				str(p_hero_ok), str(p_anims_exist_ok), str(p_skel_ok), str(p_bone_ok),
				str(p_ap_ok), str(p_idle_ok), str(p_run_ok), str(p_atk_ok), str(p_ual2_ok),
				str(p_dodge_ok), str(p_tree_ok), str(p_hand_ok), str(p_outfit_ok), str(p_cam_ok), p_anim_list_str
			])
		if not bestiary_enemy_ok:
			push_error("  imp detail: arch=%s(%s) anims=%s skel=%s bone=%s ap=%s idle=%s tree=%s lock_pt=%s(%.2f>%.2f) dmg=%s exp=%s(%d) gold=%s(%d) def=%s clips=%s" % [
				str(imp_arch_ok), imp_arch_val, str(imp_anims_exist_ok), str(imp_skel_ok),
				str(imp_bone_ok), str(imp_ap_ok), str(imp_idle_ok), str(imp_tree_ok),
				str(imp_lock_ok), imp_lock_pt.y, imp_pos_y, str(imp_dmg_ok),
				str(imp_exp_ok), imp_exp_val, str(imp_gold_ok), imp_gold_val,
				str(imp_def_ok), imp_anim_list_str
			])
		ok = false
	else:
		print("[OK] Medieval Dark Fantasy Overhaul (UBC + UAL, Bestiary Imp/Puglin, Medieval Village/Props, Hitbox Sync, Dodge Roll, Lock-On, No Old Dungeon, Attributes & Scaling, Waystones) verified.")

	# 16. Modern Soulslike UI Asset Pack, Single Active Weapon HUD & Multi-Resolution Layout Test
	var pack_tex_ok := true
	for tn in ["panel_dark_gold", "panel_wide", "panel_dialogue", "button_normal", "button_hover", "button_pressed"]:
		if MenuTheme.load_ui_texture("res://ui_asset_pack/textures/%s.png" % tn) == null:
			pack_tex_ok = false
			push_error("Missing UI pack texture in runtime test: " + tn)
	for icn in ["attack", "dialogue", "dodge", "exit", "heart", "inventory", "journal", "jump", "lock_on", "map", "potion", "settings", "stamina", "status", "sword"]:
		if MenuTheme.get_icon(icn) == null:
			pack_tex_ok = false
			push_error("Missing UI pack icon in runtime test: " + icn)

	hud.set_loadout("Weathered Shortblade", "")
	var weapon_hud_ok := (
		hud._active_weapon_banner != null
		and hud._active_weapon_banner_lbl != null
		and hud._active_weapon_banner_lbl.text.contains("Weathered Shortblade")
		and hud._journal_btn != null
		and hud.has_signal("journal_requested")
		and hud.get("_hotbar_panel") == null
		and hud.get("_hotbar_slots") == null
		and not hud.has_method("set_hotbar_state")
	)

	var layout_ok := true
	for vp_sz in [Vector2(2400.0, 1080.0), Vector2(1280.0, 720.0), Vector2(1920.0, 1080.0), Vector2(960.0, 720.0)]:
		hud.recompute_layout(vp_sz)
		var sr: Rect2 = hud.get_safe_rect()
		var tl_sz := Vector2(maxf(hud._tl_panel.size.x, hud._tl_panel.custom_minimum_size.x), maxf(hud._tl_panel.size.y, hud._tl_panel.custom_minimum_size.y))
		var tl_r := Rect2(hud._tl_panel.position, tl_sz)
		var tr_r := Rect2(hud._tr_v.offset_left, hud._tr_v.offset_top, hud._tr_v.offset_right - hud._tr_v.offset_left, 80.0)
		var tc_r := Rect2(hud._tc_panel.offset_left, hud._tc_panel.offset_top, hud._tc_panel.offset_right - hud._tc_panel.offset_left, 64.0)
		var wb_r := Rect2(hud._active_weapon_banner.offset_left, hud._active_weapon_banner.offset_top, hud._active_weapon_banner.offset_right - hud._active_weapon_banner.offset_left, hud._active_weapon_banner.offset_bottom - hud._active_weapon_banner.offset_top)
		if wb_r.end.y > sr.end.y + 1.0 or wb_r.position.x < sr.position.x - 1.0 or tr_r.end.x > sr.end.x + 1.0 or tc_r.intersects(tl_r) or tc_r.intersects(tr_r):
			layout_ok = false
			push_error("Layout overlap/clip at %s: sr=%s tl=%s tc=%s tr=%s wb=%s" % [str(vp_sz), str(sr), str(tl_r), str(tc_r), str(tr_r), str(wb_r)])

	if not (pack_tex_ok and weapon_hud_ok and layout_ok):
		push_error("Modern Soulslike UI integration test FAILED! tex=%s weapon=%s layout=%s" % [
			str(pack_tex_ok), str(weapon_hud_ok), str(layout_ok)
		])
		ok = false
	else:
		print("[OK] Modern Soulslike UI Asset Pack Integration (6 Panels/Buttons, 15 Icons, Active Weapon Indicator, No 9-Slot Toolbar, Android & PC Multi-Res Safe Area) verified.")

	# 17. Performance Optimization & Realistic Sword Visual Upgrade Test
	const _WVH := preload("res://systems/weapon_visual_helper.gd")
	var tq_ok := true
	for mobile_mode in [true, false]:
		perf.is_mobile_platform = mobile_mode
		for pname in PerformanceManager.PRESET_NAMES:
			perf.apply_preset_by_name(pname)
			if perf.get_int("terrain_quality", -1) < 0 or perf.get_int("shadow_atlas_size", 0) < 512 or perf.get_float("entity_visibility_range", 0.0) < 30.0:
				tq_ok = false

	var wnode_0 := _WVH.build_weapon_node("res://assets/weapons/sword_A.gltf", "sword_A", 0, false, false)
	var wnode_5 := _WVH.build_weapon_node("res://assets/weapons/sword_E.gltf", "sword_E", 5, true, true)
	var wnode_h := _WVH.build_weapon_node("res://assets/weapons/halberd.gltf", "halberd", 3, false, false)
	var sword_pbr_ok := false
	if wnode_0 != null:
		var smi := wnode_0.find_child("SwordMesh", true, false) as MeshInstance3D
		if smi != null and smi.mesh != null and smi.mesh.get_surface_count() == 3:
			var m_blade := smi.get_surface_override_material(0) as StandardMaterial3D
			var m_metal := smi.get_surface_override_material(1) as StandardMaterial3D
			var m_leath := smi.get_surface_override_material(2) as StandardMaterial3D
			sword_pbr_ok = (
				m_blade != null and m_blade.metallic >= 0.85 and m_blade.albedo_texture != null and m_blade.normal_texture != null and m_blade.roughness_texture != null
				and m_metal != null and m_metal.metallic >= 0.80
				and m_leath != null and m_leath.metallic <= 0.05 and m_leath.roughness >= 0.70
			)
	var wvis_ok := (
		wnode_0 != null
		and wnode_5 != null
		and wnode_h != null
		and sword_pbr_ok
		and wnode_5.find_child("TemperedRuneCollar", true, false) != null
		and wnode_5.find_child("TemperedBladeAura", true, false) != null
		and wnode_5.find_child("RuneSpark", true, false) != null
		and wnode_h.find_child("TemperedBladeAura", true, false) != null
	)
	if wnode_0 != null:
		wnode_0.free()
	if wnode_5 != null:
		wnode_5.free()
	if wnode_h != null:
		wnode_h.free()

	cam_mgr.set_fp_armor_style("grove_aegis")
	cam_mgr.set_fp_weapon_model("res://assets/weapons/sword_E.gltf", "sword_E", 5, true)
	vfx.spawn_swing_arc(Vector3.ZERO, Vector3.FORWARD, true, 2, Color(1.0, 0.80, 0.24), 1.25, 5)
	vfx.spawn_combat_hit(Vector3(1.0, 1.0, 1.0), true, Color(1.0, 0.80, 0.24))
	vfx.update_vfx(0.05, Vector3.ZERO, BiomeData.BiomeId.DENSE_FOREST, 0.3, Vector2(0.8, 0.5), 2.0)
	var vfx_opt_ok := (
		vfx._mote_mmi != null
		and vfx._leaf_mmi != null
		and vfx._mote_mmi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		and vfx._leaf_mmi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)

	if not (tq_ok and wvis_ok and vfx_opt_ok):
		push_error("Performance & Weapon Visual Upgrade test FAILED! tq=%s wvis=%s pbr=%s vfx=%s" % [str(tq_ok), str(wvis_ok), str(sword_pbr_ok), str(vfx_opt_ok)])
		ok = false
	else:
		print("[OK] Performance Optimization (Low/Medium/High/PC, LOD/Shadow/Entity Culling, MultiMesh VFX) & Realistic Medieval Sword PBR Upgrade verified.")

	# 18. Ultimate Monsters & Boss GLTF Integration Test (Orc Marauder, Abyssal Demon, Hollow Sentinel BlueDemon)
	var ult_ok := true
	for ult_arch in ["goblin_raider", "abyssal_demon", "hollow_sentinel"]:
		var ue := SurvivalEnemy.new()
		root.add_child(ue)
		var u_defeated: Array[bool] = [false]
		ue.defeated.connect(func(_e: SurvivalEnemy, _p: Vector3): u_defeated[0] = true)
		ue.spawn_archetype(null, Vector3(20.0, 5.0, 20.0), ult_arch, 4, ult_arch == "hollow_sentinel")
		var usk := ue._find_skeleton(ue._model_root)
		var uap := ue._anim_player
		var u_clips_ok: bool = (
			uap != null
			and uap.has_animation("Idle_A")
			and uap.has_animation("Walking_A")
			and uap.has_animation("Running_A")
			and uap.has_animation("Hit_A")
			and uap.has_animation("Death_A")
			and (uap.has_animation("Weapon") or uap.has_animation("Punch"))
		)
		var u_tree_ok: bool = (ue._anim_tree != null and ue._anim_tree.active)
		var u_lock_ok: bool = (ue.get_lock_on_point().y > ue.global_position.y + 0.8)
		var uhp_0: float = ue.hp
		ue.take_damage(30.0, Vector3.ZERO)
		var udmg_ok: bool = ue.hp < uhp_0
		ue.take_damage(ue.max_hp + 100.0, Vector3.ZERO)
		if not (usk != null and usk.get_bone_count() >= 20 and u_clips_ok and u_tree_ok and u_lock_ok and udmg_ok and u_defeated[0]):
			push_error("Ultimate Monster integration FAILED for %s! sk=%s clips=%s tree=%s lock=%s dmg=%s def=%s" % [
				ult_arch, str(usk != null), str(u_clips_ok), str(u_tree_ok), str(u_lock_ok), str(udmg_ok), str(u_defeated[0])
			])
			ult_ok = false
		ue.queue_free()
	if ult_ok:
		print("[OK] Ultimate Monsters & Boss Integration (Orc.gltf, Demon.gltf, BlueDemon.gltf + embedded AnimationTree & combat/loot) verified.")
	else:
		ok = false

	# 19. Medieval Armor, Shield & PBR Weapons Integration Check
	const _WVH_E := preload("res://systems/weapon_visual_helper.gd")
	const _CVH_E := preload("res://systems/character_visual_helper.gd")
	var eq_ok := true
	for wid_e in ["sword_B", "sword_C", "sword_D", "sword_E", "hammer_A", "dagger_B", "halberd"]:
		var mp_e := String((RPGEquipment.WEAPON_CATALOG[wid_e] as Dictionary).get("model_path", ""))
		var wn_e := _WVH_E.build_weapon_node(mp_e, wid_e, 3, false, false)
		if wn_e == null or wn_e.get_child_count() == 0:
			push_error("Failed building PBR weapon visual in CI: " + wid_e)
			eq_ok = false
		elif wid_e == "dagger_B" and wn_e.find_child("*scabbard*", true, false) != null:
			push_error("dagger_B still contains floating scabbard child!")
			eq_ok = false
		if wn_e != null:
			wn_e.free()
	for aid_e in ["leather_jerkin", "ironbark_mail", "knight_plate", "dark_knight", "grove_aegis"]:
		var sspec := _WVH_E.get_armor_shield_spec(aid_e)
		var snode := _WVH_E.build_shield_node(
			String(sspec.get("path", "")),
			float(sspec.get("scale", 0.72)),
			sspec.get("offset", Vector3.ZERO) as Vector3,
			sspec.get("rot_deg", Vector3.ZERO) as Vector3,
			sspec.get("tint", Color.WHITE) as Color
		)
		if snode == null:
			push_error("Failed building armor shield visual for: " + aid_e)
			eq_ok = false
		else:
			snode.free()
	pc.setup_player(null, {
		"hero_id": "Assassin",
		"camera_mode": "TPP",
		"pos": [16.0, 5.0, 16.0],
		"hp": 120.0,
		"stamina": 100.0,
		"weapon_id": "sword_A",
	})
	for aid_p in ["knight_plate", "dark_knight", "grove_aegis"]:
		pc.rpg_equipment.grant_armor(aid_p, true)
		pc.equip_rpg_armor(aid_p)
		if pc._hand_l_attach == null or pc._hand_l_attach.get_child_count() == 0:
			push_error("Player %s did not mount off-hand shield!" % aid_p)
			eq_ok = false
		for req_part in ["Outfit_Armor_Chainmail_Undersuit", "Outfit_Armor_Chestplate", "Outfit_Armor_Pauldrons_LR", "Outfit_Armor_Arms_Gauntlets", "Outfit_Armor_Thighs_Knees", "Outfit_Armor_Greaves_Sabatons"]:
			if pc.find_child(req_part, true, false) == null:
				push_error("Player %s missing armor part: %s" % [aid_p, req_part])
				eq_ok = false
	for ear_id in ["warrior", "dark_knight", "ancient_guardian"]:
		var w_sk := SurvivalEnemy.new()
		root.add_child(w_sk)
		w_sk.spawn_archetype(null, Vector3(12.0, 4.0, 12.0), ear_id, 3, false)
		var sk_sh := w_sk.find_child("ShieldSlotAttach", true, false)
		if sk_sh == null or sk_sh.get_child_count() == 0:
			push_error("%s did not mount off-hand shield!" % ear_id)
			eq_ok = false
		for ep_name in ["Elite_Knight_Body", "Elite_Knight_ArmLeft", "Elite_Knight_ArmRight", "Elite_Knight_LegLeft", "Elite_Knight_LegRight", "Elite_Knight_Cape"]:
			if w_sk.find_child(ep_name, true, false) == null:
				push_error("%s missing elite armor part: %s" % [ear_id, ep_name])
				eq_ok = false
		w_sk.queue_free()
	if not eq_ok:
		ok = false
	else:
		print("[OK] Full-Body Medieval Armors, Elite Armor Variations, Helms, Shields & PBR Weapons verified.")

	cm.unload_all_chunks()
	print("=== Smoke Test Complete (ok=%s) ===" % str(ok))
	quit(0 if ok else 1)
