class_name EnvironmentManager
extends Node3D

signal time_phase_changed(phase_name: String, day_count: int)

const DAY_LENGTH_SECONDS := 240.0

var day_time: float = 0.32
var day_count: int = 1
var night_factor: float = 0.0

var weather_manager: WeatherManager = null

var _world_env: Environment = null
var _sun_light: DirectionalLight3D = null
var _cloud_mmi: MultiMeshInstance3D = null
var _cloud_mat: StandardMaterial3D = null
var _cloud_offsets: Array[Vector3] = []
var _cloud_scales: Array[Vector3] = []
var _last_phase: String = ""
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 9001
	_build_sky_and_lights()
	_build_clouds(12)

	weather_manager = WeatherManager.new()
	weather_manager.name = "WeatherManager"
	add_child(weather_manager)


func _build_sky_and_lights() -> void:
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	_world_env = Environment.new()
	_world_env.background_mode = Environment.BG_COLOR
	_world_env.background_color = Color(0.45, 0.64, 0.78)
	_world_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_world_env.ambient_light_color = Color(0.60, 0.68, 0.64)
	_world_env.ambient_light_energy = 0.88
	_world_env.fog_enabled = true
	_world_env.fog_light_color = Color(0.48, 0.62, 0.64)
	_world_env.fog_density = 0.0052
	we.environment = _world_env
	add_child(we)

	_sun_light = DirectionalLight3D.new()
	_sun_light.name = "SunLight"
	_sun_light.rotation_degrees = Vector3(-48.0, 32.0, 0.0)
	_sun_light.light_color = Color(1.0, 0.96, 0.86)
	_sun_light.light_energy = 1.32
	_sun_light.shadow_enabled = false
	add_child(_sun_light)


func _build_clouds(count: int) -> void:
	if _cloud_mmi != null:
		_cloud_mmi.queue_free()
		_cloud_mmi = null
	_cloud_offsets.clear()
	_cloud_scales.clear()

	var cmesh := BoxMesh.new()
	cmesh.size = Vector3(1.0, 1.0, 1.0)
	_cloud_mat = StandardMaterial3D.new()
	_cloud_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_cloud_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_cloud_mat.albedo_color = Color(0.95, 0.97, 1.0, 0.42)

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = cmesh
	mm.instance_count = count

	for i in count:
		var off := Vector3(
			_rng.randf_range(-130.0, 130.0),
			_rng.randf_range(44.0, 56.0),
			_rng.randf_range(-130.0, 130.0)
		)
		var sc := Vector3(_rng.randf_range(16.0, 36.0), _rng.randf_range(2.2, 4.4), _rng.randf_range(12.0, 26.0))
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
	if _sun_light != null:
		_sun_light.shadow_enabled = perf.get_bool("shadows_enabled", false)
	var cc := perf.get_int("cloud_count", 12)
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
	var sunset_factor := clampf(1.0 - absf(sun_height - 0.05) / 0.34, 0.0, 1.0)

	var phase := get_time_phase()
	if phase != _last_phase:
		_last_phase = phase
		time_phase_changed.emit(phase, day_count)

	var rain_f := weather_manager.rain_intensity if weather_manager != null else 0.0
	var fog_boost := weather_manager.fog_boost if weather_manager != null else 0.0

	var day_sky := Color(0.46, 0.68, 0.84)
	var sunset_sky := Color(0.84, 0.48, 0.36)
	var night_sky := Color(0.06, 0.09, 0.16)
	var storm_sky := Color(0.22, 0.26, 0.32)

	var sky_col := day_sky.lerp(sunset_sky, sunset_factor * 0.70).lerp(night_sky, night_factor * 0.88)
	sky_col = sky_col.lerp(storm_sky, rain_f * 0.55)

	var biome_fog := current_biome.fog_color if current_biome != null else Color(0.45, 0.58, 0.56)
	var target_fog := biome_fog.lerp(sky_col, 0.52)
	var target_fog_d := (current_biome.fog_density if current_biome != null else 0.0055) + fog_boost
	target_fog_d *= lerpf(1.0, 1.35, night_factor)

	var biome_amb := current_biome.ambient_tint if current_biome != null else Color(0.60, 0.68, 0.64)
	var target_amb := biome_amb.lerp(Color(0.95, 0.62, 0.42), sunset_factor * 0.32).lerp(Color(0.22, 0.30, 0.48), night_factor * 0.72)
	var target_amb_e := lerpf(0.92, 0.46, night_factor) * lerpf(1.0, 0.72, rain_f)

	var target_sun := Color(1.0, 0.96, 0.86).lerp(Color(1.0, 0.58, 0.34), sunset_factor * 0.65).lerp(Color(0.54, 0.72, 1.0), night_factor * 0.82)
	var target_sun_e := lerpf(1.38, 0.42, night_factor) * lerpf(1.0, 0.55, rain_f)

	var lt := minf(1.0, delta * 2.0)
	_world_env.background_color = _world_env.background_color.lerp(sky_col, lt)
	_world_env.fog_light_color = _world_env.fog_light_color.lerp(target_fog, lt)
	_world_env.fog_density = lerpf(_world_env.fog_density, target_fog_d, lt)
	_world_env.ambient_light_color = _world_env.ambient_light_color.lerp(target_amb, lt)
	_world_env.ambient_light_energy = lerpf(_world_env.ambient_light_energy, target_amb_e, lt)
	_sun_light.light_color = _sun_light.light_color.lerp(target_sun, lt)
	_sun_light.light_energy = lerpf(_sun_light.light_energy, target_sun_e, lt)

	var pitch_deg := lerpf(-58.0, -24.0, sunset_factor * 0.55 + night_factor * 0.35)
	var yaw_deg := fmod(day_time * 360.0 + 30.0, 360.0)
	_sun_light.rotation_degrees = Vector3(pitch_deg, yaw_deg, 0.0)

	_update_clouds(delta, focus_pos, sunset_factor, rain_f)


func _update_clouds(delta: float, focus_pos: Vector3, sunset_f: float, rain_f: float) -> void:
	if _cloud_mmi == null or _cloud_mmi.multimesh == null:
		return
	var wind_dir := weather_manager.wind_direction if weather_manager != null else Vector2(1.0, 0.0)
	var wind_spd := (weather_manager.wind_strength if weather_manager != null else 1.5) * 2.2
	var cloud_a := weather_manager.cloud_opacity if weather_manager != null else 0.45

	var base_c := Color(0.96, 0.98, 1.0).lerp(Color(1.0, 0.72, 0.54), sunset_f * 0.55).lerp(Color(0.24, 0.28, 0.38), night_factor * 0.75)
	base_c = base_c.lerp(Color(0.36, 0.40, 0.46), rain_f * 0.65)
	_cloud_mat.albedo_color = Color(base_c.r, base_c.g, base_c.b, cloud_a)

	var mm := _cloud_mmi.multimesh
	for i in _cloud_offsets.size():
		var off: Vector3 = _cloud_offsets[i]
		off.x += wind_dir.x * wind_spd * delta
		off.z += wind_dir.y * wind_spd * delta
		if off.x > 130.0:
			off.x = -130.0
		elif off.x < -130.0:
			off.x = 130.0
		if off.z > 130.0:
			off.z = -130.0
		elif off.z < -130.0:
			off.z = 130.0
		_cloud_offsets[i] = off
		var pos := Vector3(focus_pos.x + off.x, off.y, focus_pos.z + off.z)
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(_cloud_scales[i]), pos))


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
