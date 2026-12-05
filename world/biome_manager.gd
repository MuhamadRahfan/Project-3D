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
		Color(0.14, 0.28, 0.14),
		Color(0.28, 0.26, 0.24),
		Color(0.24, 0.34, 0.30),
		0.0048,
		1.15, 0.90, 0.34, 0.95, 0.30, 0.90, false,
		Color(0.42, 0.50, 0.44)
	)
	biomes[BiomeData.BiomeId.GRASSLAND] = BiomeData.create(
		BiomeData.BiomeId.GRASSLAND,
		"Ashen Meadows",
		Color(0.24, 0.38, 0.19),
		Color(0.36, 0.33, 0.28),
		Color(0.38, 0.48, 0.44),
		0.0034,
		0.26, 1.25, 0.22, 0.40, 0.95, 0.16, false,
		Color(0.56, 0.62, 0.52)
	)
	biomes[BiomeData.BiomeId.MOUNTAIN] = BiomeData.create(
		BiomeData.BiomeId.MOUNTAIN,
		"Cragpeak Highlands",
		Color(0.36, 0.37, 0.40),
		Color(0.26, 0.27, 0.31),
		Color(0.42, 0.48, 0.56),
		0.0042,
		0.30, 0.24, 1.15, 0.20, 0.06, 0.14, false,
		Color(0.52, 0.58, 0.66)
	)
	biomes[BiomeData.BiomeId.RIVER] = BiomeData.create(
		BiomeData.BiomeId.RIVER,
		"Mistbrook River",
		Color(0.22, 0.30, 0.20),
		Color(0.34, 0.30, 0.24),
		Color(0.34, 0.46, 0.50),
		0.0042,
		0.14, 0.60, 0.45, 0.55, 0.22, 0.20, true,
		Color(0.48, 0.58, 0.62)
	)
	biomes[BiomeData.BiomeId.LAKE] = BiomeData.create(
		BiomeData.BiomeId.LAKE,
		"Sunken Mere",
		Color(0.20, 0.26, 0.22),
		Color(0.32, 0.29, 0.24),
		Color(0.30, 0.44, 0.52),
		0.0046,
		0.0, 0.12, 0.25, 0.20, 0.05, 0.0, true,
		Color(0.46, 0.56, 0.64)
	)
	biomes[BiomeData.BiomeId.BEACH] = BiomeData.create(
		BiomeData.BiomeId.BEACH,
		"Gravel Shore",
		Color(0.54, 0.48, 0.36),
		Color(0.44, 0.40, 0.31),
		Color(0.44, 0.52, 0.54),
		0.0034,
		0.04, 0.15, 0.38, 0.12, 0.05, 0.35, false,
		Color(0.62, 0.60, 0.50)
	)
	biomes[BiomeData.BiomeId.CAVE] = BiomeData.create(
		BiomeData.BiomeId.CAVE,
		"Shadow Hollow",
		Color(0.18, 0.19, 0.22),
		Color(0.24, 0.23, 0.27),
		Color(0.18, 0.22, 0.28),
		0.0075,
		0.16, 0.18, 1.15, 0.28, 0.08, 0.28, false,
		Color(0.34, 0.40, 0.48)
	)
	biomes[BiomeData.BiomeId.ABANDONED_AREA] = BiomeData.create(
		BiomeData.BiomeId.ABANDONED_AREA,
		"Forsaken Ruins",
		Color(0.28, 0.29, 0.24),
		Color(0.32, 0.30, 0.27),
		Color(0.32, 0.34, 0.33),
		0.0054,
		0.24, 0.40, 0.72, 0.30, 0.14, 0.55, false,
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


func sample_road_factor(wx: float, wz: float) -> float:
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
		var end_fade := sin(t * PI)
		var wiggle := _detail_noise.get_noise_2d(proj.x * 0.65, proj.y * 0.65) * 4.2 * end_fade
		var perp := Vector2(-ab.y, ab.x).normalized()
		var d := p.distance_to(proj + perp * wiggle)
		if d < min_d:
			min_d = d
	return clampf(1.0 - (min_d - 2.2) / 2.4, 0.0, 1.0)


func sample_height(wx: float, wz: float) -> float:
	var cont := _continental_noise.get_noise_2d(wx, wz)
	var det := _detail_noise.get_noise_2d(wx, wz)
	var ridge := 1.0 - absf(_detail_noise.get_noise_2d(wx * 0.55 + 140.0, wz * 0.55 - 90.0))

	# Bias landmass strongly positive (~85%+ solid land, avoiding flooded ocean worlds)
	var spawn_d := Vector2(wx - 16.0, wz - 16.0).length()
	var spawn_lift := clampf(1.0 - spawn_d / 55.0, 0.0, 1.0) * 0.24
	var base := cont + 0.18 + spawn_lift

	var h: float
	if base < -0.34:
		# Scenic valley lakes (rare, ~10-15% of map)
		var basin_t := clampf((-0.34 - base) / 0.42, 0.0, 1.0)
		h = config.sea_level - 0.45 - basin_t * 4.2 + det * 0.45
	elif base < 0.26:
		# Rolling hills, valleys, cliffs & forest terrain
		var land_t := clampf((base + 0.34) / 0.60, 0.0, 1.0)
		var hill_wave := sin(wx * 0.018) * cos(wz * 0.018) * 1.6
		h = config.sea_level + 1.2 + land_t * 11.4 + det * 2.7 + hill_wave
	else:
		# High rocky Medieval Dark Fantasy mountain ranges & jagged peaks
		var m_t := clampf((base - 0.26) / 0.56, 0.0, 1.0)
		h = 12.6 + pow(m_t, 1.38) * (config.max_height - 12.6) + ridge * (4.8 * m_t + 1.2) + det * 2.2

	# Carve narrower scenic rivers across lowlands
	var r_abs := absf(_river_noise.get_noise_2d(wx, wz))
	if r_abs < config.river_threshold and h > config.sea_level - 0.6 and h < 18.0 and spawn_d > 28.0:
		var river_t := 1.0 - (r_abs / config.river_threshold)
		var smooth_t := river_t * river_t * (3.0 - 2.0 * river_t)
		var river_bed := config.sea_level - 1.45
		h = lerpf(h, minf(h - config.river_depth, river_bed), smooth_t * 0.90)

	# Slightly flatten Abandoned Area plateaus for clean ruins placement
	var feat := _feature_noise.get_noise_2d(wx, wz)
	if feat < -0.52 and h > config.beach_height + 0.8 and h < config.mountain_height - 1.0:
		var flat_t := clampf((-0.52 - feat) / 0.16, 0.0, 1.0)
		h = lerpf(h, roundf(h * 0.5) * 2.0, flat_t * 0.45)

	# Level Sanctuary Medieval Village plateau (16, 16) so houses, tavern & smithy sit flush on ground
	if spawn_d < 34.0:
		var vil_t := clampf(1.0 - (spawn_d - 22.0) / 12.0, 0.0, 1.0)
		vil_t = vil_t * vil_t * (3.0 - 2.0 * vil_t)
		h = lerpf(h, 4.2, vil_t)

	# Level Blighted Castle Keep courtyard (-46, -44) and Ancient Crypt courtyard (46, -24)
	var keep_d := Vector2(wx + 46.0, wz + 44.0).length()
	if keep_d < 22.0:
		var kt := clampf(1.0 - (keep_d - 13.0) / 9.0, 0.0, 1.0)
		h = lerpf(h, maxf(7.5, roundf(h)), kt * 0.85)
	var crypt_d := Vector2(wx - 46.0, wz + 24.0).length()
	if crypt_d < 20.0:
		var ct := clampf(1.0 - (crypt_d - 12.0) / 8.0, 0.0, 1.0)
		h = lerpf(h, maxf(5.5, roundf(h)), ct * 0.85)

	# Gentle footpath smoothing above water
	if h > config.sea_level + 0.35:
		var rf := sample_road_factor(wx, wz)
		if rf > 0.01:
			var smooth_h := clampf(h, config.sea_level + 0.65, config.max_height)
			h = lerpf(h, smooth_h, rf * 0.25)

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


func sample_surface_color(wx: float, wz: float, h: float, normal: Vector3) -> Color:
	var bid := sample_biome_id(wx, wz, h)
	var bd := get_biome_data(bid)
	var col := bd.ground_color

	# Subtle natural tonal variation from detail noise
	var micro := _detail_noise.get_noise_2d(wx * 1.8, wz * 1.8) * 0.06
	col = Color(
		clampf(col.r + micro, 0.04, 0.96),
		clampf(col.g + micro * 0.9, 0.04, 0.96),
		clampf(col.b + micro * 0.7, 0.04, 0.96)
	)

	# Blend packed earth & worn cobblestone along Medieval Village & footpath roads
	var rf := sample_road_factor(wx, wz)
	if rf > 0.05 and h > config.sea_level + 0.25:
		var road_col := Color(0.34, 0.29, 0.22).lerp(Color(0.40, 0.38, 0.34), clampf(micro * 5.0 + 0.5, 0.0, 1.0))
		col = col.lerp(road_col, rf * 0.82)

	# Mountain snow caps on tall elevations
	if bid == BiomeData.BiomeId.MOUNTAIN and h > config.mountain_height + 11.0:
		var snow_t := clampf((h - (config.mountain_height + 11.0)) / 7.5, 0.0, 1.0)
		col = col.lerp(Color(0.84, 0.87, 0.92), snow_t * 0.82)

	# Slope-based rock exposure (Stylized Realistic cliffs & riverbanks)
	var slope := clampf(1.0 - normal.y, 0.0, 1.0)
	if slope > 0.14:
		var rock_t := clampf((slope - 0.14) / 0.28, 0.0, 1.0)
		col = col.lerp(bd.slope_color, rock_t)

	# Darken underwater bed slightly
	if h < config.sea_level:
		var depth_t := clampf((config.sea_level - h) / 3.5, 0.0, 1.0)
		col = col.lerp(Color(0.10, 0.16, 0.18), depth_t * 0.65)

	return col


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
