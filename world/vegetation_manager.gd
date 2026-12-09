class_name VegetationManager
extends Node

var _mesh_cache: Dictionary = {}
var _wind_shader: Shader = null
var _wind_materials: Array[ShaderMaterial] = []
var _stone_mat: StandardMaterial3D = null
var _wood_mat: StandardMaterial3D = null
var _ember_mat: StandardMaterial3D = null
var _cave_mat: StandardMaterial3D = null


func _ready() -> void:
	_init_shared_materials()


func _init_shared_materials() -> void:
	_wind_shader = load("res://shaders/foliage_wind.gdshader") as Shader

	_stone_mat = StandardMaterial3D.new()
	_stone_mat.albedo_color = Color(0.42, 0.41, 0.39)
	_stone_mat.roughness = 0.90

	_wood_mat = StandardMaterial3D.new()
	_wood_mat.albedo_color = Color(0.46, 0.29, 0.16)
	_wood_mat.roughness = 0.86

	_ember_mat = StandardMaterial3D.new()
	_ember_mat.albedo_color = Color(1.0, 0.56, 0.14)
	_ember_mat.emission_enabled = true
	_ember_mat.emission = Color(1.0, 0.44, 0.10)
	_ember_mat.emission_energy_multiplier = 2.6

	_cave_mat = StandardMaterial3D.new()
	_cave_mat.albedo_color = Color(0.24, 0.24, 0.28)
	_cave_mat.roughness = 0.94


func update_wind_uniforms(wind_dir: Vector2, wind_strength: float, player_pos: Vector3 = Vector3(0.0, -999.0, 0.0)) -> void:
	for sm in _wind_materials:
		sm.set_shader_parameter("wind_dir", wind_dir)
		sm.set_shader_parameter("wind_strength", wind_strength)
		sm.set_shader_parameter("player_pos", player_pos)


func get_mesh_for_asset(gltf_path: String) -> Mesh:
	if _mesh_cache.has(gltf_path):
		return _mesh_cache[gltf_path] as Mesh
	if _wind_shader == null:
		_wind_shader = load("res://shaders/foliage_wind.gdshader") as Shader
	var packed := load(gltf_path) as PackedScene
	if packed == null:
		_mesh_cache[gltf_path] = null
		return null
	var temp := packed.instantiate()
	var mi := _find_first_mesh_instance(temp)
	var mesh: Mesh = null
	if mi != null and mi.mesh != null:
		mesh = mi.mesh.duplicate(false) as Mesh
		_apply_wind_shader_to_foliage(mesh, gltf_path)
	temp.free()
	_mesh_cache[gltf_path] = mesh
	return mesh


func _apply_wind_shader_to_foliage(mesh: Mesh, gltf_path: String) -> void:
	if mesh == null:
		return
	var is_rock_or_pebble := gltf_path.contains("Rock") or gltf_path.contains("Pebble") or gltf_path.contains("Mushroom") or gltf_path.contains("DeadTree")
	var surf_count := mesh.get_surface_count()
	if is_rock_or_pebble:
		for s in range(surf_count):
			var mat := mesh.surface_get_material(s)
			if mat is BaseMaterial3D:
				var bm := (mat as BaseMaterial3D).duplicate() as BaseMaterial3D
				if gltf_path.contains("Rock") or gltf_path.contains("Pebble"):
					bm.albedo_color = Color(0.68, 0.67, 0.64)
					bm.roughness = 0.90
				elif gltf_path.contains("DeadTree"):
					bm.albedo_color = Color(0.76, 0.72, 0.68)
					bm.roughness = 0.92
				mesh.surface_set_material(s, bm)
		return

	if _wind_shader == null:
		return
	var is_tree := gltf_path.contains("Tree") or gltf_path.contains("Pine")
	var is_petal := gltf_path.contains("Petal")
	var is_grass := gltf_path.contains("Grass")
	var sway_amt := 0.08 if is_tree else (0.02 if is_petal else 0.16)
	var anchor_y := 1.6 if is_tree else 0.05
	var bend_str := 0.0 if (is_tree or is_petal) else 0.55

	var tint := Color(0.74, 0.78, 0.68)
	var desat := 0.34
	if is_grass:
		tint = Color(0.56, 0.62, 0.44)
		desat = 0.40
	elif is_petal:
		# Fallen leaves: muted dark-autumn russet & dried umber
		tint = Color(0.46, 0.34, 0.22)
		desat = 0.56
	elif gltf_path.contains("TwistedTree"):
		tint = Color(0.64, 0.48, 0.44)
		desat = 0.42
	elif gltf_path.contains("Flower"):
		tint = Color(0.68, 0.68, 0.62)
		desat = 0.40

	for s in range(surf_count):
		var mat := mesh.surface_get_material(s)
		if not (mat is BaseMaterial3D):
			continue
		var bm := mat as BaseMaterial3D
		if bm.albedo_texture == null:
			continue
		var tex_path := bm.albedo_texture.resource_path
		if is_tree and tex_path.contains("Bark"):
			continue
		var sm := ShaderMaterial.new()
		sm.shader = _wind_shader
		sm.set_shader_parameter("albedo_tex", bm.albedo_texture)
		sm.set_shader_parameter("albedo_tint", bm.albedo_color * tint)
		sm.set_shader_parameter("desaturate", desat)
		sm.set_shader_parameter("sway_amount", sway_amt)
		sm.set_shader_parameter("height_anchor", anchor_y)
		sm.set_shader_parameter("player_bend_strength", bend_str)
		mesh.surface_set_material(s, sm)
		_wind_materials.append(sm)


func build_multimesh_instance(
	asset_path: String,
	category: String,
	items: Array,
	perf: PerformanceManager
) -> MultiMeshInstance3D:
	if items.is_empty():
		return null
	var mesh := get_mesh_for_asset(asset_path)
	if mesh == null:
		return null

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = items.size()
	for i in items.size():
		var item: Dictionary = items[i]
		mm.set_instance_transform(i, item["transform"] as Transform3D)

	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.set_meta("veg_category", category)
	if category == "grass":
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	apply_visibility_range(mmi, category, perf)
	return mmi


func apply_visibility_range(mmi: MultiMeshInstance3D, category: String, perf: PerformanceManager) -> void:
	if perf == null:
		return
	var dist := perf.get_float("prop_visibility_range", 75.0)
	if category == "grass":
		dist = perf.get_float("grass_visibility_range", 34.0)
	elif category == "tree":
		dist = perf.get_float("tree_visibility_range", 125.0)
	mmi.visibility_range_begin = 0.0
	mmi.visibility_range_end = dist
	mmi.visibility_range_end_margin = minf(12.0, dist * 0.22)
	mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF


func build_landmark_structure(struct_data: Dictionary) -> Node3D:
	if _stone_mat == null:
		_init_shared_materials()
	var kind: String = String(struct_data.get("kind", ""))
	var root := Node3D.new()
	root.position = struct_data["local_pos"] as Vector3
	root.rotation.y = float(struct_data.get("rot_y", 0.0))

	var body := StaticBody3D.new()
	body.collision_layer = 8
	body.collision_mask = 0
	root.add_child(body)

	if kind == "cave_arch":
		# Stylized cave entrance arch with dark recessed floor & glowing mushrooms
		var pillar_mesh := BoxMesh.new()
		pillar_mesh.size = Vector3(2.4, 5.2, 5.6)
		for side in [-2.8, 2.8]:
			var p_mi := MeshInstance3D.new()
			p_mi.mesh = pillar_mesh
			p_mi.position = Vector3(float(side), 2.1, 0.0)
			p_mi.rotation_degrees.z = -12.0 if side < 0.0 else 12.0
			p_mi.material_override = _cave_mat
			root.add_child(p_mi)
			var cs := CollisionShape3D.new()
			var bshape := BoxShape3D.new()
			bshape.size = pillar_mesh.size
			cs.shape = bshape
			cs.position = p_mi.position
			body.add_child(cs)

		var roof_mi := MeshInstance3D.new()
		var roof_mesh := BoxMesh.new()
		roof_mesh.size = Vector3(7.6, 2.2, 6.0)
		roof_mi.mesh = roof_mesh
		roof_mi.position = Vector3(0.0, 4.9, 0.0)
		roof_mi.material_override = _cave_mat
		root.add_child(roof_mi)
		var rcs := CollisionShape3D.new()
		var rshape := BoxShape3D.new()
		rshape.size = roof_mesh.size
		rcs.shape = rshape
		rcs.position = roof_mi.position
		body.add_child(rcs)

		var back_mi := MeshInstance3D.new()
		var back_mesh := BoxMesh.new()
		back_mesh.size = Vector3(6.8, 5.2, 1.8)
		back_mi.mesh = back_mesh
		back_mi.position = Vector3(0.0, 2.2, -2.8)
		back_mi.material_override = _cave_mat
		root.add_child(back_mi)

		# Glowing cave crystal inside alcove
		var glow_mi := MeshInstance3D.new()
		var prism := PrismMesh.new()
		prism.size = Vector3(0.7, 1.3, 0.7)
		glow_mi.mesh = prism
		glow_mi.position = Vector3(0.0, 0.65, -1.2)
		var gmat := StandardMaterial3D.new()
		gmat.albedo_color = Color(0.35, 0.92, 1.0)
		gmat.emission_enabled = true
		gmat.emission = Color(0.28, 0.85, 1.0)
		gmat.emission_energy_multiplier = 2.2
		glow_mi.material_override = gmat
		root.add_child(glow_mi)

	elif kind == "abandoned_ruin":
		const _MB := preload("res://world/medieval_builder.gd")
		_MB.build_ancient_ruins_landmark(root, Vector3.ZERO, 0.0, 125.0, 70.0)

	elif kind == "castle_keep":
		const _MB := preload("res://world/medieval_builder.gd")
		_MB.build_watchtower(root, Vector3.ZERO, 0.0, 145.0, 75.0)

	return root


func build_player_structure(entry: Dictionary) -> Node3D:
	if _stone_mat == null:
		_init_shared_materials()
	var kind: String = String(entry.get("kind", "campfire"))
	var pos := SaveSystem.array_to_vec3(entry.get("pos", [0, 0, 0]))
	var rot_y: float = float(entry.get("rot_y", 0.0))

	var root := Node3D.new()
	root.position = pos
	root.rotation.y = rot_y
	root.set_meta("built_kind", kind)
	root.set_meta("built_id", String(entry.get("id", "")))

	var body := StaticBody3D.new()
	body.collision_layer = 8
	body.collision_mask = 0
	root.add_child(body)

	if kind == "campfire":
		# Stone ring + crossed wood + glowing flame core
		var ring_mi := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.55
		torus.outer_radius = 0.85
		torus.rings = 14
		torus.ring_segments = 6
		ring_mi.mesh = torus
		ring_mi.position = Vector3(0.0, 0.14, 0.0)
		ring_mi.material_override = _stone_mat
		root.add_child(ring_mi)

		var flame_mi := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.04
		cone.bottom_radius = 0.36
		cone.height = 0.78
		cone.radial_segments = 8
		flame_mi.mesh = cone
		flame_mi.position = Vector3(0.0, 0.42, 0.0)
		flame_mi.material_override = _ember_mat
		root.add_child(flame_mi)

		var light := OmniLight3D.new()
		light.position = Vector3(0.0, 0.9, 0.0)
		light.light_color = Color(1.0, 0.68, 0.32)
		light.light_energy = 2.2
		light.omni_range = 10.5
		root.add_child(light)

		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.72
		cyl.height = 0.7
		cs.shape = cyl
		cs.position = Vector3(0.0, 0.35, 0.0)
		body.add_child(cs)
	else:
		# Wooden Survival Shelter / Wall Block
		var wall_mi := MeshInstance3D.new()
		var wm := BoxMesh.new()
		wm.size = Vector3(3.2, 2.3, 0.45)
		wall_mi.mesh = wm
		wall_mi.position = Vector3(0.0, 1.15, 0.0)
		wall_mi.material_override = _wood_mat
		root.add_child(wall_mi)

		var roof_mi := MeshInstance3D.new()
		var rm := BoxMesh.new()
		rm.size = Vector3(3.4, 0.22, 2.2)
		roof_mi.mesh = rm
		roof_mi.position = Vector3(0.0, 2.35, 0.8)
		roof_mi.rotation_degrees.x = 10.0
		roof_mi.material_override = _wood_mat
		root.add_child(roof_mi)

		var cs := CollisionShape3D.new()
		var bshape := BoxShape3D.new()
		bshape.size = wm.size
		cs.shape = bshape
		cs.position = wall_mi.position
		body.add_child(cs)

	return root


func _find_first_mesh_instance(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D:
		return node
	for ch in node.get_children():
		var f := _find_first_mesh_instance(ch)
		if f != null:
			return f
	return null
