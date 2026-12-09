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


const ROAD_SEGMENTS: Array = [
	[Vector2(16.0, 16.0), Vector2(-46.0, -44.0)],  # Sanctuary Village -> Blighted Castle Keep
	[Vector2(16.0, 16.0), Vector2(46.0, -24.0)],   # Sanctuary Village -> Ancient Crypt Ruins
	[Vector2(16.0, 16.0), Vector2(-58.0, -14.0)],  # Sanctuary Village -> Pinewoods Watchtower
	[Vector2(16.0, 16.0), Vector2(12.0, 62.0)],    # Sanctuary Village -> South Crossroads
	[Vector2(16.0, 16.0), Vector2(56.0, 18.0)],    # Sanctuary Village -> East Bridge & Hollow
]

# Village interior dirt/cobble walkways connecting plaza, tavern, study, smithy, barn, cottage & gates
const VILLAGE_PATHS: Array = [
	[Vector2(16.0, -5.5), Vector2(16.0, 34.5)],   # North Gate <-> Plaza <-> South Gate main lane
	[Vector2(16.0, 15.5), Vector2(6.8, 13.8)],    # Plaza -> Hearthstone Tavern
	[Vector2(16.0, 15.5), Vector2(24.5, 13.5)],   # Plaza -> Blacksmith Garrick's Smithy
	[Vector2(16.0, 15.5), Vector2(24.2, 22.0)],   # Plaza -> Village Barn & Wagon
	[Vector2(16.0, 15.5), Vector2(8.5, 22.0)],    # Plaza -> Villager Cottage
	[Vector2(16.0, 15.5), Vector2(16.0, 8.6)],    # Plaza -> Elder Rowan's Study
]


func _smoothstep(edge0: float, edge1: float, x: float) -> float:
	var t := clampf((x - edge0) / (edge1 - edge0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


func sample_road_factor(wx: float, wz: float) -> float:
	if wx < -68.0 or wx > 66.0 or wz < -54.0 or wz > 72.0:
		return 0.0
	var p := Vector2(wx, wz)
	var min_d := 99999.0
	for seg in ROAD_SEGMENTS:
		var a: Vector2 = seg[0] as Vector2
		var b: Vector2 = seg[1] as Vector2
		var ab := b - a
		var ab_len2 := ab.length_squared()
		if ab_len2 < 0.01:
			continue
		var t := clampf((p - a).dot(ab) / ab_len2, 0.0, 1.0)
		var proj := a + ab * t
		if p.distance_squared_to(proj) > 100.0:
			continue
		var end_fade := sin(t * PI)
		var wiggle := _detail_noise.get_noise_2d(proj.x * 0.65, proj.y * 0.65) * 4.2 * end_fade
		var perp := Vector2(-ab.y, ab.x).normalized()
		var d := p.distance_to(proj + perp * wiggle)
		if d < min_d:
			min_d = d

	var road_f := 1.0 - _smoothstep(1.8, 4.4, min_d)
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


func sample_height(wx: float, wz: float) -> float:
	var cont := _continental_noise.get_noise_2d(wx, wz)
	var det := _detail_noise.get_noise_2d(wx, wz)
	var micro_det := _detail_noise.get_noise_2d(wx * 2.15 + 41.0, wz * 2.15 - 27.0)
	var ridge_raw := _detail_noise.get_noise_2d(wx * 0.52 + 140.0, wz * 0.52 - 90.0)
	var ridge := clampf(1.0 - sqrt(ridge_raw * ridge_raw + 0.045), 0.0, 1.0)

	# Bias landmass strongly positive (~85%+ solid land, avoiding flooded ocean worlds)
	var spawn_d := Vector2(wx - 16.0, wz - 16.0).length()
	var spawn_lift := _smoothstep(58.0, 0.0, spawn_d) * 0.24
	var base := cont + 0.18 + spawn_lift

	# Continuous C1-smooth lake / rolling hills / mountain height regimes (zero vertical steps)
	var basin_t := clampf((-0.34 - base) / 0.42, 0.0, 1.0)
	var lake_h := config.sea_level - 0.35 - basin_t * 4.1 + det * 0.45

	var land_t := clampf((base + 0.38) / 0.68, 0.0, 1.0)
	var hill_wave := sin(wx * 0.017) * cos(wz * 0.017) * 1.55 + cos(wx * 0.031 + wz * 0.024) * 0.72
	var hill_h := config.sea_level + 0.75 + land_t * 11.4 + det * 2.25 + hill_wave

	var m_t := clampf((base - 0.22) / 0.58, 0.0, 1.0)
	var mtn_h := 12.2 + pow(m_t, 1.32) * (config.max_height - 12.2) + ridge * (4.4 * m_t + 0.65) + det * 1.95

	var lake_blend := _smoothstep(-0.44, -0.20, base)
	var mtn_blend := _smoothstep(0.16, 0.38, base)
	var h := lerpf(lake_h, hill_h, lake_blend)
	h = lerpf(h, mtn_h, mtn_blend)

	# Subtle natural ground undulation outside settlement centers (breaks flat polygon appearance)
	var vil_flat := 1.0 - _smoothstep(18.0, 34.0, spawn_d)
	h += micro_det * 0.38 * (1.0 - vil_flat) * lake_blend

	# Smoothly carve scenic rivers across lowlands (no sharp cliff banks)
	var r_abs := absf(_river_noise.get_noise_2d(wx, wz))
	var river_t := 1.0 - _smoothstep(0.0, config.river_threshold, r_abs)
	if river_t > 0.001:
		var elev_mask := _smoothstep(config.sea_level - 0.6, config.sea_level + 0.5, h) * (1.0 - _smoothstep(13.0, 19.5, h))
		var spawn_mask := _smoothstep(23.0, 38.0, spawn_d)
		var carve_w := river_t * elev_mask * spawn_mask
		var river_bed := minf(h - config.river_depth, config.sea_level - 1.45)
		h = lerpf(h, river_bed, carve_w * 0.90)

	# Smoothly level Abandoned Area plateaus for clean ruins placement (no harsh 2m steps)
	var feat := _feature_noise.get_noise_2d(wx, wz)
	if feat < -0.50:
		var flat_t := _smoothstep(-0.50, -0.68, feat)
		var elev_ok := _smoothstep(config.beach_height + 0.4, config.beach_height + 1.8, h) * (1.0 - _smoothstep(config.mountain_height - 2.5, config.mountain_height, h))
		var target_ruin_h := 4.8 + _continental_noise.get_noise_2d(wx * 0.25, wz * 0.25) * 2.4
		h = lerpf(h, target_ruin_h, flat_t * elev_ok * 0.52)

	# Level Sanctuary Medieval Village plateau (16, 16) smoothly so buildings & NPCs sit flush
	if spawn_d < 34.0:
		h = lerpf(h, 4.2, vil_flat)

	# Smooth courtyard & watchtower pads (no jagged steps or floating corners)
	var keep_d := Vector2(wx + 46.0, wz + 44.0).length()
	if keep_d < 24.0:
		var kt := 1.0 - _smoothstep(12.0, 24.0, keep_d)
		h = lerpf(h, 8.2, kt * 0.90)
	var crypt_d := Vector2(wx - 46.0, wz + 24.0).length()
	if crypt_d < 22.0:
		var ct := 1.0 - _smoothstep(11.0, 22.0, crypt_d)
		h = lerpf(h, 6.0, ct * 0.90)
	var wt1_d := Vector2(wx + 58.0, wz + 14.0).length()
	if wt1_d < 11.0:
		var w1t := 1.0 - _smoothstep(4.5, 11.0, wt1_d)
		h = lerpf(h, 6.2, w1t * 0.85)
	var wt2_d := Vector2(wx - 12.0, wz - 62.0).length()
	if wt2_d < 11.0:
		var w2t := 1.0 - _smoothstep(4.5, 11.0, wt2_d)
		h = lerpf(h, 6.4, w2t * 0.85)

	# Smooth footpath grading above water
	var water_safe := _smoothstep(config.sea_level + 0.15, config.sea_level + 0.85, h)
	if water_safe > 0.01:
		var rf := sample_road_factor(wx, wz)
		if rf > 0.01:
			var smooth_h := clampf(h, config.sea_level + 0.65, config.max_height)
			h = lerpf(h, smooth_h, rf * water_safe * 0.28)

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

	if feat < -0.50 and h >= config.beach_height + 0.4 and h < config.mountain_height:
		return BiomeData.BiomeId.ABANDONED_AREA

	if h >= config.mountain_height:
		return BiomeData.BiomeId.MOUNTAIN

	var moist := _moisture_noise.get_noise_2d(wx, wz)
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
	tint = Color(
		clampf(tint.r + micro * 0.06, 0.45, 1.35),
		clampf(tint.g + micro * 0.05, 0.45, 1.35),
		clampf(tint.b + micro * 0.04, 0.45, 1.35),
		1.0
	)

	var rf := sample_road_factor(wx, wz)
	if h <= config.sea_level + 0.25:
		rf *= _smoothstep(config.sea_level - 0.15, config.sea_level + 0.35, h)

	var soil_f := 0.18 + clampf(patch * 0.35 + 0.15, 0.0, 0.32)
	var moss_f := 0.25 + clampf(patch * 0.45 + 0.20, 0.0, 0.50)

	match bid:
		BiomeData.BiomeId.DENSE_FOREST:
			soil_f = clampf(0.55 + patch * 0.30, 0.35, 0.90)
			moss_f = clampf(0.60 + micro * 0.25, 0.35, 0.95)
		BiomeData.BiomeId.ABANDONED_AREA:
			soil_f = clampf(0.52 + micro * 0.22, 0.30, 0.85)
			moss_f = 0.48
		BiomeData.BiomeId.CAVE:
			soil_f = 0.72
			moss_f = 0.35
		BiomeData.BiomeId.BEACH, BiomeData.BiomeId.RIVER:
			soil_f = 0.65
			moss_f = 0.42
		BiomeData.BiomeId.MOUNTAIN:
			soil_f = 0.36
			moss_f = 0.18

	# Near Sanctuary buildings keep soil neat & moderate
	var spawn_d := Vector2(wx - 16.0, wz - 16.0).length()
	if spawn_d < 24.0:
		soil_f = lerpf(0.24, soil_f, _smoothstep(12.0, 24.0, spawn_d))

	# Gentle slope tinting
	var slope := clampf(1.0 - normal.y, 0.0, 1.0)
	if slope > 0.16:
		var rock_t := _smoothstep(0.16, 0.44, slope)
		tint = tint.lerp(bd.slope_color, rock_t * 0.75)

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
