class_name PerformanceManager
extends Node

signal preset_changed(preset_name: String, settings: Dictionary)

enum Preset { LOW, MEDIUM, HIGH, ULTRA }

const PRESET_NAMES: Array[String] = ["Low", "Medium", "High", "Ultra"]

const ANDROID_PRESETS := {
	Preset.LOW: {
		"name": "Low",
		"render_distance": 2,
		"unload_margin": 1,
		"terrain_subdiv_near": 16,
		"terrain_subdiv_far": 8,
		"vegetation_density": 0.45,
		"grass_visibility_range": 24.0,
		"prop_visibility_range": 54.0,
		"tree_visibility_range": 88.0,
		"collider_chunk_radius": 1,
		"rain_drops": 100,
		"cloud_count": 8,
		"commits_per_frame": 1,
		"shadows_enabled": false,
		"camera_far": 120.0,
		"vfx_scale": 0.40,
		"water_quality": 0,
	},
	Preset.MEDIUM: {
		"name": "Medium",
		"render_distance": 3,
		"unload_margin": 1,
		"terrain_subdiv_near": 20,
		"terrain_subdiv_far": 10,
		"vegetation_density": 0.72,
		"grass_visibility_range": 34.0,
		"prop_visibility_range": 72.0,
		"tree_visibility_range": 125.0,
		"collider_chunk_radius": 2,
		"rain_drops": 180,
		"cloud_count": 12,
		"commits_per_frame": 1,
		"shadows_enabled": false,
		"camera_far": 155.0,
		"vfx_scale": 0.68,
		"water_quality": 1,
	},
	Preset.HIGH: {
		"name": "High",
		"render_distance": 4,
		"unload_margin": 1,
		"terrain_subdiv_near": 24,
		"terrain_subdiv_far": 12,
		"vegetation_density": 0.95,
		"grass_visibility_range": 44.0,
		"prop_visibility_range": 95.0,
		"tree_visibility_range": 160.0,
		"collider_chunk_radius": 2,
		"rain_drops": 260,
		"cloud_count": 16,
		"commits_per_frame": 2,
		"shadows_enabled": false,
		"camera_far": 190.0,
		"vfx_scale": 0.95,
		"water_quality": 1,
	},
	Preset.ULTRA: {
		"name": "Ultra",
		"render_distance": 5,
		"unload_margin": 2,
		"terrain_subdiv_near": 28,
		"terrain_subdiv_far": 14,
		"vegetation_density": 1.15,
		"grass_visibility_range": 56.0,
		"prop_visibility_range": 115.0,
		"tree_visibility_range": 195.0,
		"collider_chunk_radius": 2,
		"rain_drops": 360,
		"cloud_count": 20,
		"commits_per_frame": 2,
		"shadows_enabled": true,
		"camera_far": 225.0,
		"vfx_scale": 1.0,
		"water_quality": 2,
	},
}

const PC_PRESETS := {
	Preset.LOW: {
		"name": "Low",
		"render_distance": 3,
		"unload_margin": 1,
		"terrain_subdiv_near": 16,
		"terrain_subdiv_far": 8,
		"vegetation_density": 0.60,
		"grass_visibility_range": 30.0,
		"prop_visibility_range": 70.0,
		"tree_visibility_range": 120.0,
		"collider_chunk_radius": 2,
		"rain_drops": 140,
		"cloud_count": 10,
		"commits_per_frame": 2,
		"shadows_enabled": false,
		"camera_far": 150.0,
		"vfx_scale": 0.60,
		"water_quality": 1,
	},
	Preset.MEDIUM: {
		"name": "Medium",
		"render_distance": 4,
		"unload_margin": 1,
		"terrain_subdiv_near": 24,
		"terrain_subdiv_far": 12,
		"vegetation_density": 0.88,
		"grass_visibility_range": 40.0,
		"prop_visibility_range": 92.0,
		"tree_visibility_range": 155.0,
		"collider_chunk_radius": 2,
		"rain_drops": 240,
		"cloud_count": 14,
		"commits_per_frame": 2,
		"shadows_enabled": false,
		"camera_far": 190.0,
		"vfx_scale": 0.85,
		"water_quality": 2,
	},
	Preset.HIGH: {
		"name": "High",
		"render_distance": 5,
		"unload_margin": 2,
		"terrain_subdiv_near": 24,
		"terrain_subdiv_far": 12,
		"vegetation_density": 1.05,
		"grass_visibility_range": 52.0,
		"prop_visibility_range": 115.0,
		"tree_visibility_range": 195.0,
		"collider_chunk_radius": 2,
		"rain_drops": 360,
		"cloud_count": 18,
		"commits_per_frame": 3,
		"shadows_enabled": true,
		"camera_far": 235.0,
		"vfx_scale": 1.0,
		"water_quality": 2,
	},
	Preset.ULTRA: {
		"name": "Ultra",
		"render_distance": 6,
		"unload_margin": 2,
		"terrain_subdiv_near": 32,
		"terrain_subdiv_far": 16,
		"vegetation_density": 1.25,
		"grass_visibility_range": 68.0,
		"prop_visibility_range": 145.0,
		"tree_visibility_range": 240.0,
		"collider_chunk_radius": 3,
		"rain_drops": 500,
		"cloud_count": 24,
		"commits_per_frame": 3,
		"shadows_enabled": true,
		"camera_far": 280.0,
		"vfx_scale": 1.0,
		"water_quality": 3,
	},
}

var is_mobile_platform: bool = false
var current_preset: Preset = Preset.MEDIUM
var current_settings: Dictionary = {}
var render_distance_override: int = -1


func _ready() -> void:
	is_mobile_platform = OS.has_feature("android") or OS.has_feature("ios") or OS.has_feature("mobile")
	var default_preset := Preset.MEDIUM if is_mobile_platform else Preset.HIGH
	apply_preset(default_preset)


func apply_preset(preset: Preset) -> void:
	current_preset = preset
	var table: Dictionary = ANDROID_PRESETS if is_mobile_platform else PC_PRESETS
	current_settings = (table.get(preset, table[Preset.MEDIUM]) as Dictionary).duplicate(true)
	if render_distance_override >= 2:
		current_settings["render_distance"] = clampi(render_distance_override, 2, 6)
		current_settings["camera_far"] = maxf(float(current_settings.get("camera_far", 150.0)), float(render_distance_override) * 38.0 + 35.0)
	preset_changed.emit(get_preset_name(), current_settings)


func apply_preset_by_name(p_name: String) -> void:
	var lower := p_name.to_lower()
	match lower:
		"low":
			apply_preset(Preset.LOW)
		"medium":
			apply_preset(Preset.MEDIUM)
		"high":
			apply_preset(Preset.HIGH)
		"ultra":
			apply_preset(Preset.ULTRA)
		_:
			apply_preset(Preset.MEDIUM)


func set_render_distance_override(chunks: int) -> void:
	render_distance_override = clampi(chunks, 2, 6) if chunks >= 2 else -1
	apply_preset(current_preset)


func apply_game_settings(gs: GameSettings) -> void:
	if gs == null:
		return
	render_distance_override = clampi(gs.render_distance, 2, 6)
	apply_preset_by_name(gs.graphics_quality)


func cycle_preset() -> String:
	var next_idx := (int(current_preset) + 1) % 4
	apply_preset(next_idx as Preset)
	return get_preset_name()


func get_preset_name() -> String:
	return String(current_settings.get("name", "Medium"))


func get_int(key: String, default_val: int) -> int:
	return int(current_settings.get(key, default_val))


func get_float(key: String, default_val: float) -> float:
	return float(current_settings.get(key, default_val))


func get_bool(key: String, default_val: bool) -> bool:
	return bool(current_settings.get(key, default_val))
