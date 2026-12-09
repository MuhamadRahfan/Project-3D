class_name VFXManager
extends Node3D

const PARTICLE_POOL_SIZE := 64
const RING_POOL_SIZE := 14
const SWING_POOL_SIZE := 6
const MOTE_COUNT := 24
const LEAF_COUNT := 20
const BIRD_COUNT := 8

var _particles: Array[Dictionary] = []
var _rings: Array[Dictionary] = []
var _swings: Array[Dictionary] = []
var _motes: Array[Dictionary] = []
var _leaves: Array[Dictionary] = []
var _birds: Array[Dictionary] = []

var _mote_mmi: MultiMeshInstance3D = null
var _mote_mat: StandardMaterial3D = null
var _leaf_mmi: MultiMeshInstance3D = null
var _leaf_mat: StandardMaterial3D = null

var _rng := RandomNumberGenerator.new()
var _active_mote_limit: int = MOTE_COUNT
var _active_leaf_limit: int = LEAF_COUNT
var _active_bird_limit: int = BIRD_COUNT

var _has_active_particles: bool = false
var _has_active_rings: bool = false
var _has_active_swings: bool = false
var _initialized: bool = false


func _ready() -> void:
	ensure_initialized()


func ensure_initialized() -> void:
	if _initialized:
		return
	_initialized = true
	_rng.randomize()
	_init_particle_pool()
	_init_ring_pool()
	_init_swing_pool()
	_init_ambient_motes()
	_init_falling_leaves()
	_init_flying_birds()


func apply_performance_settings(perf: PerformanceManager) -> void:
	ensure_initialized()
	if perf == null:
		return
	var sc := clampf(perf.get_float("vfx_scale", 0.8), 0.3, 1.0)
	_active_mote_limit = clampi(int(round(float(MOTE_COUNT) * sc)), 6, MOTE_COUNT)
	_active_leaf_limit = clampi(int(round(float(LEAF_COUNT) * sc)), 6, LEAF_COUNT)
	_active_bird_limit = clampi(int(round(float(BIRD_COUNT) * sc)), 2, BIRD_COUNT)
	if _mote_mmi != null and _mote_mmi.multimesh != null:
		_mote_mmi.multimesh.visible_instance_count = _active_mote_limit
	if _leaf_mmi != null and _leaf_mmi.multimesh != null:
		_leaf_mmi.multimesh.visible_instance_count = _active_leaf_limit


func _init_particle_pool() -> void:
	var box := BoxMesh.new()
	box.size = Vector3(0.13, 0.13, 0.13)
	for i in PARTICLE_POOL_SIZE:
		var mi := MeshInstance3D.new()
		mi.mesh = box
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color.WHITE
		mi.material_override = mat
		mi.visible = false
		add_child(mi)
		_particles.append({
			"node": mi,
			"mat": mat,
			"active": false,
			"vel": Vector3.ZERO,
			"rot_vel": Vector3.ZERO,
			"life": 0.0,
			"max_life": 0.5,
			"gravity": 14.0,
			"base_scale": Vector3.ONE,
		})


func _init_ring_pool() -> void:
	var torus := TorusMesh.new()
	torus.inner_radius = 0.74
	torus.outer_radius = 0.96
	torus.rings = 18
	torus.ring_segments = 5
	for i in RING_POOL_SIZE:
		var mi := MeshInstance3D.new()
		mi.mesh = torus
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat := StandardMaterial3D.new()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(1.0, 1.0, 1.0, 0.75)
		mi.material_override = mat
		mi.visible = false
		add_child(mi)
		_rings.append({
			"node": mi,
			"mat": mat,
			"active": false,
			"t": 0.0,
			"speed": 3.0,
			"max_r": 2.0,
		})


func _build_crescent_slash_mesh() -> ArrayMesh:
	const SEGS := 18
	var verts := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()

	var arc_span := deg_to_rad(145.0)
	var start_ang := -arc_span * 0.5
	for i in range(SEGS + 1):
		var u := float(i) / float(SEGS)
		var ang := start_ang + arc_span * u
		var taper := sin(u * PI)
		var lead_bias := pow(u, 0.75)
		var outer_r := 1.72
		var inner_r := lerpf(1.66, 0.96, taper * (0.65 + 0.35 * lead_bias))

		var dir := Vector3(sin(ang), 0.0, cos(ang))
		var lift := (1.0 - taper) * -0.05
		verts.append(dir * inner_r + Vector3(0.0, lift, 0.0))
		verts.append(dir * outer_r + Vector3(0.0, 0.02 * taper, 0.0))

		var inner_a := 0.04 * taper
		var outer_a := clampf(taper * (0.65 + 0.50 * lead_bias), 0.0, 1.0)
		colors.append(Color(1.0, 1.0, 1.0, inner_a))
		colors.append(Color(1.0, 1.0, 1.0, outer_a))

	for i in range(SEGS):
		var b := i * 2
		indices.append(b)
		indices.append(b + 1)
		indices.append(b + 3)
		indices.append(b)
		indices.append(b + 3)
		indices.append(b + 2)

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _init_swing_pool() -> void:
	var slash_mesh := _build_crescent_slash_mesh()
	for i in SWING_POOL_SIZE:
		var mi := MeshInstance3D.new()
		mi.mesh = slash_mesh
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat := StandardMaterial3D.new()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.vertex_color_use_as_albedo = true
		mat.albedo_color = Color(1.0, 0.96, 0.84, 0.85)
		mi.material_override = mat
		mi.visible = false
		add_child(mi)
		_swings.append({
			"node": mi,
			"mat": mat,
			"active": false,
			"t": 0.0,
			"yaw_dir": 1.0,
			"base_color": Color.WHITE,
			"base_scale": Vector3.ONE,
		})


func _init_ambient_motes() -> void:
	_mote_mat = StandardMaterial3D.new()
	_mote_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mote_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mote_mat.albedo_color = Color(0.95, 0.96, 0.62, 0.75)
	_mote_mat.emission_enabled = true
	_mote_mat.emission = Color(0.95, 0.94, 0.55)
	_mote_mat.emission_energy_multiplier = 1.8

	var sph := SphereMesh.new()
	sph.radius = 0.06
	sph.height = 0.12
	sph.radial_segments = 6
	sph.rings = 3

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = sph
	mm.instance_count = MOTE_COUNT
	mm.visible_instance_count = _active_mote_limit

	for i in MOTE_COUNT:
		var off := Vector3(_rng.randf_range(-14.0, 14.0), _rng.randf_range(0.5, 4.0), _rng.randf_range(-14.0, 14.0))
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, off))
		_motes.append({
			"offset": off,
			"phase": _rng.randf() * TAU,
			"speed": _rng.randf_range(0.8, 1.6),
		})

	_mote_mmi = MultiMeshInstance3D.new()
	_mote_mmi.name = "AmbientMotes"
	_mote_mmi.multimesh = mm
	_mote_mmi.material_override = _mote_mat
	_mote_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mote_mmi)


func _init_falling_leaves() -> void:
	_leaf_mat = StandardMaterial3D.new()
	_leaf_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_leaf_mat.albedo_color = Color(0.46, 0.72, 0.28)
	_leaf_mat.roughness = 0.85

	var lmesh := QuadMesh.new()
	lmesh.size = Vector2(0.24, 0.14)

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = lmesh
	mm.instance_count = LEAF_COUNT
	mm.visible_instance_count = _active_leaf_limit

	for i in LEAF_COUNT:
		var off := Vector3(_rng.randf_range(-16.0, 16.0), _rng.randf_range(1.0, 12.0), _rng.randf_range(-16.0, 16.0))
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, off))
		_leaves.append({
			"offset": off,
			"phase": _rng.randf() * TAU,
			"fall_speed": _rng.randf_range(0.85, 1.55),
		})

	_leaf_mmi = MultiMeshInstance3D.new()
	_leaf_mmi.name = "FallingLeaves"
	_leaf_mmi.multimesh = mm
	_leaf_mmi.material_override = _leaf_mat
	_leaf_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_leaf_mmi)


func _init_flying_birds() -> void:
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0.18, 0.20, 0.24)
	bmat.roughness = 0.90

	var wing_mesh := BoxMesh.new()
	wing_mesh.size = Vector3(0.75, 0.06, 0.22)

	for i in BIRD_COUNT:
		var root := Node3D.new()
		var left_w := MeshInstance3D.new()
		left_w.mesh = wing_mesh
		left_w.position = Vector3(-0.36, 0.0, 0.0)
		left_w.material_override = bmat
		left_w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(left_w)

		var right_w := MeshInstance3D.new()
		right_w.mesh = wing_mesh
		right_w.position = Vector3(0.36, 0.0, 0.0)
		right_w.material_override = bmat
		right_w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(right_w)

		add_child(root)
		_birds.append({
			"root": root,
			"left": left_w,
			"right": right_w,
			"angle": _rng.randf() * TAU,
			"radius": _rng.randf_range(22.0, 52.0),
			"alt": _rng.randf_range(24.0, 38.0),
			"speed": _rng.randf_range(0.24, 0.42),
			"flap_phase": _rng.randf() * TAU,
		})


func spawn_swing_arc(
	pos: Vector3,
	aim_dir: Vector3,
	heavy: bool = false,
	style: int = 1,
	accent_color: Color = Color(-1.0, -1.0, -1.0),
	reach_scale: float = 1.0,
	upgrade_level: int = 0
) -> void:
	var flat := Vector3(aim_dir.x, 0.0, aim_dir.z).normalized()
	if flat.length_squared() < 0.01:
		flat = Vector3.FORWARD

	var has_custom_col := accent_color.r >= 0.0
	var slash_col: Color
	if has_custom_col:
		slash_col = accent_color.lerp(Color.WHITE, 0.30 if heavy else 0.42)
		slash_col.a = 0.92 if heavy else 0.78
	else:
		slash_col = Color(1.0, 0.84, 0.34, 0.88) if heavy else Color(0.92, 0.97, 1.0, 0.74)

	var base_sc := Vector3(1.28 if heavy else 1.0, 1.0, 1.28 if heavy else 1.0) * clampf(reach_scale, 0.85, 1.45)

	for s in _swings:
		if not bool(s["active"]):
			s["active"] = true
			s["t"] = 0.0
			s["yaw_dir"] = -1.0 if style == 2 else 1.0
			s["base_color"] = slash_col
			s["base_scale"] = base_sc
			var node: MeshInstance3D = s["node"]
			var mat: StandardMaterial3D = s["mat"]
			var aim_yaw := atan2(flat.x, flat.z)
			var roll := 0.42 if style == 2 else (-0.28 if style == 1 else 0.12)
			var pitch := 0.22 if style == 3 else 0.06
			node.position = pos + flat * 0.22 + Vector3(0.0, 1.12, 0.0)
			node.rotation = Vector3(pitch, aim_yaw - float(s["yaw_dir"]) * 0.48, roll)
			node.scale = base_sc
			mat.albedo_color = slash_col
			node.visible = true
			_has_active_swings = true
			break

	# Tempered weapon sparks along the swing arc (+1..+5 or heavy strike)
	if heavy or upgrade_level >= 1:
		var spark_cnt := (5 if heavy else 2) + mini(upgrade_level, 5)
		var spark_col := Color(slash_col.r, slash_col.g, slash_col.b)
		var right_v := Vector3(flat.z, 0.0, -flat.x)
		for i in spark_cnt:
			var ang_off := _rng.randf_range(-0.9, 0.9)
			var dir := (flat * cos(ang_off) + right_v * sin(ang_off)).normalized()
			var sp_pos := pos + dir * (1.25 * reach_scale) + Vector3(0.0, _rng.randf_range(0.9, 1.35), 0.0)
			var vel := dir * _rng.randf_range(2.2, 4.4) + Vector3(0.0, _rng.randf_range(0.8, 2.2), 0.0)
			_spawn_particle(sp_pos, vel, spark_col, 2.4, 0.26, 6.0, Vector3.ONE * 0.52)


func spawn_combat_hit(pos: Vector3, heavy: bool = false, accent_color: Color = Color(-1.0, -1.0, -1.0)) -> void:
	var count := 12 if heavy else 7
	var col := Color(1.0, 0.78, 0.22) if heavy else Color(1.0, 0.42, 0.28)
	if accent_color.r >= 0.0:
		col = col.lerp(Color(accent_color.r, accent_color.g, accent_color.b), 0.55)
	for i in count:
		var v := Vector3(_rng.randf_range(-4.5, 4.5), _rng.randf_range(2.0, 5.4), _rng.randf_range(-4.5, 4.5))
		_spawn_particle(pos + Vector3(0.0, 1.1, 0.0), v, col, 2.6, 0.42, 12.0, Vector3.ONE * (0.95 if heavy else 0.70))
	_spawn_ring(pos + Vector3(0.0, 0.85, 0.0), 2.4 if heavy else 1.6, Color(col.r, col.g, col.b, 0.80), 4.4)


func spawn_pickup_burst(pos: Vector3) -> void:
	for i in 8:
		var ang := (float(i) / 8.0) * TAU
		var v := Vector3(cos(ang) * 1.4, _rng.randf_range(2.4, 4.0), sin(ang) * 1.4)
		_spawn_particle(pos + Vector3(0.0, 0.6, 0.0), v, Color(1.0, 0.88, 0.35), 2.2, 0.55, 3.0, Vector3.ONE * 0.65)
	_spawn_ring(pos + Vector3(0.0, 0.2, 0.0), 1.8, Color(1.0, 0.90, 0.42, 0.72), 3.4)


func spawn_step_puff(pos: Vector3, in_water: bool = false) -> void:
	if in_water:
		_spawn_ring(Vector3(pos.x, pos.y + 0.06, pos.z), 1.65, Color(0.76, 0.94, 0.98, 0.62), 2.3)
		_spawn_ring(Vector3(pos.x, pos.y + 0.05, pos.z), 1.05, Color(0.88, 0.98, 1.0, 0.52), 3.4)
		var drop_cnt := 4 if _active_mote_limit >= 14 else 2
		for i in drop_cnt:
			var v := Vector3(_rng.randf_range(-1.8, 1.8), _rng.randf_range(2.0, 3.6), _rng.randf_range(-1.8, 1.8))
			_spawn_particle(pos + Vector3(0.0, 0.14, 0.0), v, Color(0.76, 0.94, 0.98), 0.25, 0.34, 12.0, Vector3.ONE * 0.45)
	else:
		for i in 3:
			var v := Vector3(_rng.randf_range(-1.1, 1.1), _rng.randf_range(0.7, 1.6), _rng.randf_range(-1.1, 1.1))
			_spawn_particle(pos + Vector3(0.0, 0.12, 0.0), v, Color(0.64, 0.60, 0.52), 0.0, 0.34, 3.5, Vector3.ONE * 0.75)


func spawn_heal_sparkle(pos: Vector3) -> void:
	for i in 10:
		var ang := (float(i) / 10.0) * TAU
		var off := Vector3(cos(ang) * 0.9, 0.3, sin(ang) * 0.9)
		var v := Vector3(cos(ang) * 0.5, _rng.randf_range(2.2, 3.8), sin(ang) * 0.5)
		_spawn_particle(pos + off, v, Color(0.42, 1.0, 0.62), 2.2, 0.75, -1.2, Vector3.ONE * 0.75)
	_spawn_ring(pos + Vector3(0.0, 0.14, 0.0), 2.2, Color(0.42, 1.0, 0.62, 0.75), 2.6)


func spawn_build_burst(pos: Vector3) -> void:
	for i in 10:
		var ang := (float(i) / 10.0) * TAU
		var v := Vector3(cos(ang) * 2.4, _rng.randf_range(1.6, 3.4), sin(ang) * 2.4)
		_spawn_particle(pos + Vector3(0.0, 0.3, 0.0), v, Color(0.88, 0.78, 0.54), 0.8, 0.55, 8.0, Vector3.ONE * 0.95)
	_spawn_ring(pos + Vector3(0.0, 0.16, 0.0), 2.6, Color(1.0, 0.82, 0.42, 0.75), 3.0)


func update_vfx(delta: float, focus_pos: Vector3, biome_id: BiomeData.BiomeId, night_factor: float, wind_dir: Vector2, wind_strength: float) -> void:
	if _has_active_particles:
		var any_p := false
		for p in _particles:
			if not bool(p["active"]):
				continue
			var life: float = float(p["life"]) - delta
			p["life"] = life
			var node: MeshInstance3D = p["node"]
			if life <= 0.0:
				p["active"] = false
				node.visible = false
			else:
				any_p = true
				var vel: Vector3 = p["vel"]
				vel.y -= float(p["gravity"]) * delta
				p["vel"] = vel
				node.position += vel * delta
				node.rotation += (p["rot_vel"] as Vector3) * delta
				var ratio := clampf(life / maxf(0.01, float(p["max_life"])), 0.0, 1.0)
				node.scale = (p["base_scale"] as Vector3) * ratio
		_has_active_particles = any_p

	if _has_active_rings:
		var any_r := false
		for r in _rings:
			if not bool(r["active"]):
				continue
			var t: float = float(r["t"]) + delta * float(r["speed"])
			r["t"] = t
			var node: MeshInstance3D = r["node"]
			var mat: StandardMaterial3D = r["mat"]
			if t >= 1.0:
				r["active"] = false
				node.visible = false
			else:
				any_r = true
				var sc := lerpf(0.25, float(r["max_r"]), t)
				node.scale = Vector3(sc, 1.0, sc)
				mat.albedo_color.a = (1.0 - t) * 0.72
		_has_active_rings = any_r

	if _has_active_swings:
		var any_s := false
		for s in _swings:
			if not bool(s["active"]):
				continue
			var t: float = float(s["t"]) + delta * 6.4
			s["t"] = t
			var node: MeshInstance3D = s["node"]
			var mat: StandardMaterial3D = s["mat"]
			if t >= 1.0:
				s["active"] = false
				node.visible = false
			else:
				any_s = true
				node.rotation.y += float(s["yaw_dir"]) * delta * 7.8
				var base_sc: Vector3 = s["base_scale"] as Vector3
				node.scale = base_sc * lerpf(0.86, 1.14, t)
				var base_col: Color = s["base_color"] as Color
				mat.albedo_color.a = (1.0 - t * t) * base_col.a
		_has_active_swings = any_s

	# Ambient fireflies / dust motes (single MultiMesh draw call)
	if _mote_mat != null:
		var target_col := Color(0.95, 0.96, 0.62, 0.70)
		match biome_id:
			BiomeData.BiomeId.DENSE_FOREST:
				target_col = Color(0.68, 1.0, 0.48, 0.85)
			BiomeData.BiomeId.CAVE:
				target_col = Color(0.38, 0.92, 1.0, 0.90)
			BiomeData.BiomeId.ABANDONED_AREA:
				target_col = Color(0.86, 0.62, 1.0, 0.78)
			BiomeData.BiomeId.BEACH, BiomeData.BiomeId.LAKE:
				target_col = Color(1.0, 0.95, 0.78, 0.65)
		var lt := minf(1.0, delta * 2.4)
		_mote_mat.albedo_color = _mote_mat.albedo_color.lerp(target_col, lt)
		_mote_mat.emission = _mote_mat.emission.lerp(Color(target_col.r, target_col.g, target_col.b), lt)
		_mote_mat.emission_energy_multiplier = lerpf(1.4, 3.6, night_factor)

	if _mote_mmi != null and _mote_mmi.multimesh != null:
		var mm := _mote_mmi.multimesh
		var wdx := wind_dir.x * wind_strength * 0.25 * delta
		var wdz := wind_dir.y * wind_strength * 0.25 * delta
		for idx in _active_mote_limit:
			var m: Dictionary = _motes[idx]
			var ph: float = float(m["phase"]) + delta * float(m["speed"])
			m["phase"] = ph
			var off: Vector3 = m["offset"]
			off.x += wdx
			off.z += wdz
			if off.x > 14.0:
				off.x = -14.0
			elif off.x < -14.0:
				off.x = 14.0
			if off.z > 14.0:
				off.z = -14.0
			elif off.z < -14.0:
				off.z = 14.0
			m["offset"] = off
			var m_pos := Vector3(focus_pos.x + off.x, focus_pos.y + off.y + sin(ph * 1.8) * 0.35, focus_pos.z + off.z)
			var m_sc := 0.65 + sin(ph * 2.8) * 0.35
			mm.set_instance_transform(idx, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * m_sc), m_pos))

	# Falling forest leaves (single MultiMesh draw call)
	var show_leaves := (biome_id == BiomeData.BiomeId.DENSE_FOREST or biome_id == BiomeData.BiomeId.GRASSLAND or biome_id == BiomeData.BiomeId.ABANDONED_AREA)
	if _leaf_mmi != null:
		_leaf_mmi.visible = show_leaves
		if show_leaves and _leaf_mmi.multimesh != null:
			var lmm := _leaf_mmi.multimesh
			var l_wx := wind_dir.x * wind_strength * 0.55
			var l_wz := wind_dir.y * wind_strength * 0.55
			for idx in _active_leaf_limit:
				var lf: Dictionary = _leaves[idx]
				var ph: float = float(lf["phase"]) + delta * 2.2
				lf["phase"] = ph
				var off: Vector3 = lf["offset"]
				off.y -= float(lf["fall_speed"]) * delta
				off.x += (l_wx + sin(ph) * 0.9) * delta
				off.z += (l_wz + cos(ph * 0.8) * 0.9) * delta
				if off.y < 0.0:
					off.y = _rng.randf_range(8.5, 13.5)
					off.x = _rng.randf_range(-15.0, 15.0)
					off.z = _rng.randf_range(-15.0, 15.0)
				lf["offset"] = off
				var l_basis := Basis.from_euler(Vector3(sin(ph * 1.3) * 0.8, ph, cos(ph * 1.1) * 0.6))
				lmm.set_instance_transform(idx, Transform3D(l_basis, focus_pos + off))

	# Circling stylized birds overhead during daytime
	var birds_vis := night_factor < 0.65
	for idx in _birds.size():
		var b: Dictionary = _birds[idx]
		var root: Node3D = b["root"]
		var b_on := birds_vis and idx < _active_bird_limit
		root.visible = b_on
		if not b_on:
			continue
		var ang: float = float(b["angle"]) + float(b["speed"]) * delta
		b["angle"] = ang
		var rad: float = float(b["radius"])
		var alt: float = float(b["alt"])
		var bpos := Vector3(focus_pos.x + cos(ang) * rad, alt + sin(ang * 2.0) * 1.8, focus_pos.z + sin(ang) * rad)
		root.position = bpos
		root.rotation.y = -ang
		var fp: float = float(b["flap_phase"]) + delta * 7.5
		b["flap_phase"] = fp
		var flap := sin(fp) * 0.55
		(b["left"] as MeshInstance3D).rotation.z = flap
		(b["right"] as MeshInstance3D).rotation.z = -flap


func _spawn_particle(
	pos: Vector3,
	vel: Vector3,
	col: Color,
	emission_energy: float,
	life: float,
	grav: float,
	base_scale: Vector3
) -> void:
	for p in _particles:
		if not bool(p["active"]):
			p["active"] = true
			p["vel"] = vel
			p["rot_vel"] = Vector3(_rng.randf_range(-8.0, 8.0), _rng.randf_range(-8.0, 8.0), _rng.randf_range(-8.0, 8.0))
			p["life"] = life
			p["max_life"] = life
			p["gravity"] = grav
			p["base_scale"] = base_scale
			var node: MeshInstance3D = p["node"]
			var mat: StandardMaterial3D = p["mat"]
			var mult := 1.0 + clampf(emission_energy * 0.35, 0.0, 1.0)
			mat.albedo_color = Color(minf(col.r * mult, 1.4), minf(col.g * mult, 1.4), minf(col.b * mult, 1.4), 1.0)
			node.position = pos
			node.scale = base_scale
			node.visible = true
			_has_active_particles = true
			return


func _spawn_ring(pos: Vector3, max_r: float, col: Color, speed: float) -> void:
	for r in _rings:
		if not bool(r["active"]):
			r["active"] = true
			r["t"] = 0.0
			r["max_r"] = max_r
			r["speed"] = speed
			var node: MeshInstance3D = r["node"]
			var mat: StandardMaterial3D = r["mat"]
			mat.albedo_color = col
			node.position = pos
			node.scale = Vector3(0.25, 1.0, 0.25)
			node.visible = true
			_has_active_rings = true
			return
