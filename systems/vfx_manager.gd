class_name VFXManager
extends Node3D

const PARTICLE_POOL_SIZE := 64
const RING_POOL_SIZE := 14
const MOTE_COUNT := 26

var _particles: Array[Dictionary] = []
var _rings: Array[Dictionary] = []
var _motes: Array[Dictionary] = []
var _mote_mat: StandardMaterial3D = null
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_init_particle_pool()
	_init_ring_pool()
	_init_ambient_motes()


func _init_particle_pool() -> void:
	var box := BoxMesh.new()
	box.size = Vector3(0.14, 0.14, 0.14)
	for i in PARTICLE_POOL_SIZE:
		var mi := MeshInstance3D.new()
		mi.mesh = box
		var mat := StandardMaterial3D.new()
		mat.roughness = 0.6
		mat.emission_enabled = true
		mat.emission_energy_multiplier = 0.0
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
	torus.inner_radius = 0.72
	torus.outer_radius = 0.96
	torus.rings = 20
	torus.ring_segments = 6
	for i in RING_POOL_SIZE:
		var mi := MeshInstance3D.new()
		mi.mesh = torus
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


func _init_ambient_motes() -> void:
	_mote_mat = StandardMaterial3D.new()
	_mote_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mote_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mote_mat.albedo_color = Color(0.95, 0.96, 0.62, 0.75)
	_mote_mat.emission_enabled = true
	_mote_mat.emission = Color(0.95, 0.94, 0.55)
	_mote_mat.emission_energy_multiplier = 1.8

	var sph := SphereMesh.new()
	sph.radius = 0.065
	sph.height = 0.13
	sph.radial_segments = 6
	sph.rings = 4

	for i in MOTE_COUNT:
		var mi := MeshInstance3D.new()
		mi.mesh = sph
		mi.material_override = _mote_mat
		add_child(mi)
		_motes.append({
			"node": mi,
			"offset": Vector3(
				_rng.randf_range(-14.0, 14.0),
				_rng.randf_range(0.5, 4.0),
				_rng.randf_range(-14.0, 14.0)
			),
			"phase": _rng.randf() * TAU,
			"speed": _rng.randf_range(0.8, 1.6),
		})


func spawn_wood_chips(pos: Vector3) -> void:
	for i in 8:
		var v := Vector3(_rng.randf_range(-3.2, 3.2), _rng.randf_range(2.6, 5.2), _rng.randf_range(-3.2, 3.2))
		var sc := Vector3(_rng.randf_range(0.7, 1.4), _rng.randf_range(0.4, 0.8), _rng.randf_range(1.1, 2.0))
		_spawn_particle(pos + Vector3(0.0, 1.0, 0.0), v, Color(0.52, 0.34, 0.18), 0.0, 0.55, 14.0, sc)
	_spawn_ring(pos + Vector3(0.0, 0.15, 0.0), 1.6, Color(0.76, 0.62, 0.42, 0.60), 3.6)


func spawn_stone_sparks(pos: Vector3, is_ore: bool = false) -> void:
	for i in 9:
		var v := Vector3(_rng.randf_range(-3.8, 3.8), _rng.randf_range(2.8, 5.8), _rng.randf_range(-3.8, 3.8))
		var spark := (i % 2 == 0)
		var col := (Color(0.35, 0.94, 1.0) if is_ore else Color(1.0, 0.82, 0.35)) if spark else Color(0.55, 0.56, 0.58)
		var em := 2.4 if spark else 0.0
		_spawn_particle(pos + Vector3(0.0, 0.9, 0.0), v, col, em, 0.48, 15.0, Vector3.ONE * (0.65 if spark else 1.1))
	_spawn_ring(pos + Vector3(0.0, 0.15, 0.0), 1.8, Color(1.0, 0.86, 0.45, 0.65), 4.0)


func spawn_combat_hit(pos: Vector3, heavy: bool = false) -> void:
	var count := 12 if heavy else 7
	var col := Color(1.0, 0.78, 0.22) if heavy else Color(1.0, 0.42, 0.28)
	for i in count:
		var v := Vector3(_rng.randf_range(-4.5, 4.5), _rng.randf_range(2.0, 5.4), _rng.randf_range(-4.5, 4.5))
		_spawn_particle(pos + Vector3(0.0, 1.1, 0.0), v, col, 2.6, 0.42, 12.0, Vector3.ONE * (0.95 if heavy else 0.70))
	_spawn_ring(pos + Vector3(0.0, 0.85, 0.0), 2.4 if heavy else 1.6, Color(col.r, col.g, col.b, 0.80), 4.4)


func spawn_step_puff(pos: Vector3, in_water: bool = false) -> void:
	if in_water:
		_spawn_ring(Vector3(pos.x, pos.y + 0.12, pos.z), 1.45, Color(0.68, 0.94, 1.0, 0.68), 2.8)
		for i in 4:
			var v := Vector3(_rng.randf_range(-1.6, 1.6), _rng.randf_range(1.8, 3.2), _rng.randf_range(-1.6, 1.6))
			_spawn_particle(pos + Vector3(0.0, 0.18, 0.0), v, Color(0.66, 0.92, 1.0), 0.4, 0.36, 11.0, Vector3.ONE * 0.55)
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
	# Update burst particles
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
			var vel: Vector3 = p["vel"]
			vel.y -= float(p["gravity"]) * delta
			p["vel"] = vel
			node.position += vel * delta
			node.rotation += (p["rot_vel"] as Vector3) * delta
			var ratio := clampf(life / maxf(0.01, float(p["max_life"])), 0.0, 1.0)
			node.scale = (p["base_scale"] as Vector3) * ratio

	# Update expanding rings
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
			var sc := lerpf(0.25, float(r["max_r"]), t)
			node.scale = Vector3(sc, 1.0, sc)
			mat.albedo_color.a = (1.0 - t) * 0.72

	# Update ambient fireflies / dust motes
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

	for m in _motes:
		var ph: float = float(m["phase"]) + delta * float(m["speed"])
		m["phase"] = ph
		var off: Vector3 = m["offset"]
		off.x += wind_dir.x * wind_strength * 0.25 * delta
		off.z += wind_dir.y * wind_strength * 0.25 * delta
		if off.x > 14.0:
			off.x = -14.0
		elif off.x < -14.0:
			off.x = 14.0
		if off.z > 14.0:
			off.z = -14.0
		elif off.z < -14.0:
			off.z = 14.0
		m["offset"] = off
		var mi: MeshInstance3D = m["node"]
		mi.position = Vector3(focus_pos.x + off.x, focus_pos.y + off.y + sin(ph * 1.8) * 0.35, focus_pos.z + off.z)
		mi.scale = Vector3.ONE * (0.65 + sin(ph * 2.8) * 0.35)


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
			mat.albedo_color = col
			mat.emission = col
			mat.emission_energy_multiplier = emission_energy
			node.position = pos
			node.scale = base_scale
			node.visible = true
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
			return
