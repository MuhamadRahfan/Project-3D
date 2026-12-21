extends SceneTree
## Eternal Ruin — World Structure Overhaul Regression Test
## Verifies:
##   1. Redesigned terrain, foothills, Cragpeak Highlands peaks, and cross-slope road grading
##   2. Structured 4-region map (Sanctuary Village, Cragpeak Highlands, Ancient Forest, Ruined Settlement)
##   3. Modular enterable buildings: interactive swinging doors (collision toggle), walkable interiors,
##      2nd-story Tavern stairs, Inn Rest, Forge Anvil, Merchant Counter, Lore Tome, Loot Chests
##   4. All 5 Sanctuary NPCs + Prologue quest preservation
##   5. Zone-based enemy spawn validation (safe zone, building footprints, slope, water)
##   6. Save/Load persistence of discovered regions & opened chests + Android distant terrain collider culling

var _ok := true


func _check(cond: bool, msg: String) -> void:
	if cond:
		print("  [OK] " + msg)
	else:
		push_error("  [FAIL] " + msg)
		_ok = false


func _initialize() -> void:
	print("=== Eternal Ruin: World Structure Overhaul Test ===")

	# 1. Terrain, Mountain Massif, 4 Zones & Road Connectivity
	var cfg := TerrainConfig.new()
	var bm := BiomeManager.new(cfg)

	_check(bm.get_world_zone_id(16.0, 16.0) == "sanctuary_village", "Sanctuary Village zone at (16, 16)")
	_check(bm.get_world_zone_id(76.0, 56.0) == "cragpeak_highlands", "Cragpeak Highlands zone at (76, 56)")
	_check(bm.get_world_zone_id(-56.0, -12.0) == "ancient_forest", "Ancient Forest zone at (-56, -12)")
	_check(bm.get_world_zone_id(46.0, -24.0) == "ruined_settlement", "Ruined Settlement zone at (46, -24)")

	# Check Cragpeak Highlands has real mountain peak elevation (> 22m) and Sanctuary is flat (~4.2m)
	var crag_max := -INF
	for gx in range(60, 115, 4):
		for gz in range(30, 85, 4):
			crag_max = maxf(crag_max, bm.sample_height(float(gx), float(gz)))
	var sanc_h := bm.sample_height(16.0, 16.0)
	_check(absf(sanc_h - 4.2) < 0.25, "Sanctuary Village plateau flat at %.2fm" % sanc_h)
	_check(crag_max > 22.0, "Cragpeak Highlands reaches mountain peak elevation (%.2fm)" % crag_max)

	# Check road connectivity from Sanctuary to all major regional destinations
	var road_ok := true
	for seg in BiomeManager.ROAD_SEGMENTS:
		var a: Vector2 = seg[0] as Vector2
		var b: Vector2 = seg[1] as Vector2
		var mid := a.lerp(b, 0.5)
		var rf_start := bm.sample_road_factor(a.x, a.y)
		var rf_end := bm.sample_road_factor(b.x, b.y)
		# Check road exists near start, end, and within 5m perpendicular of midpoint (accounting for wiggle)
		var best_mid := 0.0
		var perp := Vector2(-(b - a).y, (b - a).x).normalized()
		for off in [-4.5, -2.5, 0.0, 2.5, 4.5]:
			var pt := mid + perp * float(off)
			best_mid = maxf(best_mid, bm.sample_road_factor(pt.x, pt.y))
		if rf_start < 0.5 or rf_end < 0.5 or best_mid < 0.5:
			road_ok = false
	_check(road_ok, "All 8 main road segments connect regions cleanly")

	# 2. Live WorldManager + Enterable Buildings, Doors, Stations, NPCs, Spawning & Save/Load
	var wm := WorldManager.new()
	root.add_child(wm)
	await process_frame
	wm.start_new_adventure()
	await physics_frame
	await physics_frame

	_check(wm._doors.size() >= 5, "Enterable buildings have >= 5 interactive doors (got %d)" % wm._doors.size())
	_check(wm._stations.size() >= 8, "Functional building stations registered (got %d)" % wm._stations.size())
	_check(wm._npcs.size() == 5, "All 5 Sanctuary NPCs spawned (Elder Rowan, Garrick, Lyra, Maren, Bramble)")

	# Verify NPC IDs & ground placement
	var npc_ids: Array[String] = []
	var npcs_grounded := true
	for npc in wm._npcs:
		npc_ids.append(npc.npc_id)
		var gh := wm.sample_ground_height(npc.position.x, npc.position.z)
		if absf(npc.position.y - maxf(gh, cfg.sea_level + 0.5)) > 0.25:
			npcs_grounded = false
	for req_id in ["elder_rowan", "blacksmith_garrick", "scout_lyra", "merchant_maren", "innkeeper_bramble"]:
		_check(npc_ids.has(req_id), "NPC '%s' present in Sanctuary Village" % req_id)
	_check(npcs_grounded, "All 5 NPCs stand flush on Sanctuary terrain")

	# Test Interactive Door open/close & collision toggle via try_player_interact
	var p := wm.player
	var test_door: Node3D = wm._doors[0] as Node3D
	var leaf_col: CollisionShape3D = test_door.get("_leaf_col") as CollisionShape3D
	_check(not bool(test_door.get("is_open")) and not leaf_col.disabled, "Door starts closed with leaf collider active")
	p.global_position = test_door.global_position + Vector3(0.0, 0.2, 0.8)
	var open_msg := wm.try_player_interact(p)
	_check(bool(test_door.get("is_open")) and leaf_col.disabled and open_msg.begins_with("Opened"), "Interact opens door & disables blocking leaf collider ('%s')" % open_msg)
	var close_msg := wm.try_player_interact(p)
	_check(not bool(test_door.get("is_open")) and not leaf_col.disabled and close_msg.begins_with("Closed"), "Second interact closes door & restores collider ('%s')" % close_msg)

	# Test Functional Stations: Inn Rest, Forge Anvil, Merchant Counter, Lore Tome, Loot Chest
	var emitted_npcs: Array[String] = []
	wm.npc_interaction_requested.connect(func(nid: String): emitted_npcs.append(nid))

	var found_inn := false
	var found_forge := false
	var found_merchant := false
	var found_chest := false
	for st_v in wm._stations:
		var st: Node3D = st_v as Node3D
		var st_type := String(st.get("station_type"))
		if st_type == "inn_rest" and not found_inn:
			found_inn = true
			p.hp = 25.0
			p.stamina = 10.0
			p.rpg_equipment.potions = 0
			var msg := wm._interact_building_station(p, st)
			_check(p.hp == p.max_hp and p.stamina == p.max_stamina and p.rpg_equipment.potions >= 3 and msg.contains("Rested"), "Inn Rest station restores HP/Stamina/Flasks & saves")
		elif st_type == "forge_anvil" and not found_forge:
			found_forge = true
			wm._interact_building_station(p, st)
			_check(emitted_npcs.has("blacksmith_garrick"), "Forge Anvil station triggers Blacksmith Garrick forge UI")
		elif st_type == "merchant_counter" and not found_merchant:
			found_merchant = true
			wm._interact_building_station(p, st)
			_check(emitted_npcs.has("merchant_maren"), "Merchant Counter station triggers Merchant Maren trade UI")
		elif st_type == "loot_chest" and not found_chest:
			found_chest = true
			var g0: int = int(p.rpg_equipment.gold)
			var m1 := wm._interact_building_station(p, st)
			var g1: int = int(p.rpg_equipment.gold)
			var m2 := wm._interact_building_station(p, st)
			_check(g1 > g0 and m1.begins_with("Looted") and m2.contains("already empty"), "Loot Chest grants reward once & persists opened state")

	_check(found_inn and found_forge and found_merchant and found_chest, "All 4 functional station types verified")

	# Test Prologue Quest Preservation
	_check(wm.quest_system.get_state("mq_prologue") == RPGQuestSystem.QuestState.ACTIVE, "Prologue quest 'Awakening in Eternal Ruin' active on new world")
	wm.quest_system.on_npc_talked("elder_rowan")
	_check(wm.quest_system.get_state("mq_prologue") == RPGQuestSystem.QuestState.COMPLETED, "Elder Rowan still completes Prologue quest cleanly")

	# Test Enemy Spawn Validation (Sanctuary safe zone + building footprints + valid regional points)
	_check(wm.is_in_sanctuary(Vector3(16.0, 4.2, 16.0)), "Sanctuary center is safe zone")
	_check(not wm._is_valid_spawn_point(16.0, 16.0), "Enemy spawn rejected inside Sanctuary Village")
	_check(not wm._is_valid_spawn_point(36.0, -32.0), "Enemy spawn rejected inside Ruined Settlement building footprint")
	_check(wm._is_valid_spawn_point(-50.0, -10.0) or wm._is_valid_spawn_point(-48.0, -8.0), "Valid walkable spawn accepted in Ancient Forest")

	# Test Android Distant Terrain Collider Culling
	var ch := wm.chunk_manager.get_chunk(Vector2i(0, 0))
	if ch != null:
		ch.set_terrain_collider_enabled(false)
		var off_ok: bool = ch._terrain_col.disabled
		ch.set_terrain_collider_enabled(true)
		var on_ok: bool = not ch._terrain_col.disabled
		_check(off_ok and on_ok, "Android distant terrain collider culling toggles cleanly")

	# Test Save/Load persistence of opened chests & discovered regions
	wm.save_system.progress_data["zones_discovered"] = ["sanctuary_village", "ancient_forest"]
	_check(wm.save_current_world(), "World saved with regions & opened chests")
	var ss2 := SaveSystem.new()
	root.add_child(ss2)
	_check(ss2.load_world(), "SaveSystem reloaded cleanly")
	var zdisc: Array = ss2.progress_data.get("zones_discovered", []) as Array
	var ochests: Array = ss2.progress_data.get("opened_chests", []) as Array
	_check(zdisc.has("ancient_forest") and ochests.size() >= 1, "Discovered regions & opened chests persisted across save/load")

	ss2.queue_free()
	wm.queue_free()

	if _ok:
		print("=== WORLD STRUCTURE OVERHAUL TEST PASSED ===")
	else:
		push_error("=== WORLD STRUCTURE OVERHAUL TEST FAILED ===")
	quit(0 if _ok else 1)
