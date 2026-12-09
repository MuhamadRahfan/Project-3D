extends SceneTree

func _init() -> void:
	var ok := true
	var am_scr := load("res://scripts/audio_manager.gd") as GDScript
	var am: Node = am_scr.new()
	var anchor := Node3D.new()
	get_root().add_child(am)
	get_root().add_child(anchor)
	am._ready()

	# 1. Verify Buses, Limiter (anti-clipping), Reverb
	var master_idx := AudioServer.get_bus_index("Master")
	var has_limiter := false
	for i in AudioServer.get_bus_effect_count(master_idx):
		var eff := AudioServer.get_bus_effect(master_idx, i)
		if eff is AudioEffectLimiter and (eff as AudioEffectLimiter).ceiling_db <= -0.5:
			has_limiter = true
	var combat_idx := AudioServer.get_bus_index("Combat3D")
	var has_reverb := false
	for i in AudioServer.get_bus_effect_count(combat_idx):
		if AudioServer.get_bus_effect(combat_idx, i) is AudioEffectReverb:
			has_reverb = true
	if not (has_limiter and has_reverb and AudioServer.get_bus_index("SFX") >= 0 and AudioServer.get_bus_index("Ambient") >= 0 and AudioServer.get_bus_index("Music") >= 0):
		push_error("Bus / Limiter / Reverb check failed!")
		ok = false
	else:
		print("[OK] Buses (Master+Limiter, Music, Ambient, SFX, Combat3D+Reverb) configured.")

	# 2. Verify every required SFX key loads all variants cleanly + non-repeating variant selection
	var required_keys: Array[String] = [
		"sword_swing", "sword_heavy", "sword_impact", "sword_draw",
		"hit_armor", "hit_flesh", "block", "dodge",
		"step_grass", "step_dirt", "step_stone", "step_wood", "step_sand", "step_water", "leaves_rustle",
		"goblin_voice", "goblin_attack", "goblin_die",
		"monster_growl", "monster_attack", "monster_die",
		"boss_intro", "boss_attack", "boss_phase", "boss_die",
		"thunder", "anvil_clink", "ui_click", "ui_confirm", "pickup_chime", "forge_upgrade",
	]
	for k in required_keys:
		if not am._sfx_pools.has(k) or (am._sfx_pools[k] as Array).is_empty():
			push_error("Empty SFX pool for key: " + k)
			ok = false
	var repeat_fail := false
	for k in ["sword_swing", "sword_impact", "hit_armor", "hit_flesh", "block", "step_grass", "goblin_voice"]:
		var s1: AudioStream = am._pick_variant_stream(k)
		var s2: AudioStream = am._pick_variant_stream(k)
		if s1 == null or s2 == null or s1 == s2:
			repeat_fail = true
			push_error("Non-repeating variant check failed for: " + k)
	if repeat_fail:
		ok = false
	else:
		print("[OK] All 31 required combat/footstep/enemy/boss/env/UI SFX pools loaded & non-repeating verified.")

	# 3. Verify all 5 Ambient loops loaded native files (no WAV fallback)
	for ak in ["wind", "forest", "rain", "water", "campfire"]:
		var st = am._ambient_streams.get(ak, null)
		if st == null or st is AudioStreamWAV:
			push_error("Ambient stream missing or fallback WAV: " + ak)
			ok = false
	print("[OK] Native ambient loops (wind, forest, rain, river/water, campfire) verified without WAV fallback.")

	# 4. Verify Cooldown / Overlap Protection
	var t_first: bool = am._can_trigger_key("sword_impact")
	var t_spam: bool = am._can_trigger_key("sword_impact")
	if not t_first or t_spam:
		push_error("Per-key cooldown guard failed! first=%s spam=%s" % [str(t_first), str(t_spam)])
		ok = false
	else:
		print("[OK] Cooldown & overlap protection verified (instant duplicate call suppressed).")

	# 5. Verify Reverb adaptation & Volume / Ambience mixing across Biomes & Weather
	am.update_ambient(1.0, int(BiomeData.BiomeId.MOUNTAIN), 4.2, 0.0, false, 0.0, Vector3(0.0, 35.0, 0.0), false, false)
	var mtn_wet: float = am._combat_reverb.wet
	var mtn_wind: float = am._amb_wind_db
	am.update_ambient(1.0, int(BiomeData.BiomeId.DENSE_FOREST), 1.5, 0.0, true, 0.9, Vector3(16.0, 4.0, 14.5), true, true)
	var rain_db: float = am._amb_rain_db
	var village_db: float = am._amb_village_db
	var water_db: float = am._amb_water_db
	if mtn_wind < -25.0 or rain_db < -25.0 or village_db < -35.0 or water_db < -35.0 or mtn_wet < 0.14:
		push_error("Ambient/reverb adaptation outside expected dB bounds! mtn_wet=%.2f mtn_wind=%.1f rain=%.1f village=%.1f water=%.1f" % [
			mtn_wet, mtn_wind, rain_db, village_db, water_db
		])
		ok = false
	else:
		print("[OK] Biome reverb (wet=%.2f) & adaptive mix levels (wind=%.1fdB, rain=%.1fdB, water=%.1fdB, village=%.1fdB) verified." % [
			mtn_wet, mtn_wind, rain_db, water_db, village_db
		])

	# 6. Verify Surface Detection (Sanctuary stone plaza, dirt road, sea water)
	var bm := BiomeManager.new()
	var wm := WorldManager.new()
	wm.biome_manager = bm
	wm.terrain_config = TerrainConfig.new()
	var s_plaza: String = wm.get_surface_type(Vector3(16.0, 5.0, 14.5))
	var s_road: String = wm.get_surface_type(Vector3(16.0, 5.0, 42.0))
	var s_sea: String = wm.get_surface_type(Vector3(0.0, wm.terrain_config.sea_level - 1.0, 0.0))
	wm.free()
	if s_plaza != "stone" or s_road != "dirt" or s_sea != "water":
		push_error("Surface detection failed! plaza=%s road=%s sea=%s" % [s_plaza, s_road, s_sea])
		ok = false
	else:
		print("[OK] Footstep surface detection verified (plaza=%s, road=%s, sea=%s)." % [s_plaza, s_road, s_sea])

	# 7. Verify Enemy/Boss classification & Player Armor vs Flesh Defense thresholds
	var en := SurvivalEnemy.new()
	en.archetype_id = "goblin_raider"
	var gob_ok: bool = en._is_goblin_type() and not en._is_armored_type()
	en.archetype_id = "hollow_sentinel"
	en.is_boss = true
	var boss_ok: bool = en._is_armored_type() and not en._is_goblin_type()
	en.free()
	var eq := RPGEquipment.new()
	eq.reset_new_adventurer()
	var tunic_def: float = eq.get_equipped_armor_defense()
	eq.grant_armor("ironbark_mail", true)
	var mail_def: float = eq.get_equipped_armor_defense()
	if not (gob_ok and boss_ok and tunic_def < 10.0 and mail_def >= 10.0):
		push_error("Enemy/Armor classification failed!")
		ok = false
	else:
		print("[OK] Enemy voice & Armor vs Flesh damage audio classification verified (tunic=%.0f, mail=%.0f)." % [tunic_def, mail_def])

	print("=== Audio Overhaul Verification Complete (ok=%s) ===" % str(ok))
	quit(0 if ok else 1)
