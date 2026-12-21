class_name BiomeManager
extends RefCounted

var config: TerrainConfig = null
var biomes: Dictionary = {}

var _continental_noise := FastNoiseLite.new()
var _detail_noise := FastNoiseLite.new()
var _moisture_noise := FastNoiseLite.new()
var _temperature_noise := FastNoiseLite.new()
var _river_noise := FastNoiseLite.new()
var _feature_noise := FastNoiseLite.new()
var _ridge_noise := FastNoiseLite.new()
var _warp_noise := FastNoiseLite.new()


func _init(p_config: TerrainConfig = null) -> void:
	config = p_config if p_config != null else TerrainConfig.new()
	_init_biomes()
	configure_seed(config.world_seed)


func configure_seed(p_seed: int) -> void:
	config.world_seed = p_seed

	_continental_noise.seed = p_seed
	_continental_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_continental_noise.frequency = config.continental_frequency
	_continental_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	_continental_noise.fractal_octaves = 4
	_continental_noise.fractal_lacunarity = 2.05
	_continental_noise.fractal_gain = 0.48

	_detail_noise.seed = p_seed + 101
	_detail_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_detail_noise.frequency = config.detail_frequency
	_detail_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	_detail_noise.fractal_octaves = 3
	_detail_noise.fractal_gain = 0.45

	_moisture_noise.seed = p_seed + 202
	_moisture_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_moisture_noise.frequency = config.moisture_frequency
	_moisture_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	_moisture_noise.fractal_octaves = 3

	_temperature_noise.seed = p_seed + 303
	_temperature_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_temperature_noise.frequency = config.temperature_frequency
	_temperature_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	_temperature_noise.fractal_octaves = 2

	_river_noise.seed = p_seed + 404
	_river_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_river_noise.frequency = config.river_frequency
	_river_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	_river_noise.fractal_octaves = 2

	_feature_noise.seed = p_seed + 505
	_feature_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_feature_noise.frequency = config.feature_frequency
	_feature_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	_feature_noise.fractal_octaves = 2

	_ridge_noise.seed = p_seed + 606
	_ridge_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_ridge_noise.frequency = 0.0056
	_ridge_noise.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_ridge_noise.fractal_octaves = 4
	_ridge_noise.fractal_lacunarity = 2.12
	_ridge_noise.fractal_gain = 0.50

	_warp_noise.seed = p_seed + 707
	_warp_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_warp_noise.frequency = 0.0034
	_warp_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	_warp_noise.fractal_octaves = 2


func _init_biomes() -> void:
	biomes[BiomeData.BiomeId.DENSE_FOREST] = BiomeData.create(
		BiomeData.BiomeId.DENSE_FOREST,
		"Elderwood Forest",
		Color(0.76, 0.80, 0.72),
		Color(0.72, 0.70, 0.68),
		Color(0.24, 0.30, 0.28),
		0.0046,
		1.15, 0.95, 0.38, 0.95, 0.35, 0.90, false,
		Color(0.46, 0.49, 0.46)
	)
	biomes[BiomeData.BiomeId.GRASSLAND] = BiomeData.create(
		BiomeData.BiomeId.GRASSLAND,
		"Ashen Meadows",
		Color(0.92, 0.90, 0.80),
		Color(0.80, 0.77, 0.72),
		Color(0.36, 0.40, 0.39),
		0.0034,
		0.26, 1.25, 0.28, 0.42, 0.85, 0.16, false,
		Color(0.54, 0.54, 0.50)
	)
	biomes[BiomeData.BiomeId.MOUNTAIN] = BiomeData.create(
		BiomeData.BiomeId.MOUNTAIN,
		"Cragpeak Highlands",
		Color(0.86, 0.85, 0.84),
		Color(0.74, 0.74, 0.76),
		Color(0.38, 0.42, 0.48),
		0.0040,
		0.30, 0.22, 1.10, 0.20, 0.06, 0.14, false,
		Color(0.52, 0.54, 0.58)
	)
	biomes[BiomeData.BiomeId.RIVER] = BiomeData.create(
		BiomeData.BiomeId.RIVER,
		"Mistbrook River",
		Color(0.74, 0.76, 0.68),
		Color(0.74, 0.71, 0.66),
		Color(0.32, 0.40, 0.44),
		0.0042,
		0.14, 0.60, 0.55, 0.55, 0.22, 0.20, true,
		Color(0.48, 0.53, 0.55)
	)
	biomes[BiomeData.BiomeId.LAKE] = BiomeData.create(
		BiomeData.BiomeId.LAKE,
		"Sunken Mere",
		Color(0.66, 0.68, 0.64),
		Color(0.70, 0.68, 0.64),
		Color(0.28, 0.38, 0.44),
		0.0046,
		0.0, 0.12, 0.30, 0.20, 0.05, 0.0, true,
		Color(0.46, 0.52, 0.56)
	)
	biomes[BiomeData.BiomeId.BEACH] = BiomeData.create(
		BiomeData.BiomeId.BEACH,
		"Gravel Shore",
		Color(1.02, 0.95, 0.82),
		Color(0.86, 0.82, 0.74),
		Color(0.42, 0.46, 0.48),
		0.0034,
		0.04, 0.14, 0.48, 0.12, 0.05, 0.35, false,
		Color(0.56, 0.55, 0.50)
	)
	biomes[BiomeData.BiomeId.CAVE] = BiomeData.create(
		BiomeData.BiomeId.CAVE,
		"Shadow Hollow",
		Color(0.68, 0.67, 0.70),
		Color(0.64, 0.63, 0.68),
		Color(0.18, 0.21, 0.26),
		0.0072,
		0.16, 0.18, 1.15, 0.28, 0.08, 0.28, false,
		Color(0.38, 0.41, 0.46)
	)
	biomes[BiomeData.BiomeId.ABANDONED_AREA] = BiomeData.create(
		BiomeData.BiomeId.ABANDONED_AREA,
		"Forsaken Ruins",
		Color(0.82, 0.79, 0.72),
		Color(0.76, 0.74, 0.70),
		Color(0.30, 0.32, 0.31),
		0.0052,
		0.24, 0.40, 0.78, 0.30, 0.14, 0.55, false,
		Color(0.46, 0.46, 0.44)
	)


func get_biome_data(bid: BiomeData.BiomeId) -> BiomeData:
	return biomes.get(bid, biomes[BiomeData.BiomeId.GRASSLAND]) as BiomeData


# Structured 4-Region World Map (Sanctuary Village, Cragpeak Highlands, Ancient Forest, Ruined Settlement)
const WORLD_ZONES: Dictionary = {
	"sanctuary_village": {
		"name": "Sanctuary Village",
		"center": Vector2(16.0, 16.0),
		"radius": 32.0,
		"danger": 0,
	},
	"cragpeak_highlands": {
		"name": "Cragpeak Highlands",
		"center": Vector2(76.0, 56.0),
		"radius": 44.0,
		"danger": 3,
	},
	"ancient_forest": {
		"name": "Ancient Forest",
		"center": Vector2(-56.0, -12.0),
		"radius": 42.0,
		"danger": 1,
	},
	"ruined_settlement": {
		"name": "Ruined Settlement",
		"center": Vector2(46.0, -24.0),
		"radius": 34.0,
		"danger": 2,
	},
}

const ROAD_SEGMENTS: Array = [
	[Vector2(16.0, 16.0), Vector2(-46.0, -44.0)],  # Sanctuary Village -> Blighted Castle Keep (via Ancient Forest)
	[Vector2(16.0, 16.0), Vector2(46.0, -24.0)],   # Sanctuary Village -> Ruined Settlement & Ancient Crypt
	[Vector2(16.0, 16.0), Vector2(-58.0, -14.0)],  # Sanctuary Village -> Ancient Forest Trail & West Watchtower
	[Vector2(16.0, 16.0), Vector2(12.0, 62.0)],    # Sanctuary Village -> South Crossroads & Watchtower
	[Vector2(16.0, 16.0), Vector2(56.0, 18.0)],    # Sanctuary Village -> East Bridge
	[Vector2(56.0, 18.0), Vector2(56.0, 44.0)],    # East Bridge -> Cragpeak Foothill Trail & Highland Watch
	[Vector2(56.0, 44.0), Vector2(76.0, 56.0)],    # Highland Watch -> Cragpeak Mountain Pass
	[Vector2(46.0, -24.0), Vector2(36.0, -32.0)],  # Crypt Ruins -> Ruined Settlement Courtyard
]

# Village interior dirt/cobble walkways connecting plaza, tavern, study, smithy, merchant post, cottage & gates
const VILLAGE_PATHS: Array = [
	[Vector2(16.0, -5.5), Vector2(16.0, 34.5)],   # North Gate <-> Plaza <-> South Gate main lane
	[Vector2(16.0, 15.5), Vector2(6.8, 13.8)],    # Plaza -> Hearthstone Tavern & Inn
	[Vector2(16.0, 15.5), Vector2(24.5, 13.5)],   # Plaza -> Blacksmith Garrick's Smithy
	[Vector2(16.0, 15.5), Vector2(24.2, 22.0)],   # Plaza -> Merchant Trading Post & Barn
	[Vector2(16.0, 15.5), Vector2(8.5, 22.0)],    # Plaza -> Villager Cottage
	[Vector2(16.0, 15.5), Vector2(16.0, 8.6)],    # Plaza -> Elder Rowan's Study
]


func get_world_zone_id(wx: float, wz: float) -> String:
	var p := Vector2(wx, wz)
	if p.distance_to(Vector2(16.0, 16.0)) <= 32.0:
		return "sanctuary_village"
	if p.distance_to(Vector2(46.0, -24.0)) <= 34.0 or p.distance_to(Vector2(36.0, -32.0)) <= 22.0:
		return "ruined_settlement"
	if p.distance_to(Vector2(76.0, 56.0)) <= 44.0 or p.distance_to(Vector2(56.0, 44.0)) <= 24.0:
		return "cragpeak_highlands"
	if p.distance_to(Vector2(-56.0, -12.0)) <= 42.0 or p.distance_to(Vector2(-46.0, -44.0)) <= 30.0:
		return "ancient_forest"
	return "wild_frontier"


func get_world_zone_name(wx: float, wz: float) -> String:
	var zid := get_world_zone_id(wx, wz)
	if WORLD_ZONES.has(zid):
		return String((WORLD_ZONES[zid] as Dictionary).get("name", "Eternal Frontier"))
	return "Eternal Frontier"


func _smoothstep(edge0: float, edge1: float, x: float) -> float:
	var t := clampf((x - edge0) / (edge1 - edge0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


func _nearest_road_point(wx: float, wz: float) -> Dictionary:
	var p := Vector2(wx, wz)
	var min_d := 99999.0
	var best_pt := p
	var best_a := p
	var best_b := p
	var best_t := 0.0
	for seg in ROAD_SEGMENTS:
		var a: Vector2 = seg[0] as Vector2
		var b: Vector2 = seg[1] as Vector2
		var ab := b - a
		var ab_len2 := ab.length_squared()
		if ab_len2 < 0.01:
			continue
		var t := clampf((p - a).dot(ab) / ab_len2, 0.0, 1.0)
		var proj := a + ab * t
		if p.distance_squared_to(proj) > 196.0:
			continue
		var end_fade := sin(t * PI)
		var wiggle := _detail_noise.get_noise_2d(proj.x * 0.65, proj.y * 0.65) * 4.2 * end_fade
		var perp := Vector2(-ab.y, ab.x).normalized()
		var center_pt := proj + perp * wiggle
		var d := p.distance_to(center_pt)
		if d < min_d:
			min_d = d
			best_pt = center_pt
			best_a = a
			best_b = b
			best_t = t
	return {"dist": min_d, "center": best_pt, "a": best_a, "b": best_b, "t": best_t}


func sample_road_factor(wx: float, wz: float) -> float:
	if wx < -76.0 or wx > 94.0 or wz < -60.0 or wz > 78.0:
		return 0.0
	var p := Vector2(wx, wz)
	var nearest := _nearest_road_point(wx, wz)
	var road_f := 1.0 - _smoothstep(1.9, 4.5, float(nearest["dist"]))
	if wx < 2.0 or wx > 29.0 or wz < -10.0 or wz > 39.0:
		return clampf(road_f, 0.0, 1.0)

	var min_v := 99999.0
	for vseg in VILLAGE_PATHS:
		var va: Vector2 = vseg[0] as Vector2
		var vb: Vector2 = vseg[1] as Vector2
		var vab := vb - va
		var vlen2 := vab.length_squared()
		if vlen2 < 0.01:
			continue
		var vt := clampf((p - va).dot(vab) / vlen2, 0.0, 1.0)
		var vproj := va + vab * vt
		var vd := p.distance_to(vproj)
		if vd < min_v:
			min_v = vd

	# Worn central hearth/plaza circle around Waystone & Elder Rowan
	var plaza_d := p.distance_to(Vector2(16.0, 14.5))
	var plaza_f := 1.0 - _smoothstep(4.2, 8.2, plaza_d)
	var village_f := 1.0 - _smoothstep(1.5, 3.4, min_v)
	return clampf(maxf(road_f, maxf(village_f, plaza_f * 0.92)), 0.0, 1.0)


func _sample_base_terrain(wx: float, wz: float) -> float:
	# Subtle domain warping breaks regular noise grid artifacts and creates realistic valleys/spurs
	var warp_x := _warp_noise.get_noise_2d(wx + 31.0, wz - 19.0) * 26.0
	var warp_z := _warp_noise.get_noise_2d(wx - 47.0, wz + 53.0) * 26.0
	var swx := wx + warp_x
	var swz := wz + warp_z

	var cont := _continental_noise.get_noise_2d(swx, swz)
	var det := _detail_noise.get_noise_2d(wx * 0.72, wz * 0.72)
	var micro_det := _detail_noise.get_noise_2d(wx * 1.65 + 41.0, wz * 1.65 - 27.0)

	# True multi-octave ridged multifractal for sharp peaks, spurs, and eroded ridges
	var ridge_raw := clampf(_ridge_noise.get_noise_2d(swx, swz) * 0.5 + 0.5, 0.0, 1.0)
	var ridge := ridge_raw * ridge_raw

	# Bias landmass positive (~85%+ playable land; central basin stays open & explorable)
	var spawn_d := Vector2(wx - 16.0, wz - 16.0).length()
	var spawn_lift := _smoothstep(62.0, 0.0, spawn_d) * 0.22
	var base := cont + 0.16 + spawn_lift

	# 1. Lake & lowland basin
	var basin_t := clampf((-0.34 - base) / 0.42, 0.0, 1.0)
	var lake_h := config.sea_level - 0.35 - basin_t * 4.1 + det * 0.35

	# 2. Playable rolling plains & gentle hills (no periodic sin*cos bumps; smooth attenuated detail)
	var land_t := clampf((base + 0.36) / 0.64, 0.0, 1.0)
	var smooth_land := land_t * land_t * (3.0 - 2.0 * land_t)
	var hill_h := config.sea_level + 1.05 + smooth_land * 8.6 + det * 1.35 + ridge * 1.15 * smooth_land

	# 3. Foothills -> Mountain massif with distinct base, slopes, ridges, and peaks
	var m_t := clampf((base - 0.18) / 0.62, 0.0, 1.0)
	var foothill_curve := pow(m_t, 1.25)
	var mtn_h := 10.2 + foothill_curve * (config.max_height - 15.5) + ridge * (10.5 * foothill_curve + 1.4) + det * 1.15

	var lake_blend := _smoothstep(-0.44, -0.20, base)
	var mtn_blend := _smoothstep(0.14, 0.42, base)
	var h := lerpf(lake_h, hill_h, lake_blend)
	h = lerpf(h, mtn_h, mtn_blend)

	# Structured Cragpeak Highlands massif (SE quadrant around 76, 56) with dramatic peaks & foothill valley
	var crag_d := Vector2(wx - 88.0, wz - 68.0).length()
	if crag_d < 62.0:
		var crag_env := 1.0 - _smoothstep(14.0, 62.0, crag_d)
		var peak_shape := crag_env * crag_env * (18.5 + ridge * 14.0)
		var foothill_lift := (1.0 - _smoothstep(34.0, 62.0, crag_d)) * 4.5
		h = maxf(h, config.sea_level + 4.0 + foothill_lift + peak_shape)
	# Secondary twin ridge north-east of Cragpeak for a clear multi-peak distant silhouette
	var twin_d := Vector2(wx - 102.0, wz - 32.0).length()
	if twin_d < 46.0:
		var twin_env := 1.0 - _smoothstep(10.0, 46.0, twin_d)
		h = maxf(h, config.sea_level + 4.5 + twin_env * twin_env * (15.5 + ridge * 11.5))

	# Gentle Ancient Forest rolling floor (keep navigable woodland, never jagged spikes)
	var forest_d := Vector2(wx + 56.0, wz + 12.0).length()
	if forest_d < 40.0:
		var ft := 1.0 - _smoothstep(16.0, 40.0, forest_d)
		var target_forest_h := 5.2 + det * 1.65 + _continental_noise.get_noise_2d(wx * 0.5, wz * 0.5) * 2.2
		h = lerpf(h, clampf(target_forest_h, 2.8, 11.0), ft * 0.62)

	# Subtle natural ground micro-relief outside flat settlement core
	var vil_flat := 1.0 - _smoothstep(21.0, 38.0, spawn_d)
	h += micro_det * 0.24 * (1.0 - vil_flat) * lake_blend

	# Smoothly carve scenic rivers across lowlands (no sharp cliff banks)
	var r_abs := absf(_river_noise.get_noise_2d(wx, wz))
	var river_t := 1.0 - _smoothstep(0.0, config.river_threshold, r_abs)
	if river_t > 0.001:
		var elev_mask := _smoothstep(config.sea_level - 0.6, config.sea_level + 0.5, h) * (1.0 - _smoothstep(13.0, 19.5, h))
		var spawn_mask := _smoothstep(25.0, 40.0, spawn_d)
		var carve_w := river_t * elev_mask * spawn_mask
		var river_bed := minf(h - config.river_depth, config.sea_level - 1.45)
		h = lerpf(h, river_bed, carve_w * 0.90)

	# Smoothly level Abandoned Area plateaus for clean ruins placement
	var feat := _feature_noise.get_noise_2d(wx, wz)
	if feat < -0.50:
		var flat_t := _smoothstep(-0.50, -0.68, feat)
		var elev_ok := _smoothstep(config.beach_height + 0.4, config.beach_height + 1.8, h) * (1.0 - _smoothstep(config.mountain_height - 2.5, config.mountain_height, h))
		var target_ruin_h := 4.8 + _continental_noise.get_noise_2d(wx * 0.25, wz * 0.25) * 2.0
		h = lerpf(h, target_ruin_h, flat_t * elev_ok * 0.52)

	# Level Sanctuary Medieval Village plateau (16, 16) smoothly so all buildings, doors & NPCs sit flush
	if spawn_d < 38.0:
		h = lerpf(h, 4.2, vil_flat)

	# Smooth landmark & zone pads (Keep, Ruined Settlement, Watchtowers, Cragpeak Watch & Pass)
	var keep_d := Vector2(wx + 46.0, wz + 44.0).length()
	if keep_d < 24.0:
		var kt := 1.0 - _smoothstep(12.0, 24.0, keep_d)
		h = lerpf(h, 8.2, kt * 0.90)
	var crypt_d := Vector2(wx - 46.0, wz + 24.0).length()
	if crypt_d < 22.0:
		var ct := 1.0 - _smoothstep(11.0, 22.0, crypt_d)
		h = lerpf(h, 6.0, ct * 0.90)
	var ruin_house_d := Vector2(wx - 36.0, wz + 32.0).length()
	if ruin_house_d < 14.0:
		var rht := 1.0 - _smoothstep(6.0, 14.0, ruin_house_d)
		h = lerpf(h, 5.6, rht * 0.90)
	var wt1_d := Vector2(wx + 58.0, wz + 14.0).length()
	if wt1_d < 12.0:
		var w1t := 1.0 - _smoothstep(5.0, 12.0, wt1_d)
		h = lerpf(h, 6.2, w1t * 0.85)
	var wt2_d := Vector2(wx - 12.0, wz - 62.0).length()
	if wt2_d < 12.0:
		var w2t := 1.0 - _smoothstep(5.0, 12.0, wt2_d)
		h = lerpf(h, 6.4, w2t * 0.85)
	var highland_watch_d := Vector2(wx - 56.0, wz - 44.0).length()
	if highland_watch_d < 16.0:
		var hwt := 1.0 - _smoothstep(6.5, 16.0, highland_watch_d)
		h = lerpf(h, 11.5, hwt * 0.88)
	var crag_pass_d := Vector2(wx - 76.0, wz - 56.0).length()
	if crag_pass_d < 15.0:
		var cpt := 1.0 - _smoothstep(6.0, 15.0, crag_pass_d)
		h = lerpf(h, 16.8, cpt * 0.85)

	return h


func sample_height(wx: float, wz: float) -> float:
	var h := _sample_base_terrain(wx, wz)

	# Smooth road corridor grading (both cross-slope & longitudinal mountain pass) so all 8 roads stay walkable
	var water_safe := _smoothstep(config.sea_level + 0.20, config.sea_level + 0.95, h)
	if water_safe > 0.01 and wx >= -78.0 and wx <= 96.0 and wz >= -62.0 and wz <= 80.0:
		var nearest := _nearest_road_point(wx, wz)
		var dist_road := float(nearest["dist"])
		var pass_w := 1.0 - _smoothstep(2.6, 8.2, dist_road)
		if pass_w > 0.01:
			var cp: Vector2 = nearest["center"] as Vector2
			var ra: Vector2 = nearest["a"] as Vector2
			var rb: Vector2 = nearest["b"] as Vector2
			var rt := float(nearest["t"])
			var ha := _sample_base_terrain(ra.x, ra.y)
			var hb := _sample_base_terrain(rb.x, rb.y)
			var smooth_t := rt * rt * (3.0 - 2.0 * rt)
			var line_h := lerpf(ha, hb, smooth_t)
			var center_h := _sample_base_terrain(cp.x, cp.y)
			# Carve a natural banked pass whenever raw terrain rises sharply above the road's smooth grade
			var target_h := lerpf(center_h, line_h, 0.78)
			target_h = clampf(target_h, config.sea_level + 0.65, config.max_height)
			h = lerpf(h, target_h, pass_w * water_safe * 0.92)

	return h


func sample_biome_id(wx: float, wz: float, cached_h: float = INF) -> BiomeData.BiomeId:
	var h := cached_h if cached_h != INF else sample_height(wx, wz)
	var r_abs := absf(_river_noise.get_noise_2d(wx, wz))

	if r_abs < config.river_threshold * 0.88 and h <= config.sea_level + 0.95:
		return BiomeData.BiomeId.RIVER

	if h < config.sea_level - 0.10:
		return BiomeData.BiomeId.LAKE

	if h < config.beach_height:
		return BiomeData.BiomeId.BEACH

	var feat := _feature_noise.get_noise_2d(wx, wz)
	if feat > 0.50 and h >= 3.8:
		return BiomeData.BiomeId.CAVE

	if (feat < -0.50 or Vector2(wx - 46.0, wz + 24.0).length() < 26.0) and h >= config.beach_height + 0.4 and h < config.mountain_height:
		return BiomeData.BiomeId.ABANDONED_AREA

	if h >= config.mountain_height:
		return BiomeData.BiomeId.MOUNTAIN

	var moist := _moisture_noise.get_noise_2d(wx, wz)
	if Vector2(wx + 56.0, wz + 12.0).length() < 36.0:
		moist += 0.45
	if moist > 0.0:
		return BiomeData.BiomeId.DENSE_FOREST
	return BiomeData.BiomeId.GRASSLAND


func sample_biome_data(wx: float, wz: float) -> BiomeData:
	var bid := sample_biome_id(wx, wz)
	return get_biome_data(bid)


func sample_surface_splat(wx: float, wz: float, h: float, normal: Vector3, cached_bid: int = -1) -> Dictionary:
	var bid: BiomeData.BiomeId = (cached_bid as BiomeData.BiomeId) if cached_bid >= 0 else sample_biome_id(wx, wz, h)
	var bd := get_biome_data(bid)
	var tint := bd.ground_color

	var micro := _detail_noise.get_noise_2d(wx * 1.6, wz * 1.6)
	var patch := _moisture_noise.get_noise_2d(wx * 1.4 + 23.0, wz * 1.4 - 17.0)
	var moist := _moisture_noise.get_noise_2d(wx, wz)
	tint = Color(
		clampf(tint.r + micro * 0.05, 0.50, 1.30),
		clampf(tint.g + micro * 0.04, 0.50, 1.30),
		clampf(tint.b + micro * 0.03, 0.50, 1.30),
		1.0
	)

	var rf := sample_road_factor(wx, wz)
	if h <= config.sea_level + 0.25:
		rf *= _smoothstep(config.sea_level - 0.15, config.sea_level + 0.35, h)

	# Continuous moisture-driven soil & moss base so biome transitions are organic, not hard-stepped
	var forest_w := _smoothstep(-0.18, 0.22, moist)
	var soil_f := lerpf(0.20, 0.54, forest_w) + clampf(patch * 0.28 + 0.10, 0.0, 0.28)
	var moss_f := lerpf(0.22, 0.58, forest_w) + clampf(patch * 0.32 + 0.12, 0.0, 0.36)

	match bid:
		BiomeData.BiomeId.ABANDONED_AREA:
			soil_f = clampf(0.50 + micro * 0.20, 0.30, 0.82)
			moss_f = 0.45
		BiomeData.BiomeId.CAVE:
			soil_f = 0.68
			moss_f = 0.34
		BiomeData.BiomeId.BEACH, BiomeData.BiomeId.RIVER:
			soil_f = 0.64
			moss_f = 0.38
		BiomeData.BiomeId.MOUNTAIN:
			var elev_t := _smoothstep(config.mountain_height, config.mountain_height + 12.0, h)
			soil_f = lerpf(0.42, 0.24, elev_t)
			moss_f = lerpf(0.22, 0.08, elev_t)

	# Near Sanctuary buildings keep village ground neat & readable
	var spawn_d := Vector2(wx - 16.0, wz - 16.0).length()
	if spawn_d < 26.0:
		soil_f = lerpf(0.22, soil_f, _smoothstep(14.0, 26.0, spawn_d))

	# Subtle slope tint (avoid double-darkening cliff bases since terrain shader blends triplanar rock)
	var slope := clampf(1.0 - normal.y, 0.0, 1.0)
	if slope > 0.22:
		var rock_t := _smoothstep(0.22, 0.50, slope)
		tint = tint.lerp(bd.slope_color, rock_t * 0.25)

	tint.a = clampf(moss_f, 0.0, 1.0)
	return {
		"color": tint,
		"road": clampf(rf, 0.0, 1.0),
		"soil": clampf(soil_f, 0.0, 1.0),
	}


func sample_surface_color(wx: float, wz: float, h: float, normal: Vector3) -> Color:
	return sample_surface_splat(wx, wz, h, normal)["color"] as Color


func sample_river_mask(wx: float, wz: float) -> float:
	var r_abs := absf(_river_noise.get_noise_2d(wx, wz))
	var thresh := config.river_threshold * 1.18
	if r_abs >= thresh:
		return 0.0
	var t := 1.0 - (r_abs / thresh)
	return t * t * (3.0 - 2.0 * t)


func sample_river_flow(wx: float, wz: float) -> Vector2:
	var eps := 1.5
	var rx := _river_noise.get_noise_2d(wx + eps, wz) - _river_noise.get_noise_2d(wx - eps, wz)
	var rz := _river_noise.get_noise_2d(wx, wz + eps) - _river_noise.get_noise_2d(wx, wz - eps)
	var tangent := Vector2(-rz, rx)
	var len_sq := tangent.length_squared()
	if len_sq < 0.000001:
		return Vector2(0.8, 0.6)
	return tangent / sqrt(len_sq)
