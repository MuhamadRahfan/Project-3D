class_name PerformanceManager
extends Node

signal preset_changed(preset_name: String, settings: Dictionary)

enum Preset { LOW, MEDIUM, HIGH, PC }

const PRESET_NAMES: Array[String] = ["Low", "Medium", "High", "PC"]

const ANDROID_PRESETS := {
	Preset.LOW: {
		"name": "Low",
		"render_distance": 2,
		"unload_margin": 1,
		"terrain_subdiv_near": 16,
		"terrain_subdiv_far": 8,
		"vegetation_density": 0.42,
		"grass_visibility_range": 22.0,
		"prop_visibility_range": 48.0,
		"tree_visibility_range": 82.0,
		"entity_visibility_range": 42.0,
		"label_visibility_range": 14.0,
		"collider_chunk_radius": 1,
		"rain_drops": 80,
		"cloud_count": 6,
		"commits_per_frame": 1,
		"shadows_enabled": false,
		"shadow_atlas_size": 512,
		"shadow_distance": 28.0,
		"shadow_splits": 1,
		"prop_cast_shadows": false,
		"camera_far": 112.0,
		"vfx_scale": 0.35,
		"water_quality": 0,
		"terrain_quality": 0,
	},
	Preset.MEDIUM: {
		"name": "Medium",
		"render_distance": 3,
		"unload_margin": 1,
		"terrain_subdiv_near": 20,
		"terrain_subdiv_far": 10,
		"vegetation_density": 0.70,
		"grass_visibility_range": 32.0,
		"prop_visibility_range": 68.0,
		"tree_visibility_range": 118.0,
		"entity_visibility_range": 56.0,
		"label_visibility_range": 18.0,
		"collider_chunk_radius": 1,
		"rain_drops": 160,
		"cloud_count": 10,
		"commits_per_frame": 1,
		"shadows_enabled": false,
		"shadow_atlas_size": 1024,
		"shadow_distance": 42.0,
		"shadow_splits": 2,
		"prop_cast_shadows": false,
		"camera_far": 148.0,
		"vfx_scale": 0.65,
		"water_quality": 1,
		"terrain_quality": 1,
	},
	Preset.HIGH: {
		"name": "High",
		"render_distance": 4,
		"unload_margin": 1,
		"terrain_subdiv_near": 24,
		"terrain_subdiv_far": 12,
		"vegetation_density": 0.92,
		"grass_visibility_range": 42.0,
		"prop_visibility_range": 92.0,
		"tree_visibility_range": 152.0,
		"entity_visibility_range": 70.0,
		"label_visibility_range": 22.0,
		"collider_chunk_radius": 2,
		"rain_drops": 240,
		"cloud_count": 14,
		"commits_per_frame": 2,
		"shadows_enabled": true,
		"shadow_atlas_size": 1024,
		"shadow_distance": 52.0,
		"shadow_splits": 2,
		"prop_cast_shadows": false,
		"camera_far": 184.0,
		"vfx_scale": 0.90,
		"water_quality": 1,
		"terrain_quality": 2,
	},
	Preset.PC: {
		"name": "PC",
		"render_distance": 5,
		"unload_margin": 2,
		"terrain_subdiv_near": 28,
		"terrain_subdiv_far": 14,
		"vegetation_density": 1.12,
		"grass_visibility_range": 56.0,
		"prop_visibility_range": 118.0,
		"tree_visibility_range": 195.0,
		"entity_visibility_range": 90.0,
		"label_visibility_range": 26.0,
		"collider_chunk_radius": 2,
		"rain_drops": 340,
		"cloud_count": 18,
		"commits_per_frame": 2,
		"shadows_enabled": true,
		"shadow_atlas_size": 2048,
		"shadow_distance": 84.0,
		"shadow_splits": 4,
		"prop_cast_shadows": true,
		"camera_far": 225.0,
		"vfx_scale": 1.0,
		"water_quality": 2,
		"terrain_quality": 3,
	},
}

const PC_PRESETS := {
	Preset.LOW: {
		"name": "Low",
		"render_distance": 3,
		"unload_margin": 1,
		"terrain_subdiv_near": 16,
		"terrain_subdiv_far": 8,
		"vegetation_density": 0.58,
		"grass_visibility_range": 28.0,
		"prop_visibility_range": 66.0,
		"tree_visibility_range": 115.0,
		"entity_visibility_range": 56.0,
		"label_visibility_range": 18.0,
		"collider_chunk_radius": 2,
		"rain_drops": 140,
		"cloud_count": 10,
		"commits_per_frame": 2,
		"shadows_enabled": false,
		"shadow_atlas_size": 1024,
		"shadow_distance": 40.0,
		"shadow_splits": 1,
		"prop_cast_shadows": false,
		"camera_far": 145.0,
		"vfx_scale": 0.60,
		"water_quality": 1,
		"terrain_quality": 1,
	},
	Preset.MEDIUM: {
		"name": "Medium",
		"render_distance": 4,
		"unload_margin": 1,
		"terrain_subdiv_near": 24,
		"terrain_subdiv_far": 12,
		"vegetation_density": 0.85,
		"grass_visibility_range": 38.0,
		"prop_visibility_range": 90.0,
		"tree_visibility_range": 150.0,
		"entity_visibility_range": 70.0,
		"label_visibility_range": 22.0,
		"collider_chunk_radius": 2,
		"rain_drops": 240,
		"cloud_count": 14,
		"commits_per_frame": 2,
		"shadows_enabled": false,
		"shadow_atlas_size": 1024,
		"shadow_distance": 54.0,
		"shadow_splits": 2,
		"prop_cast_shadows": false,
		"camera_far": 185.0,
		"vfx_scale": 0.85,
		"water_quality": 2,
		"terrain_quality": 2,
	},
	Preset.HIGH: {
		"name": "High",
		"render_distance": 5,
		"unload_margin": 2,
		"terrain_subdiv_near": 24,
		"terrain_subdiv_far": 12,
		"vegetation_density": 1.05,
		"grass_visibility_range": 50.0,
		"prop_visibility_range": 112.0,
		"tree_visibility_range": 190.0,
		"entity_visibility_range": 86.0,
		"label_visibility_range": 24.0,
		"collider_chunk_radius": 2,
		"rain_drops": 360,
		"cloud_count": 18,
		"commits_per_frame": 3,
		"shadows_enabled": true,
		"shadow_atlas_size": 2048,
		"shadow_distance": 76.0,
		"shadow_splits": 2,
		"prop_cast_shadows": true,
		"camera_far": 230.0,
		"vfx_scale": 1.0,
		"water_quality": 2,
		"terrain_quality": 2,
	},
	Preset.PC: {
		"name": "PC",
		"render_distance": 5,
		"unload_margin": 2,
		"terrain_subdiv_near": 32,
		"terrain_subdiv_far": 16,
		"vegetation_density": 1.22,
		"grass_visibility_range": 66.0,
		"prop_visibility_range": 140.0,
		"tree_visibility_range": 235.0,
		"entity_visibility_range": 110.0,
		"label_visibility_range": 30.0,
		"collider_chunk_radius": 2,
		"rain_drops": 480,
		"cloud_count": 22,
		"commits_per_frame": 3,
		"shadows_enabled": true,
		"shadow_atlas_size": 2048,
		"shadow_distance": 105.0,
		"shadow_splits": 4,
		"prop_cast_shadows": true,
		"camera_far": 270.0,
		"vfx_scale": 1.0,
		"water_quality": 3,
		"terrain_quality": 3,
	},
}

var is_mobile_platform: bool = false
var current_preset: Preset = Preset.MEDIUM
var current_settings: Dictionary = {}
var render_distance_override: int = -1


func _ready() -> void:
	is_mobile_platform = OS.has_feature("android") or OS.has_feature("ios") or OS.has_feature("mobile")
	var default_preset := Preset.MEDIUM if is_mobile_platform else Preset.PC
	apply_preset(default_preset)


func apply_preset(preset: Preset) -> void:
	current_preset = preset
	var table: Dictionary = ANDROID_PRESETS if is_mobile_platform else PC_PRESETS
	current_settings = (table.get(preset, table[Preset.MEDIUM]) as Dictionary).duplicate(true)
	if render_distance_override >= 2:
		current_settings["render_distance"] = clampi(render_distance_override, 2, 6)
		current_settings["camera_far"] = maxf(float(current_settings.get("camera_far", 148.0)), float(render_distance_override) * 38.0 + 35.0)
	preset_changed.emit(get_preset_name(), current_settings)


func apply_preset_by_name(p_name: String) -> void:
	render_distance_override = -1
	var lower := p_name.to_lower()
	match lower:
		"low":
			apply_preset(Preset.LOW)
		"medium":
			apply_preset(Preset.MEDIUM)
		"high":
			apply_preset(Preset.HIGH)
		"pc", "ultra":
			apply_preset(Preset.PC)
		_:
			apply_preset(Preset.MEDIUM)


func set_render_distance_override(chunks: int) -> void:
	render_distance_override = clampi(chunks, 2, 6) if chunks >= 2 else -1
	apply_preset(current_preset)


func apply_game_settings(gs: GameSettings) -> void:
	if gs == null:
		return
	apply_preset_by_name(gs.graphics_quality)
	var preset_rd := int(current_settings.get("render_distance", 3))
	if gs.render_distance >= 2 and gs.render_distance != preset_rd:
		set_render_distance_override(gs.render_distance)


func cycle_preset() -> String:
	var next_idx := (int(current_preset) + 1) % 4
	render_distance_override = -1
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
