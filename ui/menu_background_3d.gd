class_name MenuBackground3D
extends Node3D

const SEA_LEVEL := 0.0
const TERRAIN_SPAN := 116.0

var environment_manager: EnvironmentManager = null
var camera: Camera3D = null

var _terrain_mat: Material = null
var _water_mat: Material = null
var _hero_anchor: Node3D = null
var _hero_model: Node3D = null
var _hero_anim_player: AnimationPlayer = null
var _hero_is_static: bool = false
var _hero_base_y: float = 0.0
var _current_hero_id: String = ""
var _hero_base_yaw: float = -0.58
var _hero_user_yaw: float = 0.0

var _mote_mmi: MultiMeshInstance3D = null
var _mote_positions: Array[Vector3] = []
var _mote_phases: Array[float] = []

var _cam_time: float = 0.0
var _focus_character: bool = false
var _focus_blend: float = 0.0
var _is_mobile: bool = false
var _built: bool = false
var _biome_preview := BiomeData.new()


func _ready() -> void:
	ensure_built()


func ensure_built() -> void:
	if _built:
		return
	_built = true
	_is_mobile = OS.has_feature("android") or OS.has_feature("ios") or OS.has_feature("mobile")

	_biome_preview.biome_id = BiomeData.BiomeId.ABANDONED_AREA
	_biome_preview.display_name = "Bonefall Valley"
	_biome_preview.fog_color = Color(0.28, 0.30, 0.36)
	_biome_preview.fog_density = 0.0068

	_build_environment()
	_build_camera()
	_build_scenic_terrain_and_river()
	_populate_scenic_nature()
	_build_ambient_motes()
	_build_hero_pedestal()


func _build_environment() -> void:
	var env_sc := load("res://scenes/environment/WorldEnvironmentRig.tscn") as PackedScene
	environment_manager = env_sc.instantiate() as EnvironmentManager if env_sc != null else EnvironmentManager.new()
	environment_manager.name = "MenuEnvironment"
	environment_manager.day_time = 0.43 # Moody Dark Fantasy twilight over Bonefall Grove
	add_child(environment_manager)


func _build_camera() -> void:
	camera = Camera3D.new()
	camera.name = "MenuCamera"
	camera.fov = 56.0
	camera.near = 0.1
	camera.far = 165.0
	var start_pos := Vector3(-1.4, 6.2, 12.6)
	camera.transform = Transform3D(Basis.IDENTITY, start_pos).looking_at(Vector3(1.8, 3.2, -10.0), Vector3.UP)
	add_child(camera)


func _sample_vista_height(wx: float, wz: float) -> float:
	# Winding river channel meandering across z = -10..+2
	var river_center_z := -9.5 + sin(wx * 0.075) * 4.8 + cos(wx * 0.032) * 2.2
	var river_dist := absf(wz - river_center_z)
	var river_carve := smoothstep(2.4, 9.2, river_dist)

	# Foreground overlook ridge (z > 0) where camera & hero preview sit
	var ridge := 0.0
	if wz > -2.0:
		ridge = clampf((wz + 2.0) * 0.26, 0.0, 3.8)
		# Gentle flat platform around the hero pedestal at (3.6, 5.2)
		var hero_d := Vector2(wx - 3.6, wz - 5.2).length()
		if hero_d < 4.5:
			var flat_t := 1.0 - smoothstep(1.6, 4.5, hero_d)
			ridge = lerpf(ridge, 2.75, flat_t)

	# Rolling forested hills flanking left & right across the river
	var hills := (sin(wx * 0.095 + 0.6) * cos(wz * 0.085) * 2.4 + sin(wx * 0.19 - wz * 0.13) * 1.15) * river_carve

	# Majestic mountain range rising in the background (z < -24)
	var mtn := 0.0
	if wz < -20.0:
		var m_t := clampf((-20.0 - wz) / 34.0, 0.0, 1.0)
		var peak_noise := 0.62 + 0.38 * sin(wx * 0.11 + 0.9) * cos(wx * 0.055 - 0.4)
		var crag := absf(sin(wx * 0.23 + wz * 0.17)) * 3.4
		mtn = pow(m_t, 1.55) * (24.0 * peak_noise + crag)

	var base_h := lerpf(-1.65, 1.55, river_carve)
	return base_h + ridge + hills + mtn


func _build_scenic_terrain_and_river() -> void:
	var subdiv := 36 if _is_mobile else 48
	var half := TERRAIN_SPAN * 0.5
	var step := TERRAIN_SPAN / float(subdiv)

	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()

	var grid_w := subdiv + 1
	verts.resize(grid_w * grid_w)
	normals.resize(grid_w * grid_w)
	colors.resize(grid_w * grid_w)
	uvs.resize(grid_w * grid_w)

	for gz in grid_w:
		for gx in grid_w:
			var idx := gz * grid_w + gx
			var wx := -half + float(gx) * step
			var wz := -half + float(gz) * step
			var h := _sample_vista_height(wx, wz)
			verts[idx] = Vector3(wx, h, wz)
			uvs[idx] = Vector2(float(gx) / float(subdiv), float(gz) / float(subdiv))

			var hx := _sample_vista_height(wx + 0.6, wz) - _sample_vista_height(wx - 0.6, wz)
			var hz := _sample_vista_height(wx, wz + 0.6) - _sample_vista_height(wx, wz - 0.6)
			var n := Vector3(-hx, 1.2, -hz).normalized()
			normals[idx] = n

			var slope := 1.0 - clampf(n.y, 0.0, 1.0)
			var col := Color(0.24, 0.47, 0.23) # Lush valley grass
			if h < SEA_LEVEL + 0.42:
				col = Color(0.72, 0.65, 0.46) # Riverbank sand/pebble
			elif h > 13.5 and slope < 0.42:
				col = Color(0.88, 0.92, 0.96) # Mountain snow cap
			elif h > 7.2 or slope > 0.34:
				col = Color(0.42, 0.45, 0.49) # Mountain rock
			elif wz < -12.0:
				col = Color(0.19, 0.39, 0.22) # Deep evergreen forest moss
			colors[idx] = col

	indices.resize(subdiv * subdiv * 6)
	var ptr := 0
	for gz in subdiv:
		for gx in subdiv:
			var a := gz * grid_w + gx
			var b := a + 1
			var c := a + grid_w
			var d := c + 1
			indices[ptr] = a
			indices[ptr + 1] = b
			indices[ptr + 2] = d
			indices[ptr + 3] = a
			indices[ptr + 4] = d
			indices[ptr + 5] = c
			ptr += 6

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices

	var terrain_mesh := ArrayMesh.new()
	terrain_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

	var t_shader := load("res://shaders/stylized_terrain.gdshader") as Shader
	if t_shader != null:
		var tsm := ShaderMaterial.new()
		tsm.shader = t_shader
		tsm.set_shader_parameter("sea_level", SEA_LEVEL)
		tsm.set_shader_parameter("rain_wetness", 0.0)
		tsm.set_shader_parameter("night_factor", 0.0)
		_terrain_mat = tsm
	else:
		var tm := StandardMaterial3D.new()
		tm.vertex_color_use_as_albedo = true
		tm.roughness = 0.92
		_terrain_mat = tm

	var terrain_mi := MeshInstance3D.new()
	terrain_mi.name = "VistaTerrain"
	terrain_mi.mesh = terrain_mesh
	terrain_mi.material_override = _terrain_mat
	add_child(terrain_mi)

	# Subdivided river water mesh using the game's stylized_water.gdshader
	var w_sub := 22 if _is_mobile else 30
	var w_verts := PackedVector3Array()
	var w_normals := PackedVector3Array()
	var w_colors := PackedColorArray()
	var w_uvs := PackedVector2Array()
	var w_uv2s := PackedVector2Array()
	var w_indices := PackedInt32Array()

	var wg := w_sub + 1
	w_verts.resize(wg * wg)
	w_normals.resize(wg * wg)
	w_colors.resize(wg * wg)
	w_uvs.resize(wg * wg)
	w_uv2s.resize(wg * wg)

	var w_min_x := -48.0
	var w_max_x := 48.0
	var w_min_z := -24.0
	var w_max_z := 2.0

	for gz in wg:
		for gx in wg:
			var idx := gz * wg + gx
			var tx := float(gx) / float(w_sub)
			var tz := float(gz) / float(w_sub)
			var wx := lerpf(w_min_x, w_max_x, tx)
			var wz := lerpf(w_min_z, w_max_z, tz)
			var ground_h := _sample_vista_height(wx, wz)
			var depth := clampf((SEA_LEVEL - ground_h) / 2.2, 0.0, 1.0)
			w_verts[idx] = Vector3(wx, SEA_LEVEL, wz)
			w_normals[idx] = Vector3.UP
			w_colors[idx] = Color(depth, 0.85, 0.0, 1.0)
			w_uvs[idx] = Vector2(tx, tz)
			w_uv2s[idx] = Vector2(0.85, 0.25)

	w_indices.resize(w_sub * w_sub * 6)
	var wptr := 0
	for gz in w_sub:
		for gx in w_sub:
			var a := gz * wg + gx
			var b := a + 1
			var c := a + wg
			var d := c + 1
			w_indices[wptr] = a
			w_indices[wptr + 1] = b
			w_indices[wptr + 2] = d
			w_indices[wptr + 3] = a
			w_indices[wptr + 4] = d
			w_indices[wptr + 5] = c
			wptr += 6

	var w_arrays: Array = []
	w_arrays.resize(Mesh.ARRAY_MAX)
	w_arrays[Mesh.ARRAY_VERTEX] = w_verts
	w_arrays[Mesh.ARRAY_NORMAL] = w_normals
	w_arrays[Mesh.ARRAY_COLOR] = w_colors
	w_arrays[Mesh.ARRAY_TEX_UV] = w_uvs
	w_arrays[Mesh.ARRAY_TEX_UV2] = w_uv2s
	w_arrays[Mesh.ARRAY_INDEX] = w_indices

	var water_mesh := ArrayMesh.new()
	water_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, w_arrays)

	var w_shader := load("res://shaders/stylized_water.gdshader") as Shader
	if w_shader != null:
		var wsm := ShaderMaterial.new()
		wsm.shader = w_shader
		wsm.set_shader_parameter("quality_level", 0 if _is_mobile else 2)
		wsm.set_shader_parameter("storm_factor", 0.0)
		wsm.set_shader_parameter("night_factor", 0.0)
		wsm.set_shader_parameter("wind_dir", Vector2(0.8, 0.35))
		_water_mat = wsm
	else:
		var wm := StandardMaterial3D.new()
		wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		wm.albedo_color = Color(0.14, 0.56, 0.68, 0.82)
		_water_mat = wm

	var water_mi := MeshInstance3D.new()
	water_mi.name = "VistaRiver"
	water_mi.mesh = water_mesh
	water_mi.material_override = _water_mat
	add_child(water_mi)


func _populate_scenic_nature() -> void:
	var nature_root := Node3D.new()
	nature_root.name = "VistaNature"
	add_child(nature_root)

	var rng := RandomNumberGenerator.new()
	rng.seed = 133701

	var tree_paths: Array[String] = [
		"res://assets/nature/CommonTree_1.gltf",
		"res://assets/nature/CommonTree_2.gltf",
		"res://assets/nature/CommonTree_3.gltf",
		"res://assets/nature/Pine_1.gltf",
		"res://assets/nature/Pine_2.gltf",
		"res://assets/nature/Pine_3.gltf",
	]
	var rock_paths: Array[String] = [
		"res://assets/nature/Rock_Medium_1.gltf",
		"res://assets/nature/Rock_Medium_2.gltf",
		"res://assets/nature/Rock_Medium_3.gltf",
	]
	var bush_paths: Array[String] = [
		"res://assets/nature/Bush_Common.gltf",
		"res://assets/nature/Bush_Common_Flowers.gltf",
		"res://assets/nature/Fern_1.gltf",
	]

	var tree_scenes: Array[PackedScene] = _load_scene_list(tree_paths)
	var rock_scenes: Array[PackedScene] = _load_scene_list(rock_paths)
	var bush_scenes: Array[PackedScene] = _load_scene_list(bush_paths)

	var tree_count := 38 if _is_mobile else 64
	var rock_count := 16 if _is_mobile else 28
	var bush_count := 24 if _is_mobile else 42

	# Place stylized forest trees across both banks & foothill slopes (keeping sightline to hero & river clear!)
	for _i in tree_count:
		if tree_scenes.is_empty():
			break
		var wx := rng.randf_range(-38.0, 38.0)
		var wz := rng.randf_range(-34.0, 14.0)
		# Keep camera sightline & hero pedestal unobstructed
		if Vector2(wx - 3.6, wz - 5.2).length() < 4.2:
			continue
		if Vector2(wx + 1.2, wz - 11.8).length() < 6.5:
			continue
		if absf(wx - 1.5) < 5.0 and wz > -10.0 and wz < 12.0:
			continue
		var h := _sample_vista_height(wx, wz)
		if h < SEA_LEVEL + 0.55 or h > 11.5:
			continue
		var sc: PackedScene = tree_scenes[rng.randi_range(0, tree_scenes.size() - 1)]
		var inst := sc.instantiate() as Node3D
		if inst != null:
			inst.position = Vector3(wx, h - 0.12, wz)
			inst.rotation.y = rng.randf_range(0.0, TAU)
			inst.scale = Vector3.ONE * rng.randf_range(0.95, 1.55)
			nature_root.add_child(inst)

	# Place boulders along riverbanks & mountain foothills
	for _i in rock_count:
		if rock_scenes.is_empty():
			break
		var wx := rng.randf_range(-32.0, 32.0)
		var wz := rng.randf_range(-28.0, 10.0)
		if Vector2(wx - 3.6, wz - 5.2).length() < 2.6:
			continue
		var h := _sample_vista_height(wx, wz)
		if h < SEA_LEVEL - 0.1 or h > 10.0:
			continue
		var sc: PackedScene = rock_scenes[rng.randi_range(0, rock_scenes.size() - 1)]
		var inst := sc.instantiate() as Node3D
		if inst != null:
			inst.position = Vector3(wx, h - 0.18, wz)
			inst.rotation.y = rng.randf_range(0.0, TAU)
			inst.scale = Vector3.ONE * rng.randf_range(0.85, 1.80)
			nature_root.add_child(inst)

	# Place lush bushes & ferns near foreground & forest edges
	for _i in bush_count:
		if bush_scenes.is_empty():
			break
		var wx := rng.randf_range(-24.0, 24.0)
		var wz := rng.randf_range(-20.0, 11.0)
		if Vector2(wx - 3.6, wz - 5.2).length() < 1.8:
			continue
		var h := _sample_vista_height(wx, wz)
		if h < SEA_LEVEL + 0.45 or h > 6.5:
			continue
		var sc: PackedScene = bush_scenes[rng.randi_range(0, bush_scenes.size() - 1)]
		var inst := sc.instantiate() as Node3D
		if inst != null:
			inst.position = Vector3(wx, h - 0.06, wz)
			inst.rotation.y = rng.randf_range(0.0, TAU)
			inst.scale = Vector3.ONE * rng.randf_range(0.85, 1.35)
			nature_root.add_child(inst)


func _load_scene_list(paths: Array[String]) -> Array[PackedScene]:
	var out: Array[PackedScene] = []
	for p in paths:
		if ResourceLoader.exists(p):
			var sc := load(p) as PackedScene
			if sc != null:
				out.append(sc)
	return out


func _build_ambient_motes() -> void:
	var count := 32 if _is_mobile else 64
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242

	var quad := SphereMesh.new()
	quad.radius = 0.055
	quad.height = 0.11
	quad.radial_segments = 6
	quad.rings = 3

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 0.94, 0.62, 0.72)

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = quad
	mm.instance_count = count

	_mote_positions.clear()
	_mote_phases.clear()
	for i in count:
		var pos := Vector3(rng.randf_range(-16.0, 16.0), rng.randf_range(1.6, 8.5), rng.randf_range(-18.0, 11.0))
		_mote_positions.append(pos)
		_mote_phases.append(rng.randf_range(0.0, TAU))
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, pos))

	_mote_mmi = MultiMeshInstance3D.new()
	_mote_mmi.name = "SunlitMotes"
	_mote_mmi.multimesh = mm
	_mote_mmi.material_override = mat
	add_child(_mote_mmi)


func _build_hero_pedestal() -> void:
	var hy := _sample_vista_height(3.6, 5.2)
	_hero_anchor = Node3D.new()
	_hero_anchor.name = "HeroPreviewAnchor"
	_hero_anchor.position = Vector3(3.6, hy, 5.2)
	_hero_anchor.rotation.y = _hero_base_yaw
	add_child(_hero_anchor)

	# Stylized stone slab beneath the hero preview
	if ResourceLoader.exists("res://assets/nature/RockPath_Round_Wide.gltf"):
		var slab_sc := load("res://assets/nature/RockPath_Round_Wide.gltf") as PackedScene
		if slab_sc != null:
			var slab := slab_sc.instantiate() as Node3D
			slab.position = Vector3(0.0, -0.06, 0.0)
			slab.scale = Vector3(1.55, 1.0, 1.55)
			_hero_anchor.add_child(slab)

	# Warm rim highlight light for the character preview
	var hero_light := OmniLight3D.new()
	hero_light.light_color = Color(1.0, 0.88, 0.68)
	hero_light.light_energy = 1.15
	hero_light.omni_range = 7.5
	hero_light.shadow_enabled = false
	hero_light.position = Vector3(-1.4, 2.4, 2.2)
	_hero_anchor.add_child(hero_light)

	set_preview_hero("Assassin")


func set_preview_hero(hero_id: String) -> void:
	ensure_built()
	if hero_id == "" or (hero_id == _current_hero_id and _hero_model != null):
		return
	_current_hero_id = hero_id
	if _hero_model != null:
		_hero_model.queue_free()
		_hero_model = null
	_hero_anim_player = null
	_hero_is_static = false
	_hero_base_y = 0.0

	var model_path := "res://assets/heroes/hooded-rogue-assassin.glb"
	var anim_path := ""
	var weapon_path := "res://assets/weapons/sword_A.gltf"
	var model_scale := 0.94

	var gc := get_node_or_null("/root/GameConfig")
	if gc != null:
		var heroes: Dictionary = gc.HEROES as Dictionary
		var fallback_cfg: Dictionary = heroes.get("Assassin", heroes["Knight"]) as Dictionary
		var cfg: Dictionary = heroes.get(hero_id, fallback_cfg) as Dictionary
		model_path = String(cfg.get("model_path", model_path))
		anim_path = String(cfg.get("anim_path", anim_path))
		model_scale = float(cfg.get("model_scale", 1.0))
		var wid: String = String(cfg.get("weapon_id", "sword_A"))
		var weapons: Dictionary = gc.WEAPONS as Dictionary
		if weapons.has(wid):
			weapon_path = String((weapons[wid] as Dictionary).get("model_path", weapon_path))

	if not ResourceLoader.exists(model_path):
		return
	var packed := load(model_path) as PackedScene
	if packed == null:
		return
	_hero_model = packed.instantiate() as Node3D
	var final_scale := 1.18 * model_scale
	_hero_model.scale = Vector3.ONE * final_scale
	_hero_anchor.add_child(_hero_model)

	var skel := _find_skeleton(_hero_model)
	if skel != null and anim_path != "" and ResourceLoader.exists(anim_path):
		_hero_anim_player = AnimationPlayer.new()
		_hero_anim_player.name = "PreviewAnimPlayer"
		_hero_model.add_child(_hero_anim_player)
		_hero_anim_player.root_node = NodePath("..")
		var lib := load(anim_path) as AnimationLibrary
		if lib != null:
			_hero_anim_player.add_animation_library("", lib.duplicate(false))
			var idle_name := "Idle_A" if _hero_anim_player.has_animation("Idle_A") else ""
			if idle_name != "":
				var anim := _hero_anim_player.get_animation(idle_name)
				if anim != null:
					anim.loop_mode = Animation.LOOP_LINEAR
				_hero_anim_player.play(idle_name)
		if ResourceLoader.exists(weapon_path):
			var hand := BoneAttachment3D.new()
			hand.bone_name = "handslot.r"
			skel.add_child(hand)
			var wsc := load(weapon_path) as PackedScene
			if wsc != null:
				hand.add_child(wsc.instantiate())
	else:
		_hero_is_static = true
		var aabb := _compute_local_aabb(_hero_model)
		_hero_base_y = maxf(0.0, -aabb.position.y) * final_scale
		_hero_model.position.y = _hero_base_y
		if ResourceLoader.exists(weapon_path):
			var hand_anchor := Node3D.new()
			hand_anchor.name = "HandRAnchor"
			hand_anchor.position = Vector3(-0.34, aabb.position.y + aabb.size.y * 0.48, 0.22)
			hand_anchor.rotation_degrees = Vector3(14.0, 0.0, -10.0)
			_hero_model.add_child(hand_anchor)
			var wsc := load(weapon_path) as PackedScene
			if wsc != null:
				hand_anchor.add_child(wsc.instantiate())


func set_camera_focus_character(focused: bool) -> void:
	_focus_character = focused
	if not focused:
		_hero_user_yaw = 0.0


func rotate_preview_hero(delta_yaw: float) -> void:
	_hero_user_yaw += delta_yaw


func get_preview_hero_id() -> String:
	return _current_hero_id


func _process(delta: float) -> void:
	_cam_time += delta
	_focus_blend = lerpf(_focus_blend, 1.0 if _focus_character else 0.0, minf(1.0, delta * 5.2))

	if environment_manager != null and environment_manager.is_inside_tree():
		environment_manager.day_time = 0.43 + sin(_cam_time * 0.03) * 0.03
		environment_manager.update_environment(delta * 0.15, Vector3(0.0, 4.0, 0.0), _biome_preview)
		if _water_mat is ShaderMaterial:
			var wsm := _water_mat as ShaderMaterial
			wsm.set_shader_parameter("sun_dir", environment_manager.get_sun_direction())
			var sc := environment_manager.get_sun_color()
			var sh := environment_manager.get_sky_horizon_color()
			var st := environment_manager.get_sky_top_color()
			wsm.set_shader_parameter("sun_color", Vector3(sc.r, sc.g, sc.b))
			wsm.set_shader_parameter("sky_horizon_color", Vector3(sh.r, sh.g, sh.b))
			wsm.set_shader_parameter("sky_top_color", Vector3(st.r, st.g, st.b))

	if _hero_anchor != null:
		var target_yaw := _hero_base_yaw + (_hero_user_yaw if _focus_character else sin(_cam_time * 0.45) * 0.16)
		_hero_anchor.rotation.y = lerp_angle(_hero_anchor.rotation.y, target_yaw, minf(1.0, delta * 6.0))
	if _hero_is_static and _hero_model != null:
		_hero_model.position.y = _hero_base_y + sin(_cam_time * 2.2) * 0.022
		_hero_model.rotation.x = sin(_cam_time * 1.4) * 0.018

	if camera != null:
		# Panoramic scenic drift across hero -> river -> forest -> mountains
		var pano_pos := Vector3(
			-1.8 + sin(_cam_time * 0.18) * 3.2,
			6.1 + sin(_cam_time * 0.24) * 0.55,
			12.6 + cos(_cam_time * 0.15) * 1.4
		)
		var pano_target := Vector3(
			1.6 + sin(_cam_time * 0.12) * 1.4,
			3.3 + cos(_cam_time * 0.20) * 0.25,
			-7.5
		)
		# Close-up hero inspection angle for Character Customization
		var hy := _hero_anchor.position.y if _hero_anchor != null else 2.8
		var char_pos := Vector3(1.5, hy + 1.55, 8.9)
		var char_target := Vector3(3.35, hy + 1.15, 5.2)

		var cam_pos := pano_pos.lerp(char_pos, _focus_blend)
		var cam_target := pano_target.lerp(char_target, _focus_blend)
		camera.transform = Transform3D(Basis.IDENTITY, cam_pos).looking_at(cam_target, Vector3.UP)

	if _mote_mmi != null and _mote_mmi.multimesh != null:
		var mm := _mote_mmi.multimesh
		for i in _mote_positions.size():
			var p := _mote_positions[i]
			var ph := _mote_phases[i]
			var off := Vector3(
				sin(_cam_time * 0.55 + ph) * 0.9,
				sin(_cam_time * 0.85 + ph * 1.3) * 0.45,
				cos(_cam_time * 0.45 + ph) * 0.9
			)
			mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, p + off))


func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node
	for c in node.get_children():
		var f := _find_skeleton(c)
		if f != null:
			return f
	return null


func _compute_local_aabb(node: Node) -> AABB:
	var combined := AABB()
	var has_box := false
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if mi.mesh != null:
				var b := mi.mesh.get_aabb()
				if not has_box:
					combined = b
					has_box = true
				else:
					combined = combined.merge(b)
		for ch in cur.get_children():
			stack.append(ch)
	return combined if has_box else AABB(Vector3(-0.4, -0.95, -0.4), Vector3(0.8, 1.9, 0.8))
