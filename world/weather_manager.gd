class_name WeatherManager
extends Node3D

signal weather_changed(weather_name: String)

enum Weather { CLEAR, CLOUDY, FOGGY, RAIN, STORM }

const WEATHER_NAMES := {
	Weather.CLEAR: "Clear",
	Weather.CLOUDY: "Cloudy",
	Weather.FOGGY: "Foggy",
	Weather.RAIN: "Rain",
	Weather.STORM: "Storm",
}

var current_weather: Weather = Weather.CLEAR
var weather_timer: float = 55.0
var rain_intensity: float = 0.0
var fog_boost: float = 0.0
var cloud_opacity: float = 0.45
var wind_strength: float = 1.6
var wind_direction: Vector2 = Vector2(0.8, 0.5).normalized()

var _target_rain: float = 0.0
var _target_fog_boost: float = 0.0
var _target_cloud_opacity: float = 0.45
var _target_wind: float = 1.6

var _rain_mmi: MultiMeshInstance3D = null
var _rain_mat: StandardMaterial3D = null
var _rain_offsets: Array[Vector3] = []
var _rain_speeds: PackedFloat32Array = PackedFloat32Array()
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_build_rain_system(180)
	set_weather(Weather.CLEAR, true)


func apply_performance_settings(perf: PerformanceManager) -> void:
	if perf == null:
		return
	var target_drops := perf.get_int("rain_drops", 180)
	if _rain_mmi == null or _rain_offsets.size() != target_drops:
		_build_rain_system(target_drops)


func set_weather(w: Weather, instant: bool = false) -> void:
	current_weather = w
	match w:
		Weather.CLEAR:
			_target_rain = 0.0
			_target_fog_boost = 0.0
			_target_cloud_opacity = 0.38
			_target_wind = 1.4
		Weather.CLOUDY:
			_target_rain = 0.0
			_target_fog_boost = 0.0018
			_target_cloud_opacity = 0.78
			_target_wind = 2.4
		Weather.FOGGY:
			_target_rain = 0.0
			_target_fog_boost = 0.0085
			_target_cloud_opacity = 0.70
			_target_wind = 1.1
		Weather.RAIN:
			_target_rain = 0.72
			_target_fog_boost = 0.0042
			_target_cloud_opacity = 0.88
			_target_wind = 3.6
		Weather.STORM:
			_target_rain = 1.0
			_target_fog_boost = 0.0068
			_target_cloud_opacity = 0.96
			_target_wind = 5.8

	if instant:
		rain_intensity = _target_rain
		fog_boost = _target_fog_boost
		cloud_opacity = _target_cloud_opacity
		wind_strength = _target_wind
	weather_changed.emit(get_weather_name())


func set_weather_by_name(w_name: String, instant: bool = true) -> void:
	match w_name.to_upper():
		"CLOUDY":
			set_weather(Weather.CLOUDY, instant)
		"FOGGY":
			set_weather(Weather.FOGGY, instant)
		"RAIN":
			set_weather(Weather.RAIN, instant)
		"STORM":
			set_weather(Weather.STORM, instant)
		_:
			set_weather(Weather.CLEAR, instant)


func cycle_weather() -> String:
	var next_w := (int(current_weather) + 1) % 5
	set_weather(next_w as Weather, false)
	weather_timer = _rng.randf_range(50.0, 95.0)
	return get_weather_name()


func get_weather_name() -> String:
	return String(WEATHER_NAMES.get(current_weather, "Clear"))


func update_weather(delta: float, focus_pos: Vector3) -> void:
	weather_timer -= delta
	if weather_timer <= 0.0:
		weather_timer = _rng.randf_range(48.0, 95.0)
		var roll := _rng.randf()
		if roll < 0.36:
			set_weather(Weather.CLEAR)
		elif roll < 0.58:
			set_weather(Weather.CLOUDY)
		elif roll < 0.72:
			set_weather(Weather.FOGGY)
		elif roll < 0.90:
			set_weather(Weather.RAIN)
		else:
			set_weather(Weather.STORM)

	var t := minf(1.0, delta * 0.45)
	rain_intensity = lerpf(rain_intensity, _target_rain, t)
	fog_boost = lerpf(fog_boost, _target_fog_boost, t)
	cloud_opacity = lerpf(cloud_opacity, _target_cloud_opacity, t)
	wind_strength = lerpf(wind_strength, _target_wind, t)

	# Gently veer wind direction over time
	var angle_shift := sin(Time.get_ticks_msec() * 0.00012) * delta * 0.08
	wind_direction = wind_direction.rotated(angle_shift).normalized()

	_update_rain_visuals(delta, focus_pos)


func _build_rain_system(drop_count: int) -> void:
	if _rain_mmi != null:
		_rain_mmi.queue_free()
		_rain_mmi = null
	_rain_offsets.clear()
	_rain_speeds.resize(drop_count)

	var box := BoxMesh.new()
	box.size = Vector3(0.035, 0.85, 0.035)
	_rain_mat = StandardMaterial3D.new()
	_rain_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_rain_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_rain_mat.albedo_color = Color(0.76, 0.86, 0.96, 0.55)

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = box
	mm.instance_count = drop_count

	for i in drop_count:
		var off := Vector3(
			_rng.randf_range(-16.0, 16.0),
			_rng.randf_range(0.0, 18.0),
			_rng.randf_range(-16.0, 16.0)
		)
		_rain_offsets.append(off)
		_rain_speeds[i] = _rng.randf_range(16.0, 23.0)
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, off))

	_rain_mmi = MultiMeshInstance3D.new()
	_rain_mmi.multimesh = mm
	_rain_mmi.material_override = _rain_mat
	_rain_mmi.visible = false
	add_child(_rain_mmi)


func _update_rain_visuals(delta: float, focus_pos: Vector3) -> void:
	if _rain_mmi == null or _rain_mmi.multimesh == null:
		return
	var active := rain_intensity > 0.04
	_rain_mmi.visible = active
	if not active:
		return

	_rain_mat.albedo_color.a = clampf(rain_intensity * 0.55, 0.0, 0.62)
	var mm := _rain_mmi.multimesh
	var active_count := int(clampf(rain_intensity, 0.15, 1.0) * float(_rain_offsets.size()))
	var wind_x := wind_direction.x * wind_strength * 0.9
	var wind_z := wind_direction.y * wind_strength * 0.9
	var tilt := Basis(Vector3.FORWARD, clampf(wind_x * 0.04, -0.25, 0.25)) * Basis(Vector3.RIGHT, clampf(wind_z * 0.04, -0.25, 0.25))

	for i in _rain_offsets.size():
		if i >= active_count:
			mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ZERO), Vector3(0.0, -50.0, 0.0)))
			continue
		var off: Vector3 = _rain_offsets[i]
		off.y -= _rain_speeds[i] * delta
		off.x += wind_x * delta
		off.z += wind_z * delta
		if off.y < -2.0:
			off.y = 18.0
			off.x = _rng.randf_range(-16.0, 16.0)
			off.z = _rng.randf_range(-16.0, 16.0)
		_rain_offsets[i] = off
		mm.set_instance_transform(i, Transform3D(tilt, focus_pos + off))


func serialize_state() -> Dictionary:
	return {
		"weather_state": get_weather_name().to_upper(),
		"weather_timer": weather_timer,
	}


func load_state(data: Dictionary) -> void:
	set_weather_by_name(String(data.get("weather_state", "CLEAR")), true)
	weather_timer = float(data.get("weather_timer", 55.0))
