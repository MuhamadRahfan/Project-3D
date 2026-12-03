class_name Arena
extends Node3D

signal score_changed(new_score: int)
signal gold_changed(new_gold: int)
signal boss_hp_changed(hp: float, max_hp: float, active: bool)
signal biome_changed(biome_name: String, biome_subtitle: String)
signal time_of_day_changed(phase_name: String)
signal interactable_prompt_changed(is_visible: bool, label: String)
signal forge_requested(current_gold: int, dmg_ranks: int, armor_ranks: int)
signal banner_requested(msg: String)
signal player_died(level_reached: int, tier_reached: int, final_score: int)

const ENEMY_POOL_SIZE := 56
const PROJECTILE_POOL_SIZE := 64
const LOOT_POOL_SIZE := 36
const RING_POOL_SIZE := 20
const DMG_POOL_SIZE := 34
const DAY_DURATION := 240.0

var player: Player = null
var world_builder: WorldBuilder = null
var quest_manager: QuestManager = null
var camera: Camera3D = null
var score: int = 0
var gold: int = 0
var world_tier: int = 1
var forge_dmg_ranks: int = 0
var forge_armor_ranks: int = 0
var day_time: float = 0.28

var _world_env: Environment = null
var _sun_light: DirectionalLight3D = null
var _enemy_pool: Array[Enemy] = []
var _proj_pool: Array[Projectile] = []
var _loot_pool: Array[LootDrop] = []
var _ring_pool: Array[Dictionary] = []
var _dmg_pool: Array[Dictionary] = []
var _interactables: Array[WorldInteractable] = []
var _shrines: Array[WorldInteractable] = []
var _sanctuary: WorldInteractable = null
var _camp_alive_counts: Dictionary = {}

var _cam_offset := Vector3(0.0, 13.8, 11.8)
var _cam_shake: float = 0.0
var _current_biome_id: String = ""
var _last_time_phase: String = ""
var _nearby_interactable: WorldInteractable = null
var _last_prompt_visible: bool = false
var _last_prompt_label: String = ""
var _sanctuary_heal_accum: float = 0.0
var _quest_refresh_timer: float = 0.0


func _ready() -> void:
	_build_environment()

	world_builder = WorldBuilder.new()
	world_builder.name = "WorldBuilder"
	add_child(world_builder)
	world_builder.build_world()

	_build_interactables()
	_init_pools()

	player = Player.new()
	player.name = "Player"
	add_child(player)
	player.died.connect(_on_player_died)

	quest_manager = QuestManager.new()
	quest_manager.name = "QuestManager"
	add_child(quest_manager)
	quest_manager.side_quest_completed.connect(_on_side_quest_completed)


func _build_environment() -> void:
	var we := WorldEnvironment.new()
	_world_env = Environment.new()
	_world_env.background_mode = Environment.BG_COLOR
	_world_env.background_color = Color(0.24, 0.34, 0.26)
	_world_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_world_env.ambient_light_color = Color(0.58, 0.66, 0.56)
	_world_env.ambient_light_energy = 0.92
	_world_env.fog_enabled = true
	_world_env.fog_light_color = Color(0.24, 0.34, 0.26)
	_world_env.fog_density = 0.008
	we.environment = _world_env
	add_child(we)

	_sun_light = DirectionalLight3D.new()
	_sun_light.rotation_degrees = Vector3(-48.0, 32.0, 0.0)
	_sun_light.light_color = Color(1.0, 0.96, 0.86)
	_sun_light.light_energy = 1.35
	_sun_light.shadow_enabled = false
	add_child(_sun_light)

	camera = Camera3D.new()
	camera.fov = 46.0
	camera.far = 140.0
	camera.position = _cam_offset
	camera.look_at(Vector3.ZERO, Vector3.UP)
	add_child(camera)


func _build_interactables() -> void:
	var root := Node3D.new()
	root.name = "Landmarks"
	add_child(root)

	for cfg_v in GameConfig.WORLD_INTERACTABLES:
		var cfg: Dictionary = cfg_v
		var it := WorldInteractable.new()
		root.add_child(it)
		it.setup(cfg)
		it.interacted.connect(_on_interactable_triggered)
		_interactables.append(it)
		if it.kind == WorldInteractable.Kind.SHRINE:
			_shrines.append(it)
		elif it.kind == WorldInteractable.Kind.SANCTUARY:
			_sanctuary = it


func _init_pools() -> void:
	for i in ENEMY_POOL_SIZE:
		var e := Enemy.new()
		add_child(e)
		e.killed.connect(_on_enemy_killed)
		_enemy_pool.append(e)

	for i in PROJECTILE_POOL_SIZE:
		var p := Projectile.new()
		add_child(p)
		_proj_pool.append(p)

	for i in LOOT_POOL_SIZE:
		var l := LootDrop.new()
		add_child(l)
		_loot_pool.append(l)

	for i in RING_POOL_SIZE:
		var mi := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 1.0
		cyl.bottom_radius = 1.0
		cyl.height = 0.04
		cyl.radial_segments = 18
		mi.mesh = cyl
		var mat := StandardMaterial3D.new()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.emission_enabled = true
		mat.emission_energy_multiplier = 1.8
		mi.material_override = mat
		mi.visible = false
		add_child(mi)
		_ring_pool.append({"mesh": mi, "mat": mat, "timer": 0.0, "max_r": 1.0, "active": false})

	for i in DMG_POOL_SIZE:
		var lbl := Label3D.new()
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.no_depth_test = true
		lbl.render_priority = 12
		lbl.font_size = 48
		lbl.outline_size = 12
		lbl.pixel_size = 0.012
		lbl.visible = false
		add_child(lbl)
		_dmg_pool.append({"label": lbl, "timer": 0.0, "vel_y": 1.9, "base_scale": 1.0, "color": Color.WHITE, "active": false})


func start_run(hero_id: String, tier: int = 1) -> void:
	world_tier = maxi(1, tier)
	reset_run()
	player.global_position = Vector3(0.0, 0.0, 4.2)
	player.setup_hero(self, hero_id)
	camera.position = player.global_position + _cam_offset
	camera.look_at(player.global_position + Vector3(0.0, 0.8, 0.0), Vector3.UP)
	score = 0
	gold = 40
	forge_dmg_ranks = 0
	forge_armor_ranks = 0
	score_changed.emit(score)
	gold_changed.emit(gold)
	boss_hp_changed.emit(0.0, 1.0, false)
	_current_biome_id = ""
	_populate_world_tier()


func advance_world_tier() -> void:
	world_tier += 1
	_clear_dynamic_entities()
	player.global_position = Vector3(0.0, 0.0, 4.2)
	player.heal(player.max_hp)
	camera.position = player.global_position + _cam_offset
	boss_hp_changed.emit(0.0, 1.0, false)
	_populate_world_tier()
	banner_requested.emit("WORLD TIER %d — GUARDIANS & FOES GROW STRONGER!" % world_tier)


func fast_travel_to_sanctuary() -> void:
	if player == null or not player.is_alive():
		return
	player.global_position = Vector3(0.0, 0.0, 4.2)
	camera.position = player.global_position + _cam_offset
	spawn_burst_ring(player.global_position, 4.2, Color(0.32, 0.96, 0.78, 0.85))
	banner_requested.emit("RETURNED TO SUNLIT SANCTUARY")


func purchase_forge_item(item_id: String, cost: int) -> String:
	if gold < cost or player == null or not player.is_alive():
		return "Not enough gold!"
	gold -= cost
	gold_changed.emit(gold)
	AudioManager.play_sfx("upgrade", -3.0, 0.05)

	match item_id:
		"potion":
			player.heal(player.max_hp * 0.65)
			spawn_burst_ring(player.global_position, 3.2, Color(0.32, 0.96, 0.48, 0.8))
			return "Restored 65% HP!"
		"sharpen":
			forge_dmg_ranks += 1
			player.apply_forge_sharpen()
			spawn_burst_ring(player.global_position, 3.2, Color(1.0, 0.50, 0.22, 0.8))
			return "Weapon Tempered! (+15% Base Damage)"
		"plate":
			forge_armor_ranks += 1
			player.apply_forge_plate()
			spawn_burst_ring(player.global_position, 3.2, Color(0.42, 0.82, 1.0, 0.8))
			return "Armor Reinforced! (+3 Armor, +25 Max HP)"
		"epic_weapon":
			var w_id: String = String(GameConfig.EPIC_LOOT_WEAPON_IDS[randi() % GameConfig.EPIC_LOOT_WEAPON_IDS.size()])
			spawn_loot_drop(player.global_position + Vector3(0.0, 0.0, 1.6), LootDrop.LootType.WEAPON, 0, w_id)
			spawn_burst_ring(player.global_position + Vector3(0.0, 0.0, 1.6), 3.4, Color(1.0, 0.80, 0.24, 0.9))
			var w_name: String = String((GameConfig.WEAPONS[w_id] as Dictionary)["name"])
			return "Forged %s at your feet!" % w_name
	return "Purchased!"


func reset_run() -> void:
	_clear_dynamic_entities()
	_nearby_interactable = null
	_last_prompt_visible = false
	_last_prompt_label = ""
	interactable_prompt_changed.emit(false, "")


func _clear_dynamic_entities() -> void:
	for e in _enemy_pool:
		e.deactivate()
	for p in _proj_pool:
		p.deactivate()
	for l in _loot_pool:
		l.deactivate()
	for r in _ring_pool:
		r["active"] = false
		(r["mesh"] as MeshInstance3D).visible = false
	for d in _dmg_pool:
		d["active"] = false
		(d["label"] as Label3D).visible = false


func _populate_world_tier() -> void:
	var chest_count := 0
	var relic_count := 0
	for it in _interactables:
		it.reset_state()
		if it.kind == WorldInteractable.Kind.CHEST:
			chest_count += 1
		elif it.kind == WorldInteractable.Kind.RELIC:
			relic_count += 1

	_camp_alive_counts.clear()
	var guardian_count := 0
	var tier_hp_mult := 1.0 + float(world_tier - 1) * 0.45
	var tier_spd_mult := minf(1.45, 1.0 + float(world_tier - 1) * 0.08)

	for camp_v in GameConfig.WORLD_CAMPS:
		var camp: Dictionary = camp_v
		var cid: String = String(camp["id"])
		var cpos: Vector3 = camp["pos"]
		var aggro_r: float = float(camp.get("aggro_radius", 14.0))
		var leash_r: float = float(camp.get("leash_radius", 26.0))
		var biome_id: String = String(camp.get("biome", "meadow"))
		var biome_scale := _get_biome_difficulty(biome_id)
		var enemies_list: Array = camp["enemies"]
		_camp_alive_counts[cid] = enemies_list.size()

		for i in enemies_list.size():
			var ed: Dictionary = enemies_list[i]
			var etype: String = String(ed["type"])
			var ecfg: Dictionary = GameConfig.ENEMIES[etype]
			var is_g := bool(ecfg.get("is_guardian", false))
			if is_g:
				guardian_count += 1
			var ang := (float(i) / maxf(1.0, float(enemies_list.size()))) * TAU + randf_range(-0.3, 0.3)
			var spread: float = 0.0 if (etype == "boss" or is_g) else randf_range(2.2, 4.4)
			var spawn_pos := cpos + Vector3(cos(ang) * spread, 0.0, sin(ang) * spread)
			var is_el := bool(ed.get("elite", false)) or (world_tier >= 2 and i == 0 and etype != "boss" and not is_g)
			spawn_enemy_at(
				spawn_pos,
				etype,
				tier_hp_mult * biome_scale,
				tier_spd_mult,
				is_el,
				cid,
				aggro_r,
				leash_r,
				false
			)

	quest_manager.reset_for_tier(world_tier, _shrines, chest_count, relic_count, guardian_count, GameConfig.WORLD_CAMPS.size())


func _get_biome_difficulty(biome_id: String) -> float:
	match biome_id:
		"meadow":
			return 1.0
		"pinewoods":
			return 1.18
		"mushroom":
			return 1.32
		"deadwood":
			return 1.50
		_:
			return 1.0


func _process(delta: float) -> void:
	if player != null and camera != null:
		var target_pos := player.global_position + _cam_offset
		if _cam_shake > 0.0:
			_cam_shake = maxf(0.0, _cam_shake - delta * 3.5)
			target_pos += Vector3(randf_range(-1, 1), 0.0, randf_range(-1, 1)) * _cam_shake * 0.35
		camera.position = camera.position.lerp(target_pos, minf(1.0, delta * 8.0))
		camera.look_at(player.global_position + Vector3(0.0, 0.8, 0.0), Vector3.UP)

		if player.is_alive():
			_update_biome_and_atmosphere(delta)
			_update_sanctuary_healing(delta)
			_update_nearby_interactable()
			player.update_quest_compass(quest_manager.active_target_pos, quest_manager.has_active_target)
			_quest_refresh_timer += delta
			if _quest_refresh_timer >= 0.45:
				_quest_refresh_timer = 0.0
				quest_manager.refresh_objective(player.global_position)

	for r in _ring_pool:
		if not bool(r["active"]):
			continue
		var t: float = float(r["timer"]) + delta * 3.4
		r["timer"] = t
		var mi: MeshInstance3D = r["mesh"]
		var mat: StandardMaterial3D = r["mat"]
		if t >= 1.0:
			r["active"] = false
			mi.visible = false
		else:
			var sc: float = lerpf(0.35, float(r["max_r"]), t)
			mi.scale = Vector3(sc, 1.0, sc)
			mat.albedo_color.a = (1.0 - t) * 0.65

	for d in _dmg_pool:
		if not bool(d["active"]):
			continue
		var t: float = float(d["timer"]) + delta * 1.55
		d["timer"] = t
		var lbl: Label3D = d["label"]
		if t >= 1.0:
			d["active"] = false
			lbl.visible = false
		else:
			lbl.position.y += float(d["vel_y"]) * delta * (1.0 - t * 0.5)
			var alpha: float = clampf(1.0 - maxf(0.0, t - 0.35) / 0.65, 0.0, 1.0)
			var col: Color = d["color"]
			lbl.modulate = Color(col.r, col.g, col.b, alpha)
			lbl.outline_modulate = Color(0.05, 0.05, 0.06, alpha)
			var pop: float = float(d["base_scale"]) * (1.18 - t * 0.25)
			lbl.scale = Vector3.ONE * pop


func _update_biome_and_atmosphere(delta: float) -> void:
	if world_builder == null:
		return
	var biome := world_builder.get_biome_at(player.global_position)
	var bid := String(biome["id"])
	if bid != _current_biome_id:
		_current_biome_id = bid
		biome_changed.emit(String(biome["name"]), String(biome["subtitle"]))

	# Continuous 4-minute Day -> Sunset -> Night -> Dawn cycle
	day_time = fmod(day_time + delta / DAY_DURATION, 1.0)
	var sun_height := sin(day_time * TAU - PI * 0.2)
	var night_factor := clampf((0.15 - sun_height) / 0.75, 0.0, 1.0)
	var sunset_factor := clampf(1.0 - absf(sun_height - 0.05) / 0.36, 0.0, 1.0)

	var phase_name := "Day"
	if night_factor > 0.62:
		phase_name = "Night"
	elif sunset_factor > 0.48:
		phase_name = "Dawn" if day_time < 0.45 else "Sunset"
	if phase_name != _last_time_phase:
		_last_time_phase = phase_name
		time_of_day_changed.emit(phase_name)

	var atm := world_builder.get_blended_atmosphere(player.global_position)
	var lerp_t := minf(1.0, delta * 2.2)

	var base_fog: Color = atm["fog_color"]
	var base_amb: Color = atm["ambient_color"]
	var base_sun: Color = atm["sun_color"]

	var sunset_tint := Color(0.98, 0.56, 0.34)
	var night_fog := Color(0.06, 0.09, 0.16)
	var night_amb := Color(0.24, 0.32, 0.48)
	var moon_sun := Color(0.55, 0.72, 1.0)

	var target_fog := base_fog.lerp(Color(0.38, 0.24, 0.20), sunset_factor * 0.45).lerp(night_fog, night_factor * 0.72)
	var target_amb := base_amb.lerp(sunset_tint, sunset_factor * 0.30).lerp(night_amb, night_factor * 0.65)
	var target_sun := base_sun.lerp(sunset_tint, sunset_factor * 0.52).lerp(moon_sun, night_factor * 0.75)

	var target_amb_e: float = float(atm["ambient_energy"]) * lerpf(1.0, 0.58, night_factor)
	var target_sun_e: float = float(atm["sun_energy"]) * lerpf(1.0, 0.48, night_factor)
	var target_fog_d: float = float(atm["fog_density"]) * lerpf(1.0, 1.28, night_factor)

	_world_env.fog_light_color = _world_env.fog_light_color.lerp(target_fog, lerp_t)
	_world_env.background_color = _world_env.background_color.lerp(target_fog, lerp_t)
	_world_env.fog_density = lerpf(_world_env.fog_density, target_fog_d, lerp_t)
	_world_env.ambient_light_color = _world_env.ambient_light_color.lerp(target_amb, lerp_t)
	_world_env.ambient_light_energy = lerpf(_world_env.ambient_light_energy, target_amb_e, lerp_t)
	_sun_light.light_color = _sun_light.light_color.lerp(target_sun, lerp_t)
	_sun_light.light_energy = lerpf(_sun_light.light_energy, target_sun_e, lerp_t)

	var pitch_deg := lerpf(-56.0, -28.0, sunset_factor * 0.5 + night_factor * 0.35)
	var yaw_deg := fmod(day_time * 360.0 + 32.0, 360.0)
	_sun_light.rotation_degrees = Vector3(pitch_deg, yaw_deg, 0.0)

	var mote_col: Color = atm.get("mote_color", Color(1.0, 0.94, 0.62, 0.85))
	world_builder.update_living_world(delta, player.global_position, mote_col, night_factor)


func _update_sanctuary_healing(delta: float) -> void:
	if _sanctuary == null or player == null:
		return
	var d := player.global_position.distance_to(_sanctuary.global_position)
	if d <= _sanctuary.interact_radius and player.hp < player.max_hp:
		_sanctuary_heal_accum += delta * 24.0
		if _sanctuary_heal_accum >= 6.0:
			var amt := floorf(_sanctuary_heal_accum)
			_sanctuary_heal_accum -= amt
			player.heal(amt)
			spawn_burst_ring(_sanctuary.global_position, 3.6, Color(0.32, 0.95, 0.72, 0.45))


func _update_nearby_interactable() -> void:
	var best: WorldInteractable = null
	var best_d := INF
	for it in _interactables:
		if not it.can_interact():
			continue
		var d := player.global_position.distance_to(it.global_position)
		if d <= it.interact_radius and d < best_d:
			best_d = d
			best = it

	_nearby_interactable = best
	var show_prompt := (best != null)
	var lbl := best.get_prompt_text() if best != null else ""
	if show_prompt != _last_prompt_visible or lbl != _last_prompt_label:
		_last_prompt_visible = show_prompt
		_last_prompt_label = lbl
		interactable_prompt_changed.emit(show_prompt, lbl)


func trigger_interact() -> void:
	if _nearby_interactable != null and player != null and player.is_alive():
		_nearby_interactable.trigger_interact()
		_update_nearby_interactable()


func _on_interactable_triggered(item: WorldInteractable) -> void:
	match item.kind:
		WorldInteractable.Kind.FORGE:
			AudioManager.play_sfx("click", -3.0, 0.04)
			forge_requested.emit(gold, forge_dmg_ranks, forge_armor_ranks)
		WorldInteractable.Kind.SHRINE:
			AudioManager.play_sfx("upgrade", -2.0, 0.04)
			spawn_burst_ring(item.global_position, 6.2, Color(0.42, 1.0, 0.62, 0.85))
			_cam_shake = 0.45
			score += 120 * world_tier
			gold += 75
			score_changed.emit(score)
			gold_changed.emit(gold)
			player.apply_shrine_blessing()
			player.gain_xp(85)
			quest_manager.on_shrine_cleansed(player.global_position)
			if quest_manager.shrines_cleansed >= quest_manager.shrines_total:
				banner_requested.emit("ALL SHRINES CLEANSED! HEAD NORTH TO DEADWOOD!")
			else:
				banner_requested.emit("%s CLEANSED! (+12%% DMG, +20 HP, +75G)" % item.title.to_upper())
		WorldInteractable.Kind.CHEST:
			AudioManager.play_sfx("pickup", -2.0, 0.06)
			spawn_burst_ring(item.global_position, 3.8, Color(1.0, 0.82, 0.26, 0.85))
			score += 80 * world_tier
			gold += 45
			score_changed.emit(score)
			gold_changed.emit(gold)
			spawn_loot_drop(item.global_position + Vector3(1.1, 0.0, 0.5), LootDrop.LootType.WEAPON)
			spawn_loot_drop(item.global_position + Vector3(-1.1, 0.0, 0.4), LootDrop.LootType.HEAL_ORB)
			spawn_loot_drop(item.global_position + Vector3(0.0, 0.0, 1.2), LootDrop.LootType.XP_CRYSTAL, 50)
			quest_manager.on_chest_opened(player.global_position)
			banner_requested.emit("%s OPENED! (+45G)" % item.title.to_upper())
		WorldInteractable.Kind.RELIC:
			AudioManager.play_sfx("pickup", -2.0, 0.12)
			spawn_burst_ring(item.global_position, 3.4, Color(0.32, 0.98, 0.88, 0.85))
			score += 60 * world_tier
			gold += 35
			score_changed.emit(score)
			gold_changed.emit(gold)
			player.gain_xp(40)
			quest_manager.on_relic_collected(player.global_position)
			banner_requested.emit("FOUND %s! (%d/%d RELICS)" % [
				item.title.to_upper(),
				quest_manager.relics_collected,
				quest_manager.relics_total,
			])


func _on_side_quest_completed(reward_title: String) -> void:
	if player == null or not player.is_alive():
		return
	AudioManager.play_sfx("upgrade", -1.0, 0.04)
	spawn_burst_ring(player.global_position, 5.2, Color(0.42, 1.0, 0.85, 0.9))
	if reward_title == "RELIC MASTER":
		player.apply_relic_master_bonus()
		gold += 100
		gold_changed.emit(gold)
		banner_requested.emit("SIDE QUEST COMPLETE: RELIC MASTER! (+8% CRIT, +8% SPD, +100G)")
	elif reward_title == "GUARDIAN SLAYER":
		player.apply_guardian_slayer_bonus()
		gold += 120
		gold_changed.emit(gold)
		banner_requested.emit("SIDE QUEST COMPLETE: GUARDIAN SLAYER! (+18% DMG, +30 HP, +120G)")


func alert_camp(cid: String) -> void:
	if cid == "":
		return
	for e in _enemy_pool:
		if e.state == Enemy.State.PATROL and e.camp_id == cid:
			e.alert_aggro()


func spawn_enemy_at(
	pos: Vector3,
	e_type: String,
	hp_mult: float,
	spd_mult: float,
	elite: bool,
	cid: String = "",
	aggro_r: float = 14.0,
	leash_r: float = 26.0,
	start_aggroed: bool = false
) -> void:
	for e in _enemy_pool:
		if e.state == Enemy.State.INACTIVE:
			e.spawn(self, pos, e_type, hp_mult, spd_mult, elite, cid, aggro_r, leash_r, start_aggroed)
			return


func boss_summon_minions(boss_pos: Vector3) -> void:
	AudioManager.play_sfx("spawn", -4.0, 0.08)
	spawn_burst_ring(boss_pos, 3.4, Color(0.55, 1.0, 0.45, 0.7))
	for i in 2:
		if get_active_enemy_count() >= GameConfig.MAX_ACTIVE_ENEMIES:
			return
		var ang := randf() * TAU
		var offset := Vector3(cos(ang), 0.0, sin(ang)) * 2.8
		var pos := boss_pos + offset
		var p2 := Vector2(pos.x, pos.z)
		if p2.length() > GameConfig.WORLD_RADIUS - 2.0:
			p2 = p2.normalized() * (GameConfig.WORLD_RADIUS - 2.0)
			pos = Vector3(p2.x, 0.0, p2.y)
		spawn_enemy_at(
			pos,
			"minion",
			1.0 + float(world_tier - 1) * 0.4,
			1.12,
			false,
			"camp_boss_altar",
			22.0,
			34.0,
			true
		)


func spawn_projectile(
	pos: Vector3,
	dir: Vector3,
	kind: Projectile.Kind,
	from_player: bool,
	speed: float,
	dmg: float,
	is_crit: bool = false,
	lifesteal: float = 0.0,
	pierce: int = 0,
	aoe: float = 0.0
) -> void:
	for p in _proj_pool:
		if not p.active:
			p.launch(self, pos, dir, kind, from_player, speed, dmg, is_crit, lifesteal, pierce, aoe)
			return


func spawn_loot_drop(pos: Vector3, l_type: LootDrop.LootType, xp_val: int = 35, forced_weapon_id: String = "") -> void:
	for l in _loot_pool:
		if not l.active:
			var w_id := forced_weapon_id
			if l_type == LootDrop.LootType.WEAPON and w_id == "":
				w_id = String(GameConfig.LOOT_WEAPON_IDS[randi() % GameConfig.LOOT_WEAPON_IDS.size()])
			l.spawn_drop(self, pos, l_type, w_id, xp_val)
			return


func spawn_burst_ring(pos: Vector3, radius: float, color: Color) -> void:
	for r in _ring_pool:
		if not bool(r["active"]):
			r["active"] = true
			r["timer"] = 0.0
			r["max_r"] = radius
			var mi: MeshInstance3D = r["mesh"]
			var mat: StandardMaterial3D = r["mat"]
			mi.position = Vector3(pos.x, 0.08, pos.z)
			mi.scale = Vector3(0.35, 1.0, 0.35)
			mat.albedo_color = color
			mat.emission = Color(color.r, color.g, color.b)
			mi.visible = true
			return


func spawn_damage_number(world_pos: Vector3, amount: float, color: Color, is_crit: bool = false, prefix: String = "") -> void:
	var slot: Dictionary = {}
	for d in _dmg_pool:
		if not bool(d["active"]):
			slot = d
			break
	if slot.is_empty():
		slot = _dmg_pool[0]

	slot["active"] = true
	slot["timer"] = 0.0
	slot["color"] = color
	slot["base_scale"] = 1.38 if is_crit else 1.0
	slot["vel_y"] = 2.4 if is_crit else 1.85

	var lbl: Label3D = slot["label"]
	var val_str := str(maxi(1, roundi(amount)))
	lbl.text = prefix + val_str + ("!" if is_crit else "")
	lbl.position = Vector3(
		world_pos.x + randf_range(-0.35, 0.35),
		world_pos.y + 1.85,
		world_pos.z + randf_range(-0.2, 0.2)
	)
	lbl.modulate = color
	lbl.outline_modulate = Color(0.05, 0.05, 0.06, 1.0)
	lbl.scale = Vector3.ONE * float(slot["base_scale"])
	lbl.visible = true


func get_active_enemies() -> Array[Enemy]:
	var list: Array[Enemy] = []
	for e in _enemy_pool:
		if e.state != Enemy.State.INACTIVE:
			list.append(e)
	return list


func get_active_enemy_count() -> int:
	var c := 0
	for e in _enemy_pool:
		if e.state != Enemy.State.INACTIVE:
			c += 1
	return c


func get_interactables() -> Array[WorldInteractable]:
	return _interactables


func add_camera_shake(amount: float) -> void:
	_cam_shake = maxf(_cam_shake, amount)


func grant_salvage_bonus(pos: Vector3, gold_amt: int, xp_amt: int) -> void:
	gold += gold_amt
	gold_changed.emit(gold)
	if player != null and player.is_alive():
		player.gain_xp(xp_amt)
	spawn_damage_number(pos, float(gold_amt), Color(1.0, 0.85, 0.25), false, "+G ")


func notify_boss_hp(hp_val: float, max_hp_val: float, active: bool) -> void:
	boss_hp_changed.emit(hp_val, max_hp_val, active)


func _on_enemy_killed(enemy: Enemy, pts: int, xp_val: int, gold_val: int, was_boss: bool, was_guardian: bool, cid: String) -> void:
	score += pts * world_tier
	gold += gold_val
	score_changed.emit(score)
	gold_changed.emit(gold)
	if player != null and player.is_alive():
		player.gain_xp(xp_val)
		player.add_ult_charge(50.0 if was_boss else (28.0 if was_guardian else 12.0))

	if was_boss:
		_cam_shake = 1.0
		spawn_burst_ring(enemy.global_position, 7.0, Color(1.0, 0.85, 0.28, 0.9))
		var epic_w: String = String(GameConfig.EPIC_LOOT_WEAPON_IDS[randi() % GameConfig.EPIC_LOOT_WEAPON_IDS.size()])
		spawn_loot_drop(enemy.global_position + Vector3(1.2, 0.0, 0.0), LootDrop.LootType.WEAPON, 0, epic_w)
		spawn_loot_drop(enemy.global_position + Vector3(-1.2, 0.0, 0.0), LootDrop.LootType.HEAL_ORB)
		spawn_loot_drop(enemy.global_position + Vector3(0.0, 0.0, 1.4), LootDrop.LootType.XP_CRYSTAL, 100)
		quest_manager.on_boss_defeated(player.global_position)
	elif was_guardian:
		_cam_shake = 0.65
		spawn_burst_ring(enemy.global_position, 5.2, Color(1.0, 0.72, 0.22, 0.9))
		var epic_w: String = String(GameConfig.EPIC_LOOT_WEAPON_IDS[randi() % GameConfig.EPIC_LOOT_WEAPON_IDS.size()])
		spawn_loot_drop(enemy.global_position + Vector3(1.0, 0.0, 0.4), LootDrop.LootType.WEAPON, 0, epic_w)
		spawn_loot_drop(enemy.global_position + Vector3(-1.0, 0.0, 0.4), LootDrop.LootType.HEAL_ORB)
		spawn_loot_drop(enemy.global_position + Vector3(0.0, 0.0, 1.1), LootDrop.LootType.XP_CRYSTAL, 55)
		quest_manager.on_guardian_defeated(player.global_position)
		banner_requested.emit("%s SLAIN! (+%dG)" % [enemy.display_name.to_upper(), gold_val])
	else:
		var r := randf()
		if r < 0.14:
			spawn_loot_drop(enemy.global_position, LootDrop.LootType.WEAPON)
		elif r < 0.34:
			spawn_loot_drop(enemy.global_position, LootDrop.LootType.HEAL_ORB)
		elif r < 0.50:
			spawn_loot_drop(enemy.global_position, LootDrop.LootType.XP_CRYSTAL, 20)

	if cid != "" and _camp_alive_counts.has(cid):
		var left: int = int(_camp_alive_counts[cid]) - 1
		_camp_alive_counts[cid] = maxi(0, left)
		if left == 0:
			quest_manager.on_camp_cleared(player.global_position)
			if not was_boss and not was_guardian:
				score += 50 * world_tier
				gold += 25
				score_changed.emit(score)
				gold_changed.emit(gold)
				banner_requested.emit("CAMP CLEARED! (+25G)")


func _on_player_died() -> void:
	player_died.emit(player.level, world_tier, score)
