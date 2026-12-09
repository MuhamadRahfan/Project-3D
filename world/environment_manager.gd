class_name EnvironmentManager
extends Node3D

signal time_phase_changed(phase_name: String, day_count: int)

const DAY_LENGTH_SECONDS := 240.0

var day_time: float = 0.32
var day_count: int = 1
var night_factor: float = 0.0
var sunset_factor: float = 0.0

var weather_manager: WeatherManager = null

var _world_env: Environment = null
var _sky_mat: ProceduralSkyMaterial = null
var _sun_light: DirectionalLight3D = null
var _cloud_mmi: MultiMeshInstance3D = null
var _cloud_mat: StandardMaterial3D = null
var _cloud_offsets: Array[Vector3] = []
var _cloud_scales: Array[Vector3] = []
var _last_phase: String = ""
var _sky_update_accum: float = 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 9001
	_build_sky_and_lights()
	_build_clouds(14)

	weather_manager = WeatherManager.new()
	weather_manager.name = "WeatherManager"
	add_child(weather_manager)


func _build_sky_and_lights() -> void:
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"

	_sky_mat = ProceduralSkyMaterial.new()
	_sky_mat.sky_top_color = Color(0.24, 0.50, 0.84)
	_sky_mat.sky_horizon_color = Color(0.66, 0.80, 0.88)
	_sky_mat.sky_curve = 0.18
	_sky_mat.ground_bottom_color = Color(0.14, 0.18, 0.14)
	_sky_mat.ground_horizon_color = Color(0.46, 0.58, 0.54)
	_sky_mat.sun_angle_max = 28.0
	_sky_mat.sun_curve = 0.12

	var sky := Sky.new()
	sky.sky_material = _sky_mat
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL

	_world_env = Environment.new()
	_world_env.background_mode = Environment.BG_SKY
	_world_env.sky = sky
	_world_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_world_env.ambient_light_sky_contribution = 0.45
	_world_env.ambient_light_color = Color(0.62, 0.70, 0.66)
	_world_env.ambient_light_energy = 0.92
	_world_env.tonemap_mode = Environment.TONE_MAPPER_ACES
	_world_env.tonemap_exposure = 1.06
	# Keep HDR Glow FBO disabled by default for Mali/GLES3 stability; enabled on PC High/Ultra
	_world_env.glow_enabled = false
	_world_env.glow_intensity = 0.35
	_world_env.glow_strength = 0.72
	_world_env.glow_bloom = 0.14
	_world_env.glow_hdr_threshold = 1.08
	_world_env.fog_enabled = true
	_world_env.fog_light_color = Color(0.54, 0.68, 0.72)
	_world_env.fog_density = 0.0046
	_world_env.fog_aerial_perspective = 0.35
	_world_env.fog_sky_affect = 0.45
	we.environment = _world_env
	add_child(we)

	_sun_light = DirectionalLight3D.new()
	_sun_light.name = "SunLight"
	_sun_light.rotation_degrees = Vector3(-48.0, 32.0, 0.0)
	_sun_light.light_color = Color(1.0, 0.95, 0.84)
	_sun_light.light_energy = 1.45
	_sun_light.shadow_enabled = false
	_sun_light.shadow_bias = 0.06
	_sun_light.directional_shadow_max_distance = 110.0
	add_child(_sun_light)


func _build_clouds(count: int) -> void:
	if _cloud_mmi != null:
		_cloud_mmi.queue_free()
		_cloud_mmi = null
	_cloud_offsets.clear()
	_cloud_scales.clear()

	var cmesh := SphereMesh.new()
	cmesh.radius = 0.5
	cmesh.height = 0.42
	cmesh.radial_segments = 10
	cmesh.rings = 5
	_cloud_mat = StandardMaterial3D.new()
	_cloud_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_cloud_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_cloud_mat.albedo_color = Color(0.96, 0.98, 1.0, 0.45)

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = cmesh
	mm.instance_count = count

	for i in count:
		var off := Vector3(
			_rng.randf_range(-135.0, 135.0),
			_rng.randf_range(46.0, 62.0),
			_rng.randf_range(-135.0, 135.0)
		)
		var sc := Vector3(_rng.randf_range(22.0, 44.0), _rng.randf_range(4.0, 7.5), _rng.randf_range(16.0, 32.0))
		_cloud_offsets.append(off)
		_cloud_scales.append(sc)
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(sc), off))

	_cloud_mmi = MultiMeshInstance3D.new()
	_cloud_mmi.multimesh = mm
	_cloud_mmi.material_override = _cloud_mat
	add_child(_cloud_mmi)


func apply_performance_settings(perf: PerformanceManager) -> void:
	if perf == null:
		return
	var shadows_on := perf.get_bool("shadows_enabled", false)
	var atlas_sz := clampi(perf.get_int("shadow_atlas_size", 1024), 512, 4096)
	var shadow_dist := perf.get_float("shadow_distance", 48.0)
	var splits := perf.get_int("shadow_splits", 2)
	if RenderingServer.get_rendering_device() != null or DisplayServer.get_name() != "headless":
		RenderingServer.directional_shadow_atlas_set_size(atlas_sz, false)
	if _sun_light != null:
		_sun_light.shadow_enabled = shadows_on
		_sun_light.directional_shadow_max_distance = shadow_dist
		_sun_light.directional_shadow_fade_start = 0.80
		if splits <= 1:
			_sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		elif splits == 2:
			_sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		else:
			_sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	if _world_env != null:
		# Avoid multi-pass HDR glow FBO overhead/driver instability on mobile GLES3 GPUs unless PC preset
		_world_env.glow_enabled = (not perf.is_mobile_platform and perf.current_preset >= PerformanceManager.Preset.HIGH) or (perf.is_mobile_platform and perf.current_preset == PerformanceManager.Preset.PC)
	var cc := perf.get_int("cloud_count", 14)
	if _cloud_offsets.size() != cc:
		_build_clouds(cc)
	if weather_manager != null:
		weather_manager.apply_performance_settings(perf)


func update_environment(delta: float, focus_pos: Vector3, current_biome: BiomeData) -> void:
	if weather_manager != null:
		weather_manager.update_weather(delta, focus_pos)

	var prev_t := day_time
	day_time = fmod(day_time + delta / DAY_LENGTH_SECONDS, 1.0)
	if day_time < prev_t:
		day_count += 1

	var sun_height := sin(day_time * TAU - PI * 0.2)
	night_factor = clampf((0.14 - sun_height) / 0.72, 0.0, 1.0)
	sunset_factor = clampf(1.0 - absf(sun_height - 0.05) / 0.34, 0.0, 1.0)

	var phase := get_time_phase()
	if phase != _last_phase:
		_last_phase = phase
		time_phase_changed.emit(phase, day_count)

	var rain_f := weather_manager.rain_intensity if weather_manager != null else 0.0
	var fog_boost := weather_manager.fog_boost if weather_manager != null else 0.0

	var day_top := Color(0.16, 0.22, 0.30)
	var day_hor := Color(0.46, 0.44, 0.40)
	var sunset_top := Color(0.22, 0.14, 0.24)
	var sunset_hor := Color(0.84, 0.44, 0.24)
	var night_top := Color(0.02, 0.03, 0.07)
	var night_hor := Color(0.07, 0.10, 0.17)
	var storm_top := Color(0.12, 0.14, 0.18)
	var storm_hor := Color(0.24, 0.27, 0.31)

	var sky_top := day_top.lerp(sunset_top, sunset_factor * 0.78).lerp(night_top, night_factor * 0.92).lerp(storm_top, rain_f * 0.62)
	var sky_hor := day_hor.lerp(sunset_hor, sunset_factor * 0.82).lerp(night_hor, night_factor * 0.90).lerp(storm_hor, rain_f * 0.62)

	var biome_fog := current_biome.fog_color if current_biome != null else Color(0.32, 0.36, 0.36)
	var target_fog := biome_fog.lerp(sky_hor, 0.62)
	var target_fog_d := clampf((current_biome.fog_density if current_biome != null else 0.0042) * 0.92 + fog_boost * 0.72, 0.0018, 0.0085)
	target_fog_d *= lerpf(1.0, 1.24, night_factor)
	if _is_underwater:
		target_fog = Color(0.05, 0.26, 0.34).lerp(Color(0.02, 0.10, 0.16), night_factor)
		target_fog_d = 0.048

	var biome_amb := current_biome.ambient_tint if current_biome != null else Color(0.48, 0.54, 0.52)
	var target_amb := biome_amb.lerp(Color(0.86, 0.54, 0.34), sunset_factor * 0.35).lerp(Color(0.20, 0.26, 0.42), night_factor * 0.72)
	var target_amb_e := lerpf(0.82, 0.44, night_factor) * lerpf(1.0, 0.74, rain_f)

	var target_sun := Color(0.98, 0.88, 0.70).lerp(Color(0.98, 0.48, 0.24), sunset_factor * 0.72).lerp(Color(0.50, 0.66, 0.94), night_factor * 0.84)
	var target_sun_e := lerpf(1.30, 0.40, night_factor) * lerpf(1.0, 0.52, rain_f)

	var lt := minf(1.0, delta * 2.0)
	_sky_update_accum += delta
	if _sky_mat != null and _sky_update_accum >= 0.25:
		var st := minf(1.0, _sky_update_accum * 2.0)
		_sky_update_accum = 0.0
		_sky_mat.sky_top_color = _sky_mat.sky_top_color.lerp(sky_top, st)
		_sky_mat.sky_horizon_color = _sky_mat.sky_horizon_color.lerp(sky_hor, st)
		_sky_mat.ground_horizon_color = _sky_mat.ground_horizon_color.lerp(target_fog, st)
	if _world_env == null or _sun_light == null:
		return
	_world_env.fog_light_color = _world_env.fog_light_color.lerp(target_fog, lt)
	_world_env.fog_density = lerpf(_world_env.fog_density, target_fog_d, lt)
	_world_env.ambient_light_color = _world_env.ambient_light_color.lerp(target_amb, lt)
	_world_env.ambient_light_energy = lerpf(_world_env.ambient_light_energy, target_amb_e, lt)
	_sun_light.light_color = _sun_light.light_color.lerp(target_sun, lt)
	_sun_light.light_energy = lerpf(_sun_light.light_energy, target_sun_e, lt)

	var pitch_deg := lerpf(-60.0, -18.0, sunset_factor * 0.65 + night_factor * 0.30)
	var yaw_deg := fmod(day_time * 360.0 + 30.0, 360.0)
	_sun_light.rotation_degrees = Vector3(pitch_deg, yaw_deg, 0.0)

	_update_clouds(delta, focus_pos, rain_f)


func _update_clouds(delta: float, focus_pos: Vector3, rain_f: float) -> void:
	if _cloud_mmi == null or _cloud_mmi.multimesh == null:
		return
	var wind_dir := weather_manager.wind_direction if weather_manager != null else Vector2(1.0, 0.0)
	var wind_spd := (weather_manager.wind_strength if weather_manager != null else 1.5) * 2.4
	var cloud_a := weather_manager.cloud_opacity if weather_manager != null else 0.45

	var base_c := Color(0.98, 0.99, 1.0).lerp(Color(1.0, 0.68, 0.48), sunset_factor * 0.62).lerp(Color(0.22, 0.28, 0.42), night_factor * 0.78)
	base_c = base_c.lerp(Color(0.36, 0.40, 0.46), rain_f * 0.65)
	_cloud_mat.albedo_color = Color(base_c.r, base_c.g, base_c.b, cloud_a)

	var mm := _cloud_mmi.multimesh
	for i in _cloud_offsets.size():
		var off: Vector3 = _cloud_offsets[i]
		off.x += wind_dir.x * wind_spd * delta
		off.z += wind_dir.y * wind_spd * delta
		if off.x > 135.0:
			off.x = -135.0
		elif off.x < -135.0:
			off.x = 135.0
		if off.z > 135.0:
			off.z = -135.0
		elif off.z < -135.0:
			off.z = 135.0
		_cloud_offsets[i] = off
		var pos := Vector3(focus_pos.x + off.x, off.y, focus_pos.z + off.z)
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(_cloud_scales[i]), pos))


var _is_underwater: bool = false


func set_underwater_state(submerged: bool) -> void:
	_is_underwater = submerged


func get_sun_direction() -> Vector3:
	if _sun_light != null:
		return (-_sun_light.global_transform.basis.z).normalized()
	return Vector3(-0.45, -0.75, -0.48).normalized()


func get_sun_color() -> Color:
	return _sun_light.light_color if _sun_light != null else Color(1.0, 0.95, 0.84)


func get_sky_horizon_color() -> Color:
	return _sky_mat.sky_horizon_color if _sky_mat != null else Color(0.66, 0.80, 0.88)


func get_sky_top_color() -> Color:
	return _sky_mat.sky_top_color if _sky_mat != null else Color(0.24, 0.50, 0.84)


func get_time_phase() -> String:
	var sun_height := sin(day_time * TAU - PI * 0.2)
	var nf := clampf((0.14 - sun_height) / 0.72, 0.0, 1.0)
	var sf := clampf(1.0 - absf(sun_height - 0.05) / 0.34, 0.0, 1.0)
	if nf > 0.62:
		return "Night"
	if sf > 0.48:
		return "Dawn" if day_time < 0.45 else "Sunset"
	return "Day"


func serialize_state() -> Dictionary:
	var d := {
		"day_time": day_time,
		"day_count": day_count,
	}
	if weather_manager != null:
		var wd := weather_manager.serialize_state()
		d["weather_state"] = wd["weather_state"]
		d["weather_timer"] = wd["weather_timer"]
	return d


func load_state(data: Dictionary) -> void:
	day_time = float(data.get("day_time", 0.32))
	day_count = maxi(1, int(data.get("day_count", 1)))
	if weather_manager != null:
		weather_manager.load_state(data)
