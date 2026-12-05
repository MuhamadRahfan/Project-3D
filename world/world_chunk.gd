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

	# Colliders for solid trunks/boulders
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
		_solid_items.append(s)

	# Cave arches & abandoned ruins
	var structs: Array = chunk_data["structures"]
	for st_v in structs:
		var node := veg_mgr.build_landmark_structure(st_v as Dictionary)
		if node != null:
			_struct_root.add_child(node)

	is_active = true
	visible = true


func set_prop_colliders_enabled(enabled: bool) -> void:
	if _colliders_enabled == enabled:
		return
	_colliders_enabled = enabled
	for s in _solid_items:
		var cs: CollisionShape3D = s["col_node"]
		if cs != null:
			cs.disabled = not enabled


func update_visibility_ranges(veg_mgr: VegetationManager, perf: PerformanceManager) -> void:
	for mmi_v in _multimeshes.values():
		var mmi: MultiMeshInstance3D = mmi_v
		var cat: String = String(mmi.get_meta("veg_category", "prop"))
		veg_mgr.apply_visibility_range(mmi, cat, perf)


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
