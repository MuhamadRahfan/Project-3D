class_name WorldBuilder
extends Node3D

const COMMON_TREES: Array[String] = [
	"res://assets/nature/CommonTree_1.gltf",
	"res://assets/nature/CommonTree_2.gltf",
	"res://assets/nature/CommonTree_3.gltf",
	"res://assets/nature/CommonTree_4.gltf",
	"res://assets/nature/CommonTree_5.gltf",
]
const PINE_TREES: Array[String] = [
	"res://assets/nature/Pine_1.gltf",
	"res://assets/nature/Pine_2.gltf",
	"res://assets/nature/Pine_3.gltf",
	"res://assets/nature/Pine_4.gltf",
	"res://assets/nature/Pine_5.gltf",
]
const TWISTED_TREES: Array[String] = [
	"res://assets/nature/TwistedTree_1.gltf",
	"res://assets/nature/TwistedTree_2.gltf",
	"res://assets/nature/TwistedTree_3.gltf",
	"res://assets/nature/TwistedTree_4.gltf",
	"res://assets/nature/TwistedTree_5.gltf",
]
const DEAD_TREES: Array[String] = [
	"res://assets/nature/DeadTree_1.gltf",
	"res://assets/nature/DeadTree_2.gltf",
	"res://assets/nature/DeadTree_3.gltf",
	"res://assets/nature/DeadTree_4.gltf",
	"res://assets/nature/DeadTree_5.gltf",
]
const ROCKS: Array[String] = [
	"res://assets/nature/Rock_Medium_1.gltf",
	"res://assets/nature/Rock_Medium_2.gltf",
	"res://assets/nature/Rock_Medium_3.gltf",
]

var road_polylines: Array[PackedVector2Array] = []

var _rng := RandomNumberGenerator.new()
var _scene_cache: Dictionary = {}
var _keepout_zones: Array[Dictionary] = []
var _obstacle_positions: Array[Vector3] = []
var _props_root: Node3D = null
var _colliders_body: StaticBody3D = null
var _motes: Array[Dictionary] = []
var _mote_mat: StandardMaterial3D = null
var _lantern_glow_mat: StandardMaterial3D = null
var _water_mats: Array[StandardMaterial3D] = []
var _water_time: float = 0.0


func build_world() -> void:
	_rng.seed = 20261203
	_keepout_zones.clear()
	_obstacle_positions.clear()
	road_polylines.clear()
	_motes.clear()
	_water_mats.clear()

	_props_root = Node3D.new()
	_props_root.name = "WorldProps"
	add_child(_props_root)

	_colliders_body = StaticBody3D.new()
	_colliders_body.name = "WorldColliders"
	_colliders_body.collision_layer = 4
	_colliders_body.collision_mask = 0
	add_child(_colliders_body)

	_register_keepout_zones()
	_build_ground_layers()
	_build_ponds()
	_build_stone_roads()
	_build_road_lanterns()
	_build_biome_trees_and_rocks()
	_build_perimeter_forest()
	_build_mid_foliage()
	_build_ground_cover_multimeshes()
	_build_ambient_motes()


func get_biome_at(world_pos: Vector3) -> Dictionary:
	var p2 := Vector2(world_pos.x, world_pos.z)
	var best_id := "sanctuary"
	var best_score := INF
	for bid_v in GameConfig.BIOMES.keys():
		var bid: String = String(bid_v)
		var b: Dictionary = GameConfig.BIOMES[bid]
		var center: Vector2 = b["center"]
		var radius: float = float(b["radius"])
		var norm_dist := p2.distance_to(center) / maxf(radius, 1.0)
		if bid == "sanctuary" and p2.length() <= radius * 0.92:
			return b
		if norm_dist < best_score:
			best_score = norm_dist
			best_id = bid
	return GameConfig.BIOMES[best_id] as Dictionary


func get_blended_atmosphere(world_pos: Vector3) -> Dictionary:
	var p2 := Vector2(world_pos.x, world_pos.z)
	var total_w := 0.0
	var fog_col := Color(0.0, 0.0, 0.0, 1.0)
	var amb_col := Color(0.0, 0.0, 0.0, 1.0)
	var sun_col := Color(0.0, 0.0, 0.0, 1.0)
	var mote_col := Color(0.0, 0.0, 0.0, 1.0)
	var fog_dens := 0.0
	var amb_energy := 0.0
	var sun_energy := 0.0

	for bid_v in GameConfig.BIOMES.keys():
		var b: Dictionary = GameConfig.BIOMES[bid_v]
		var center: Vector2 = b["center"]
		var radius: float = float(b["radius"])
		var d := p2.distance_to(center)
		var w := 1.0 / pow(maxf(d / radius, 0.22), 2.4)
		total_w += w
		fog_col += (b["fog_color"] as Color) * w
		amb_col += (b["ambient_color"] as Color) * w
		sun_col += (b["sun_color"] as Color) * w
		mote_col += (b.get("mote_color", Color(1.0, 0.94, 0.62, 0.85)) as Color) * w
		fog_dens += float(b["fog_density"]) * w
		amb_energy += float(b["ambient_energy"]) * w
		sun_energy += float(b["sun_energy"]) * w

	if total_w <= 0.0001:
		return GameConfig.BIOMES["sanctuary"] as Dictionary

	return {
		"fog_color": fog_col / total_w,
		"fog_density": fog_dens / total_w,
		"ambient_color": amb_col / total_w,
		"ambient_energy": amb_energy / total_w,
		"sun_color": sun_col / total_w,
		"sun_energy": sun_energy / total_w,
		"mote_color": mote_col / total_w,
	}


func _register_keepout_zones() -> void:
	# Center Sanctuary clearing
	_keepout_zones.append({"pos": Vector2(0.0, 0.0), "r": 12.5})
	# Boss altar clearing
	_keepout_zones.append({"pos": Vector2(GameConfig.BOSS_ALTAR_POS.x, GameConfig.BOSS_ALTAR_POS.z), "r": 14.5})
	# Forest ponds
	for pond_v in GameConfig.WORLD_PONDS:
		var pond: Dictionary = pond_v
		var pp: Vector2 = pond["pos"]
		var pr: float = float(pond["radius"])
		_keepout_zones.append({"pos": pp, "r": pr + 2.8})
	# All interactables
	for item_v in GameConfig.WORLD_INTERACTABLES:
		var item: Dictionary = item_v
		var p: Vector3 = item["pos"]
		var kind_s: String = String(item["kind"])
		var r: float = 8.5 if kind_s == "shrine" else (4.5 if kind_s == "relic" else 6.5)
		_keepout_zones.append({"pos": Vector2(p.x, p.z), "r": r})
	# All enemy camps so enemies have room to fight
	for camp_v in GameConfig.WORLD_CAMPS:
		var camp: Dictionary = camp_v
		var p: Vector3 = camp["pos"]
		_keepout_zones.append({"pos": Vector2(p.x, p.z), "r": 8.0})


func _build_ground_layers() -> void:
	# Main forest floor base
	var base_mi := MeshInstance3D.new()
	var base_disc := CylinderMesh.new()
	base_disc.top_radius = GameConfig.WORLD_RADIUS + 28.0
	base_disc.bottom_radius = GameConfig.WORLD_RADIUS + 28.0
	base_disc.height = 0.6
	base_disc.radial_segments = 48
	base_mi.mesh = base_disc
	base_mi.position = Vector3(0.0, -0.30, 0.0)
	var base_mat := StandardMaterial3D.new()
	base_mat.albedo_color = Color(0.17, 0.28, 0.18)
	base_mat.roughness = 0.96
	base_mi.material_override = base_mat
	add_child(base_mi)

	# Handcrafted biome ground patches layered gently
	var layer_y := 0.008
	var order: Array[String] = ["pinewoods", "meadow", "mushroom", "deadwood", "sanctuary"]
	for bid in order:
		var b: Dictionary = GameConfig.BIOMES[bid]
		var center: Vector2 = b["center"]
		var rad: float = float(b["radius"])
		var col: Color = b["ground_color"]
		_spawn_ground_patch(center, rad + 4.0, layer_y, col)
		layer_y += 0.003
		# Subtle organic sub-lobes so biomes don't look like rigid circles
		for i in 4:
			var ang := float(i) * (TAU * 0.25) + _rng.randf_range(-0.35, 0.35)
			var off := Vector2(cos(ang), sin(ang)) * (rad * 0.45)
			var sub_col := col.lightened(_rng.randf_range(-0.04, 0.05))
			_spawn_ground_patch(center + off, rad * _rng.randf_range(0.55, 0.72), layer_y, sub_col)
			layer_y += 0.001

	# Inner sunlit dirt/moss ring around Sanctuary hearth & Deadwood Boss Altar
	_spawn_ground_patch(Vector2.ZERO, 9.5, layer_y + 0.003, Color(0.32, 0.42, 0.24))
	_spawn_ground_patch(
		Vector2(GameConfig.BOSS_ALTAR_POS.x, GameConfig.BOSS_ALTAR_POS.z),
		12.5,
		layer_y + 0.005,
		Color(0.13, 0.11, 0.17)
	)


func _spawn_ground_patch(center: Vector2, radius: float, y_top: float, col: Color) -> void:
	var mi := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = radius
	disc.bottom_radius = radius + 0.8
	disc.height = 0.04
	disc.radial_segments = 28
	mi.mesh = disc
	mi.position = Vector3(center.x, y_top - 0.02, center.y)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.96
	mi.material_override = mat
	add_child(mi)


func _build_stone_roads() -> void:
	var round_wide := _get_scene("res://assets/nature/RockPath_Round_Wide.gltf")
	var round_thin := _get_scene("res://assets/nature/RockPath_Round_Thin.gltf")
	var round_sm1 := _get_scene("res://assets/nature/RockPath_Round_Small_1.gltf")
	var round_sm2 := _get_scene("res://assets/nature/RockPath_Round_Small_2.gltf")
	var sq_wide := _get_scene("res://assets/nature/RockPath_Square_Wide.gltf")
	var sq_thin := _get_scene("res://assets/nature/RockPath_Square_Thin.gltf")
	var sq_sm1 := _get_scene("res://assets/nature/RockPath_Square_Small_1.gltf")

	# 4 scenic trails radiating from Sunlit Sanctuary
	var trail_west := PackedVector2Array([
		Vector2(-6.0, 0.0),
		Vector2(-16.0, -3.0),
		Vector2(-28.0, -6.0),
		Vector2(-38.0, -10.0),
		Vector2(-46.0, -12.0),
	])
	var trail_south := PackedVector2Array([
		Vector2(0.0, 6.0),
		Vector2(-3.0, 18.0),
		Vector2(-4.0, 30.0),
		Vector2(0.0, 41.0),
		Vector2(4.0, 48.0),
	])
	var trail_east := PackedVector2Array([
		Vector2(6.0, 0.0),
		Vector2(18.0, -2.0),
		Vector2(30.0, -5.0),
		Vector2(40.0, -8.0),
		Vector2(46.0, -10.0),
	])
	var trail_north := PackedVector2Array([
		Vector2(0.0, -6.0),
		Vector2(2.0, -18.0),
		Vector2(0.0, -31.0),
		Vector2(-1.0, -42.0),
		Vector2(0.0, -50.0),
	])

	road_polylines.assign([trail_west, trail_south, trail_east, trail_north])

	var round_set: Array[PackedScene] = _compact_scenes([round_wide, round_thin, round_sm1, round_sm2])
	var sq_set: Array[PackedScene] = _compact_scenes([sq_wide, sq_thin, sq_sm1])

	_lay_stone_trail(trail_west, round_set, 2.55)
	_lay_stone_trail(trail_south, round_set, 2.55)
	_lay_stone_trail(trail_east, round_set, 2.65)
	_lay_stone_trail(trail_north, sq_set, 2.50)

	# Stone ring plaza around Sanctuary hearth
	if round_wide != null:
		for i in 10:
			var ang := (float(i) / 10.0) * TAU
			var inst := round_wide.instantiate() as Node3D
			inst.position = Vector3(cos(ang) * 4.4, 0.04, sin(ang) * 4.4)
			inst.rotation.y = -ang + PI * 0.5
			inst.scale = Vector3.ONE * 1.15
			_props_root.add_child(inst)

	# Ancient square ruins ring around Deadwood Boss Altar
	if sq_wide != null:
		for i in 14:
			var ang := (float(i) / 14.0) * TAU
			var inst := sq_wide.instantiate() as Node3D
			inst.position = Vector3(
				GameConfig.BOSS_ALTAR_POS.x + cos(ang) * 8.2,
				0.04,
				GameConfig.BOSS_ALTAR_POS.z + sin(ang) * 8.2
			)
			inst.rotation.y = -ang + PI * 0.5
			inst.scale = Vector3.ONE * 1.3
			_props_root.add_child(inst)


func _lay_stone_trail(pts: PackedVector2Array, scenes: Array[PackedScene], step: float) -> void:
	if scenes.is_empty() or pts.size() < 2:
		return
	for seg in range(pts.size() - 1):
		var a := pts[seg]
		var b := pts[seg + 1]
		var diff := b - a
		var length := diff.length()
		var dir := diff / maxf(length, 0.001)
		var yaw := atan2(dir.x, dir.y)
		var steps := maxi(1, int(floor(length / step)))
		for s in range(steps):
			var t := float(s) / float(steps)
			var p := a.lerp(b, t)
			var jitter := Vector2(-dir.y, dir.x) * _rng.randf_range(-0.32, 0.32)
			var pos2 := p + jitter
			var idx := 0 if (s % 3 != 2 or scenes.size() < 2) else (_rng.randi() % scenes.size())
			var sc := scenes[idx]
			var inst := sc.instantiate() as Node3D
			inst.position = Vector3(pos2.x, 0.04, pos2.y)
			inst.rotation.y = yaw + _rng.randf_range(-0.22, 0.22)
			var scale_v := _rng.randf_range(1.10, 1.32)
			inst.scale = Vector3(scale_v, 1.0, scale_v)
			_props_root.add_child(inst)


func _build_biome_trees_and_rocks() -> void:
	var common_sc := _load_scene_list(COMMON_TREES)
	var pine_sc := _load_scene_list(PINE_TREES)
	var twisted_sc := _load_scene_list(TWISTED_TREES)
	var dead_sc := _load_scene_list(DEAD_TREES)
	var rock_sc := _load_scene_list(ROCKS)

	# Scatter biome-appropriate trees inside playable world (with physical trunk colliders)
	var placed := 0
	var attempts := 0
	while placed < 105 and attempts < 850:
		attempts += 1
		var ang := _rng.randf() * TAU
		var dist := sqrt(_rng.randf()) * (GameConfig.WORLD_RADIUS - 4.5)
		var pos2 := Vector2(cos(ang) * dist, sin(ang) * dist)
		if _is_blocked_for_obstacle(pos2, 4.2):
			continue

		var biome := get_biome_at(Vector3(pos2.x, 0.0, pos2.y))
		var bid := String(biome["id"])
		var sc: PackedScene = null
		var scale_v := 1.0
		var col_r := 0.72

		match bid:
			"sanctuary":
				if pos2.length() < 14.5:
					continue
				sc = common_sc[_rng.randi() % common_sc.size()] if not common_sc.is_empty() else null
				scale_v = _rng.randf_range(0.92, 1.18)
				col_r = 0.72 * scale_v
			"pinewoods":
				sc = pine_sc[_rng.randi() % pine_sc.size()] if not pine_sc.is_empty() else null
				scale_v = _rng.randf_range(0.95, 1.28)
				col_r = 0.70 * scale_v
			"meadow":
				sc = common_sc[_rng.randi() % common_sc.size()] if not common_sc.is_empty() else null
				scale_v = _rng.randf_range(0.88, 1.15)
				col_r = 0.70 * scale_v
			"mushroom":
				sc = twisted_sc[_rng.randi() % twisted_sc.size()] if not twisted_sc.is_empty() else null
				scale_v = _rng.randf_range(0.46, 0.62)
				col_r = 0.85 * scale_v
			"deadwood":
				sc = dead_sc[_rng.randi() % dead_sc.size()] if not dead_sc.is_empty() else null
				scale_v = _rng.randf_range(0.80, 1.05)
				col_r = 0.75 * scale_v

		if sc == null:
			continue
		var inst := sc.instantiate() as Node3D
		inst.position = Vector3(pos2.x, 0.0, pos2.y)
		inst.rotation.y = _rng.randf() * TAU
		inst.scale = Vector3.ONE * scale_v
		_props_root.add_child(inst)
		_add_cylinder_collider(pos2, col_r, 3.6)
		_obstacle_positions.append(Vector3(pos2.x, 0.0, pos2.y))
		placed += 1

	# Scatter solid Stylized Nature boulders across biomes
	var rocks_placed := 0
	attempts = 0
	while rocks_placed < 36 and attempts < 400 and not rock_sc.is_empty():
		attempts += 1
		var ang := _rng.randf() * TAU
		var dist := sqrt(_rng.randf()) * (GameConfig.WORLD_RADIUS - 5.5)
		var pos2 := Vector2(cos(ang) * dist, sin(ang) * dist)
		if _is_blocked_for_obstacle(pos2, 3.6):
			continue
		var sc := rock_sc[_rng.randi() % rock_sc.size()]
		var scale_v := _rng.randf_range(0.75, 1.25)
		var inst := sc.instantiate() as Node3D
		inst.position = Vector3(pos2.x, 0.0, pos2.y)
		inst.rotation.y = _rng.randf() * TAU
		inst.scale = Vector3.ONE * scale_v
		_props_root.add_child(inst)
		_add_cylinder_collider(pos2, 1.25 * scale_v, 2.2)
		_obstacle_positions.append(Vector3(pos2.x, 0.0, pos2.y))
		rocks_placed += 1


func _build_perimeter_forest() -> void:
	var common_sc := _load_scene_list(COMMON_TREES)
	var pine_sc := _load_scene_list(PINE_TREES)
	var twisted_sc := _load_scene_list(TWISTED_TREES)
	var dead_sc := _load_scene_list(DEAD_TREES)
	var rock_sc := _load_scene_list(ROCKS)

	# Dense outer forest curtain so the world feels boundless
	var count := 92
	for i in count:
		var ang := (float(i) / float(count)) * TAU + _rng.randf_range(-0.03, 0.03)
		var dist := GameConfig.WORLD_RADIUS + _rng.randf_range(1.2, 10.5)
		var pos2 := Vector2(cos(ang) * dist, sin(ang) * dist)
		var biome := get_biome_at(Vector3(pos2.x, 0.0, pos2.y))
		var bid := String(biome["id"])

		var sc: PackedScene = null
		var scale_v := 1.15
		match bid:
			"pinewoods":
				sc = pine_sc[i % pine_sc.size()] if not pine_sc.is_empty() else null
				scale_v = _rng.randf_range(1.15, 1.55)
			"mushroom":
				sc = twisted_sc[i % twisted_sc.size()] if not twisted_sc.is_empty() else null
				scale_v = _rng.randf_range(0.55, 0.76)
			"deadwood":
				sc = dead_sc[i % dead_sc.size()] if not dead_sc.is_empty() else null
				scale_v = _rng.randf_range(1.0, 1.38)
			_:
				sc = common_sc[i % common_sc.size()] if not common_sc.is_empty() else null
				scale_v = _rng.randf_range(1.10, 1.48)

		if sc == null:
			continue
		var inst := sc.instantiate() as Node3D
		inst.position = Vector3(pos2.x, 0.0, pos2.y)
		inst.rotation.y = _rng.randf() * TAU
		inst.scale = Vector3.ONE * scale_v
		_props_root.add_child(inst)

	# Accent perimeter boulders
	if not rock_sc.is_empty():
		for i in 36:
			var ang := (float(i) / 36.0) * TAU + _rng.randf_range(-0.08, 0.08)
			var dist := GameConfig.WORLD_RADIUS + _rng.randf_range(0.5, 4.5)
			var inst := rock_sc[i % rock_sc.size()].instantiate() as Node3D
			inst.position = Vector3(cos(ang) * dist, 0.0, sin(ang) * dist)
			inst.rotation.y = _rng.randf() * TAU
			inst.scale = Vector3.ONE * _rng.randf_range(1.1, 1.65)
			_props_root.add_child(inst)


func _build_mid_foliage() -> void:
	var bush_plain := _get_scene("res://assets/nature/Bush_Common.gltf")
	var bush_flw := _get_scene("res://assets/nature/Bush_Common_Flowers.gltf")
	var fern := _get_scene("res://assets/nature/Fern_1.gltf")
	var mush_common := _get_scene("res://assets/nature/Mushroom_Common.gltf")
	var mush_laet := _get_scene("res://assets/nature/Mushroom_Laetiporus.gltf")
	var plant1 := _get_scene("res://assets/nature/Plant_1.gltf")
	var plant1_big := _get_scene("res://assets/nature/Plant_1_Big.gltf")
	var plant7 := _get_scene("res://assets/nature/Plant_7.gltf")
	var plant7_big := _get_scene("res://assets/nature/Plant_7_Big.gltf")

	for i in 125:
		var ang := _rng.randf() * TAU
		var dist := sqrt(_rng.randf()) * (GameConfig.WORLD_RADIUS - 2.0)
		var pos2 := Vector2(cos(ang) * dist, sin(ang) * dist)
		if _dist_to_roads(pos2) < 2.3 or pos2.length() < 6.0:
			continue
		var biome := get_biome_at(Vector3(pos2.x, 0.0, pos2.y))
		var bid := String(biome["id"])

		var sc: PackedScene = null
		var scale_v := 0.9
		var r := _rng.randf()
		match bid:
			"sanctuary", "meadow":
				if r < 0.42:
					sc = bush_flw
					scale_v = _rng.randf_range(0.75, 1.10)
				elif r < 0.72:
					sc = bush_plain
					scale_v = _rng.randf_range(0.70, 1.05)
				elif r < 0.88:
					sc = plant1
					scale_v = _rng.randf_range(0.55, 0.82)
				else:
					sc = fern
					scale_v = _rng.randf_range(0.20, 0.28)
			"pinewoods":
				if r < 0.45:
					sc = fern
					scale_v = _rng.randf_range(0.22, 0.34)
				elif r < 0.72:
					sc = bush_plain
					scale_v = _rng.randf_range(0.75, 1.08)
				elif r < 0.88:
					sc = plant1_big
					scale_v = _rng.randf_range(0.36, 0.52)
				else:
					sc = mush_common
					scale_v = _rng.randf_range(1.1, 1.7)
			"mushroom":
				if r < 0.38:
					sc = mush_laet
					scale_v = _rng.randf_range(1.0, 1.65)
				elif r < 0.72:
					sc = mush_common
					scale_v = _rng.randf_range(1.2, 2.0)
				elif r < 0.88:
					sc = plant7_big
					scale_v = _rng.randf_range(0.85, 1.25)
				else:
					sc = fern
					scale_v = _rng.randf_range(0.22, 0.32)
			"deadwood":
				if r < 0.45:
					sc = plant7
					scale_v = _rng.randf_range(0.75, 1.10)
				elif r < 0.75:
					sc = mush_common
					scale_v = _rng.randf_range(1.0, 1.55)
				else:
					sc = bush_plain
					scale_v = _rng.randf_range(0.60, 0.88)

		if sc == null:
			continue
		var inst := sc.instantiate() as Node3D
		inst.position = Vector3(pos2.x, 0.0, pos2.y)
		inst.rotation.y = _rng.randf() * TAU
		inst.scale = Vector3.ONE * scale_v
		_props_root.add_child(inst)


func _build_ground_cover_multimeshes() -> void:
	# Lush high-FPS batched ground cover across the 5 Stylized Nature biomes
	_spawn_biome_multimesh(
		"res://assets/nature/Grass_Common_Short.gltf",
		["sanctuary", "meadow", "pinewoods"],
		240, 0.38, 0.56
	)
	_spawn_biome_multimesh(
		"res://assets/nature/Grass_Common_Tall.gltf",
		["sanctuary", "meadow", "pinewoods"],
		180, 0.32, 0.46
	)
	_spawn_biome_multimesh(
		"res://assets/nature/Grass_Wispy_Short.gltf",
		["mushroom", "deadwood", "pinewoods"],
		180, 0.42, 0.62
	)
	_spawn_biome_multimesh(
		"res://assets/nature/Grass_Wispy_Tall.gltf",
		["mushroom", "deadwood"],
		130, 0.36, 0.50
	)
	_spawn_biome_multimesh(
		"res://assets/nature/Flower_3_Group.gltf",
		["sanctuary", "meadow"],
		95, 0.30, 0.44
	)
	_spawn_biome_multimesh(
		"res://assets/nature/Flower_4_Group.gltf",
		["sanctuary", "meadow"],
		95, 0.26, 0.38
	)
	_spawn_biome_multimesh(
		"res://assets/nature/Clover_1.gltf",
		["sanctuary", "meadow", "pinewoods"],
		110, 0.36, 0.52
	)
	_spawn_biome_multimesh(
		"res://assets/nature/Petal_1.gltf",
		["sanctuary", "meadow"],
		75, 0.80, 1.25
	)
	_spawn_biome_multimesh(
		"res://assets/nature/Pebble_Round_1.gltf",
		["sanctuary", "meadow", "pinewoods", "mushroom"],
		95, 0.90, 1.55
	)
	_spawn_biome_multimesh(
		"res://assets/nature/Pebble_Square_1.gltf",
		["deadwood", "mushroom"],
		80, 1.00, 1.70
	)


func _spawn_biome_multimesh(
	gltf_path: String,
	allowed_biomes: Array,
	target_count: int,
	min_scale: float,
	max_scale: float
) -> void:
	var sc := _get_scene(gltf_path)
	if sc == null:
		return
	var temp := sc.instantiate()
	var mi := _find_first_mesh_instance(temp)
	if mi == null or mi.mesh == null:
		temp.free()
		return

	var transforms: Array[Transform3D] = []
	var attempts := 0
	var max_attempts := target_count * 6
	while transforms.size() < target_count and attempts < max_attempts:
		attempts += 1
		var ang := _rng.randf() * TAU
		var dist := sqrt(_rng.randf()) * (GameConfig.WORLD_RADIUS + 2.0)
		var pos2 := Vector2(cos(ang) * dist, sin(ang) * dist)
		if _dist_to_roads(pos2) < 1.85 or _is_inside_pond(pos2, 0.8):
			continue
		var biome := get_biome_at(Vector3(pos2.x, 0.0, pos2.y))
		var bid := String(biome["id"])
		if not allowed_biomes.has(bid):
			continue
		var basis := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(min_scale, max_scale))
		transforms.append(Transform3D(basis, Vector3(pos2.x, 0.015, pos2.y)))

	if transforms.is_empty():
		temp.free()
		return

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mi.mesh
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])

	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	add_child(mmi)
	temp.free()


func _add_cylinder_collider(pos2: Vector2, radius: float, height: float) -> void:
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = radius
	cyl.height = height
	cs.shape = cyl
	cs.position = Vector3(pos2.x, height * 0.5, pos2.y)
	_colliders_body.add_child(cs)


func _is_blocked_for_obstacle(pos2: Vector2, min_spacing: float) -> bool:
	if _dist_to_roads(pos2) < 3.6:
		return true
	for z in _keepout_zones:
		var zp: Vector2 = z["pos"]
		var zr: float = float(z["r"])
		if pos2.distance_to(zp) < zr:
			return true
	for op in _obstacle_positions:
		var dx := op.x - pos2.x
		var dz := op.z - pos2.y
		if dx * dx + dz * dz < min_spacing * min_spacing:
			return true
	return false


func _dist_to_roads(pt: Vector2) -> float:
	var best := INF
	for poly: PackedVector2Array in road_polylines:
		for i in range(poly.size() - 1):
			var d := _dist_point_to_segment(pt, poly[i], poly[i + 1])
			if d < best:
				best = d
	return best


func _dist_point_to_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var len_sq := ab.length_squared()
	if len_sq < 0.0001:
		return p.distance_to(a)
	var t := clampf((p - a).dot(ab) / len_sq, 0.0, 1.0)
	return p.distance_to(a + ab * t)


func _get_scene(path: String) -> PackedScene:
	if _scene_cache.has(path):
		return _scene_cache[path] as PackedScene
	var sc := load(path) as PackedScene
	_scene_cache[path] = sc
	return sc


func _load_scene_list(paths: Array[String]) -> Array[PackedScene]:
	var out: Array[PackedScene] = []
	for p in paths:
		var sc := _get_scene(p)
		if sc != null:
			out.append(sc)
	return out


func _compact_scenes(arr: Array) -> Array[PackedScene]:
	var out: Array[PackedScene] = []
	for item in arr:
		if item is PackedScene:
			out.append(item)
	return out


func _find_first_mesh_instance(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D:
		return node
	for ch in node.get_children():
		var f := _find_first_mesh_instance(ch)
		if f != null:
			return f
	return null


func _is_inside_pond(pos2: Vector2, margin: float = 0.0) -> bool:
	for pond_v in GameConfig.WORLD_PONDS:
		var pond: Dictionary = pond_v
		var pp: Vector2 = pond["pos"]
		var pr: float = float(pond["radius"]) + margin
		if pos2.distance_to(pp) < pr:
			return true
	return false


func _build_ponds() -> void:
	var rock_sc := _load_scene_list(ROCKS)
	var fern_sc := _get_scene("res://assets/nature/Fern_1.gltf")
	var plant_sc := _get_scene("res://assets/nature/Plant_7_Big.gltf")
	var step_sc := _get_scene("res://assets/nature/RockPath_Round_Small_1.gltf")

	for pond_v in GameConfig.WORLD_PONDS:
		var pond: Dictionary = pond_v
		var pp: Vector2 = pond["pos"]
		var pr: float = float(pond["radius"])
		var wcol: Color = pond["color"]

		# Pebble/sandy shoreline rim
		var rim_mi := MeshInstance3D.new()
		var rim_mesh := CylinderMesh.new()
		rim_mesh.top_radius = pr + 1.15
		rim_mesh.bottom_radius = pr + 1.5
		rim_mesh.height = 0.05
		rim_mesh.radial_segments = 24
		rim_mi.mesh = rim_mesh
		rim_mi.position = Vector3(pp.x, 0.025, pp.y)
		var rim_mat := StandardMaterial3D.new()
		rim_mat.albedo_color = Color(0.38, 0.36, 0.28)
		rim_mat.roughness = 0.94
		rim_mi.material_override = rim_mat
		add_child(rim_mi)

		# Shimmering stylized water surface
		var water_mi := MeshInstance3D.new()
		var water_mesh := CylinderMesh.new()
		water_mesh.top_radius = pr
		water_mesh.bottom_radius = pr
		water_mesh.height = 0.06
		water_mesh.radial_segments = 24
		water_mi.mesh = water_mesh
		water_mi.position = Vector3(pp.x, 0.05, pp.y)
		var wmat := StandardMaterial3D.new()
		wmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		wmat.albedo_color = wcol
		wmat.roughness = 0.18
		wmat.metallic = 0.15
		wmat.emission_enabled = true
		wmat.emission = Color(wcol.r * 0.6, wcol.g * 0.85, wcol.b * 0.95)
		wmat.emission_energy_multiplier = 0.35
		water_mi.material_override = wmat
		add_child(water_mi)
		_water_mats.append(wmat)

		# Decorative boulders, ferns & shore plants around rim
		for i in 7:
			var ang := (float(i) / 7.0) * TAU + _rng.randf_range(-0.2, 0.2)
			var shore := pp + Vector2(cos(ang), sin(ang)) * (pr + _rng.randf_range(0.3, 1.3))
			if i % 2 == 0 and not rock_sc.is_empty():
				var r_inst := rock_sc[i % rock_sc.size()].instantiate() as Node3D
				var sc_v := _rng.randf_range(0.65, 1.05)
				r_inst.position = Vector3(shore.x, 0.0, shore.y)
				r_inst.rotation.y = _rng.randf() * TAU
				r_inst.scale = Vector3.ONE * sc_v
				_props_root.add_child(r_inst)
				_add_cylinder_collider(shore, 1.0 * sc_v, 1.8)
			elif fern_sc != null:
				var f_inst := fern_sc.instantiate() as Node3D
				f_inst.position = Vector3(shore.x, 0.0, shore.y)
				f_inst.rotation.y = _rng.randf() * TAU
				f_inst.scale = Vector3.ONE * _rng.randf_range(0.22, 0.30)
				_props_root.add_child(f_inst)
			if plant_sc != null:
				var p_shore := pp + Vector2(cos(ang + 0.35), sin(ang + 0.35)) * (pr + 0.6)
				var p_inst := plant_sc.instantiate() as Node3D
				p_inst.position = Vector3(p_shore.x, 0.0, p_shore.y)
				p_inst.rotation.y = _rng.randf() * TAU
				p_inst.scale = Vector3.ONE * _rng.randf_range(0.8, 1.15)
				_props_root.add_child(p_inst)

		# Walkable stepping stones across pond edge
		if step_sc != null:
			for s in 3:
				var st_ang := float(s) * 0.45 + 0.8
				var st_p := pp + Vector2(cos(st_ang), sin(st_ang)) * (pr * 0.52)
				var st_inst := step_sc.instantiate() as Node3D
				st_inst.position = Vector3(st_p.x, 0.09, st_p.y)
				st_inst.rotation.y = _rng.randf() * TAU
				st_inst.scale = Vector3.ONE * 1.1
				_props_root.add_child(st_inst)


func _build_road_lanterns() -> void:
	var post_mat := StandardMaterial3D.new()
	post_mat.albedo_color = Color(0.32, 0.22, 0.14)
	post_mat.roughness = 0.88

	_lantern_glow_mat = StandardMaterial3D.new()
	_lantern_glow_mat.albedo_color = Color(1.0, 0.86, 0.45)
	_lantern_glow_mat.emission_enabled = true
	_lantern_glow_mat.emission = Color(1.0, 0.78, 0.28)
	_lantern_glow_mat.emission_energy_multiplier = 1.6

	var post_mesh := CylinderMesh.new()
	post_mesh.top_radius = 0.08
	post_mesh.bottom_radius = 0.12
	post_mesh.height = 2.35
	post_mesh.radial_segments = 6

	var bulb_mesh := SphereMesh.new()
	bulb_mesh.radius = 0.22
	bulb_mesh.height = 0.44
	bulb_mesh.radial_segments = 8
	bulb_mesh.rings = 5

	for poly: PackedVector2Array in road_polylines:
		if poly.size() < 3:
			continue
		for idx: int in [1, 3]:
			if idx >= poly.size():
				continue
			var pt: Vector2 = poly[idx]
			var prev: Vector2 = poly[idx - 1]
			var dir := (pt - prev).normalized()
			var side := Vector2(-dir.y, dir.x) * (2.6 if idx % 2 == 1 else -2.6)
			var lpos := pt + side

			var holder := Node3D.new()
			holder.position = Vector3(lpos.x, 0.0, lpos.y)
			_props_root.add_child(holder)

			var p_mi := MeshInstance3D.new()
			p_mi.mesh = post_mesh
			p_mi.position = Vector3(0.0, 1.175, 0.0)
			p_mi.material_override = post_mat
			holder.add_child(p_mi)

			var b_mi := MeshInstance3D.new()
			b_mi.mesh = bulb_mesh
			b_mi.position = Vector3(0.0, 2.45, 0.0)
			b_mi.material_override = _lantern_glow_mat
			holder.add_child(b_mi)


func _build_ambient_motes() -> void:
	_mote_mat = StandardMaterial3D.new()
	_mote_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mote_mat.albedo_color = Color(1.0, 0.94, 0.62, 0.85)
	_mote_mat.emission_enabled = true
	_mote_mat.emission = Color(1.0, 0.90, 0.52)
	_mote_mat.emission_energy_multiplier = 2.2
	_mote_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	var sphere := SphereMesh.new()
	sphere.radius = 0.09
	sphere.height = 0.18
	sphere.radial_segments = 6
	sphere.rings = 4

	var mote_root := Node3D.new()
	mote_root.name = "AmbientMotes"
	add_child(mote_root)

	for i in 30:
		var mi := MeshInstance3D.new()
		mi.mesh = sphere
		mi.material_override = _mote_mat
		mote_root.add_child(mi)
		_motes.append({
			"node": mi,
			"offset": Vector3(
				_rng.randf_range(-16.0, 16.0),
				_rng.randf_range(0.6, 4.2),
				_rng.randf_range(-16.0, 16.0)
			),
			"phase": _rng.randf() * TAU,
			"speed": _rng.randf_range(0.8, 1.7),
			"drift": Vector2(_rng.randf_range(-0.6, 0.6), _rng.randf_range(-0.6, 0.6)),
		})


func update_living_world(delta: float, focus_pos: Vector3, target_mote_color: Color, night_factor: float = 0.0) -> void:
	_water_time += delta
	var shimmer := 0.28 + sin(_water_time * 2.2) * 0.10 + night_factor * 0.18
	for wm in _water_mats:
		wm.emission_energy_multiplier = shimmer

	if _lantern_glow_mat != null:
		var flicker := sin(_water_time * 5.2) * 0.16
		_lantern_glow_mat.emission_energy_multiplier = lerpf(1.3, 4.4, night_factor) + flicker

	if _mote_mat != null:
		var lt := minf(1.0, delta * 2.5)
		_mote_mat.albedo_color = _mote_mat.albedo_color.lerp(target_mote_color, lt)
		_mote_mat.emission = _mote_mat.emission.lerp(Color(target_mote_color.r, target_mote_color.g, target_mote_color.b), lt)
		_mote_mat.emission_energy_multiplier = lerpf(1.9, 3.6, night_factor)

	for m in _motes:
		var phase: float = float(m["phase"]) + delta * float(m["speed"])
		m["phase"] = phase
		var off: Vector3 = m["offset"]
		var drift: Vector2 = m["drift"]
		off.x += drift.x * delta
		off.z += drift.y * delta
		if off.x > 16.0:
			off.x = -16.0
		elif off.x < -16.0:
			off.x = 16.0
		if off.z > 16.0:
			off.z = -16.0
		elif off.z < -16.0:
			off.z = 16.0
		m["offset"] = off

		var mi: MeshInstance3D = m["node"]
		var bob := sin(phase * 1.5) * 0.45
		mi.position = Vector3(focus_pos.x + off.x, maxf(0.4, off.y + bob), focus_pos.z + off.z)
		var pulse := 0.72 + sin(phase * 2.6) * 0.35
		mi.scale = Vector3.ONE * pulse

