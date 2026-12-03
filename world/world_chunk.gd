class_name WorldChunk
extends Node3D

var coord: Vector2i = Vector2i.ZERO
var dominant_biome: BiomeData.BiomeId = BiomeData.BiomeId.GRASSLAND
var is_active: bool = false
var current_subdivisions: int = 16

var _terrain_mi: MeshInstance3D = null
var _terrain_body: StaticBody3D = null
var _terrain_col: CollisionShape3D = null
var _water_mi: MeshInstance3D = null
var _veg_root: Node3D = null
var _solid_body: StaticBody3D = null
var _struct_root: Node3D = null
var _built_root: Node3D = null

var _multimeshes: Dictionary = {} # asset_path -> MultiMeshInstance3D
var _solid_items: Array[Dictionary] = []
var _colliders_enabled: bool = true


func _ready() -> void:
	_ensure_nodes()


func _ensure_nodes() -> void:
	if _terrain_mi != null:
		return

	_terrain_mi = MeshInstance3D.new()
	_terrain_mi.name = "TerrainMesh"
	add_child(_terrain_mi)

	_terrain_body = StaticBody3D.new()
	_terrain_body.name = "TerrainBody"
	_terrain_body.collision_layer = 4
	_terrain_body.collision_mask = 0
	add_child(_terrain_body)

	_terrain_col = CollisionShape3D.new()
	_terrain_body.add_child(_terrain_col)

	_water_mi = MeshInstance3D.new()
	_water_mi.name = "WaterPlane"
	_water_mi.visible = false
	add_child(_water_mi)

	_veg_root = Node3D.new()
	_veg_root.name = "Vegetation"
	add_child(_veg_root)

	_solid_body = StaticBody3D.new()
	_solid_body.name = "SolidPropsBody"
	_solid_body.collision_layer = 8
	_solid_body.collision_mask = 0
	add_child(_solid_body)

	_struct_root = Node3D.new()
	_struct_root.name = "Structures"
	add_child(_struct_root)

	_built_root = Node3D.new()
	_built_root.name = "BuiltStructures"
	add_child(_built_root)


func populate_from_data(
	chunk_data: Dictionary,
	chunk_size: float,
	sea_level: float,
	terrain_mat: Material,
	water_mat: Material,
	veg_mgr: VegetationManager,
	perf: PerformanceManager,
	built_entries: Array
) -> void:
	_ensure_nodes()
	clear_chunk_contents()

	coord = chunk_data["coord"] as Vector2i
	position = Vector3(float(coord.x) * chunk_size, 0.0, float(coord.y) * chunk_size)

	var tdata: Dictionary = chunk_data["terrain"]
	dominant_biome = tdata["dominant_biome"] as BiomeData.BiomeId

	var mesh := TerrainGenerator.create_array_mesh(tdata)
	_terrain_mi.mesh = mesh
	_terrain_mi.material_override = terrain_mat

	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(tdata["collision_faces"] as PackedVector3Array)
	_terrain_col.shape = shape
	_terrain_col.disabled = false

	var has_water: bool = bool(tdata["has_water"])
	if has_water:
		var wmesh := TerrainGenerator.create_water_mesh(tdata)
		if wmesh != null:
			_water_mi.mesh = wmesh
			_water_mi.position = Vector3.ZERO
			_water_mi.material_override = water_mat
			_water_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_water_mi.visible = true
		else:
			_water_mi.mesh = null
			_water_mi.visible = false
	else:
		_water_mi.mesh = null
		_water_mi.visible = false

	# Build MultiMeshInstance3D vegetation batches
	var batches: Dictionary = chunk_data["multimesh_batches"]
	for asset_path_v in batches.keys():
		var asset_path: String = String(asset_path_v)
		var binfo: Dictionary = batches[asset_path]
		var cat: String = String(binfo["category"])
		var items: Array = binfo["items"]
		var mmi := veg_mgr.build_multimesh_instance(asset_path, cat, items, perf)
		if mmi != null:
			_veg_root.add_child(mmi)
			_multimeshes[asset_path] = mmi

	# Selective lightweight colliders ONLY for solid harvestable trunks/boulders
	var raw_solids: Array = chunk_data["solid_items"]
	for s_v in raw_solids:
		var s: Dictionary = (s_v as Dictionary).duplicate()
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = float(s["radius"])
		cyl.height = float(s["height"])
		cs.shape = cyl
		var lpos: Vector3 = s["local_pos"]
		cs.position = Vector3(lpos.x, lpos.y + cyl.height * 0.5, lpos.z)
		_solid_body.add_child(cs)
		s["col_node"] = cs
		s["destroyed"] = false
		_solid_items.append(s)

	# Cave arches & abandoned ruins
	var structs: Array = chunk_data["structures"]
	for st_v in structs:
		var node := veg_mgr.build_landmark_structure(st_v as Dictionary)
		if node != null:
			_struct_root.add_child(node)

	# Player-built structures restored from delta SaveSystem
	for b_v in built_entries:
		add_built_structure(b_v as Dictionary, veg_mgr)

	is_active = true
	visible = true


func add_built_structure(entry: Dictionary, veg_mgr: VegetationManager) -> void:
	var node := veg_mgr.build_player_structure(entry)
	if node != null:
		# Entry stores world position; convert to chunk local position
		var wpos := SaveSystem.array_to_vec3(entry.get("pos", [0, 0, 0]))
		node.position = wpos - position
		_built_root.add_child(node)


func set_prop_colliders_enabled(enabled: bool) -> void:
	if _colliders_enabled == enabled:
		return
	_colliders_enabled = enabled
	for s in _solid_items:
		var cs: CollisionShape3D = s["col_node"]
		if cs != null:
			cs.disabled = (not enabled) or bool(s["destroyed"])


func update_visibility_ranges(veg_mgr: VegetationManager, perf: PerformanceManager) -> void:
	for mmi_v in _multimeshes.values():
		var mmi: MultiMeshInstance3D = mmi_v
		var cat: String = String(mmi.get_meta("veg_category", "prop"))
		veg_mgr.apply_visibility_range(mmi, cat, perf)


func try_harvest_at(world_pos: Vector3, reach: float, dmg: int = 1) -> Dictionary:
	var local_pt := world_pos - position
	var best_idx := -1
	var best_d2 := INF
	for i in _solid_items.size():
		var s: Dictionary = _solid_items[i]
		if bool(s["destroyed"]):
			continue
		var sp: Vector3 = s["local_pos"]
		var dx := sp.x - local_pt.x
		var dz := sp.z - local_pt.z
		var max_r := reach + float(s["radius"])
		var d2 := dx * dx + dz * dz
		if d2 <= max_r * max_r and d2 < best_d2:
			best_d2 = d2
			best_idx = i

	if best_idx == -1:
		return {}

	var target: Dictionary = _solid_items[best_idx]
	var rem_hp: int = int(target["hp"]) - dmg
	target["hp"] = rem_hp
	var world_target := position + (target["local_pos"] as Vector3)

	if rem_hp > 0:
		return {
			"hit": true,
			"destroyed": false,
			"resource_kind": String(target["resource_kind"]),
			"world_pos": world_target,
			"hp_left": rem_hp,
		}

	# Destroy object: hide its MultiMesh instance and disable its collider
	target["destroyed"] = true
	var cs: CollisionShape3D = target["col_node"]
	if cs != null:
		cs.set_deferred("disabled", true)
	var ap: String = String(target["asset_path"])
	if _multimeshes.has(ap):
		var mmi: MultiMeshInstance3D = _multimeshes[ap]
		var bidx: int = int(target["batch_idx"])
		if mmi.multimesh != null and bidx >= 0 and bidx < mmi.multimesh.instance_count:
			mmi.multimesh.set_instance_transform(bidx, Transform3D(Basis.IDENTITY.scaled(Vector3.ZERO), Vector3(0.0, -200.0, 0.0)))

	return {
		"hit": true,
		"destroyed": true,
		"obj_id": String(target["obj_id"]),
		"coord": coord,
		"resource_kind": String(target["resource_kind"]),
		"amount": 3 if String(target["resource_kind"]) == "wood" else 2,
		"world_pos": world_target,
	}


func has_nearby_campfire(world_pos: Vector3, radius: float) -> bool:
	var r2 := radius * radius
	for ch in _built_root.get_children():
		if ch is Node3D and String(ch.get_meta("built_kind", "")) == "campfire":
			if (ch as Node3D).global_position.distance_squared_to(world_pos) <= r2:
				return true
	return false


func clear_chunk_contents() -> void:
	_ensure_nodes()
	_multimeshes.clear()
	_solid_items.clear()
	_terrain_mi.mesh = null
	_terrain_col.shape = null
	_terrain_col.disabled = true
	_water_mi.mesh = null
	_water_mi.visible = false
	for ch in _veg_root.get_children():
		ch.queue_free()
	for ch in _solid_body.get_children():
		ch.queue_free()
	for ch in _struct_root.get_children():
		ch.queue_free()
	for ch in _built_root.get_children():
		ch.queue_free()


func reset_for_pool() -> void:
	is_active = false
	visible = false
	clear_chunk_contents()
