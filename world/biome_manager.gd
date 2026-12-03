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
		"Dense Forest",
		Color(0.16, 0.34, 0.16),
		Color(0.32, 0.30, 0.27),
		Color(0.28, 0.40, 0.34),
		0.0068,
		1.0, 0.85, 0.30, 0.90, 0.30, 0.85, false,
		Color(0.48, 0.58, 0.50)
	)
	biomes[BiomeData.BiomeId.GRASSLAND] = BiomeData.create(
		BiomeData.BiomeId.GRASSLAND,
		"Grassland",
		Color(0.29, 0.49, 0.21),
		Color(0.42, 0.39, 0.32),
		Color(0.48, 0.62, 0.56),
		0.0046,
		0.24, 1.20, 0.18, 0.35, 1.0, 0.15, false,
		Color(0.66, 0.72, 0.60)
	)
	biomes[BiomeData.BiomeId.MOUNTAIN] = BiomeData.create(
		BiomeData.BiomeId.MOUNTAIN,
		"Mountain",
		Color(0.44, 0.45, 0.47),
		Color(0.34, 0.35, 0.38),
		Color(0.50, 0.56, 0.64),
		0.0058,
		0.32, 0.22, 1.0, 0.18, 0.08, 0.12, false,
		Color(0.60, 0.66, 0.74)
	)
	biomes[BiomeData.BiomeId.RIVER] = BiomeData.create(
		BiomeData.BiomeId.RIVER,
		"River",
		Color(0.24, 0.34, 0.22),
		Color(0.38, 0.34, 0.26),
		Color(0.40, 0.54, 0.58),
		0.0054,
		0.15, 0.60, 0.45, 0.55, 0.25, 0.20, true,
		Color(0.56, 0.68, 0.70)
	)
	biomes[BiomeData.BiomeId.LAKE] = BiomeData.create(
		BiomeData.BiomeId.LAKE,
		"Lake",
		Color(0.24, 0.30, 0.24),
		Color(0.36, 0.33, 0.26),
		Color(0.36, 0.52, 0.60),
		0.0056,
		0.0, 0.12, 0.25, 0.20, 0.05, 0.0, true,
		Color(0.54, 0.66, 0.72)
	)
	biomes[BiomeData.BiomeId.BEACH] = BiomeData.create(
		BiomeData.BiomeId.BEACH,
		"Beach",
		Color(0.74, 0.66, 0.46),
		Color(0.60, 0.54, 0.38),
		Color(0.56, 0.66, 0.68),
		0.0042,
		0.05, 0.15, 0.35, 0.12, 0.05, 0.35, false,
		Color(0.76, 0.74, 0.62)
	)
	biomes[BiomeData.BiomeId.CAVE] = BiomeData.create(
		BiomeData.BiomeId.CAVE,
		"Cave",
		Color(0.20, 0.21, 0.24),
		Color(0.26, 0.25, 0.29),
		Color(0.18, 0.22, 0.28),
		0.0110,
		0.14, 0.16, 1.10, 0.25, 0.10, 0.25, false,
		Color(0.38, 0.44, 0.54)
	)
	biomes[BiomeData.BiomeId.ABANDONED_AREA] = BiomeData.create(
		BiomeData.BiomeId.ABANDONED_AREA,
		"Abandoned Area",
		Color(0.32, 0.33, 0.27),
		Color(0.36, 0.34, 0.30),
		Color(0.36, 0.38, 0.36),
		0.0076,
		0.26, 0.42, 0.65, 0.32, 0.16, 0.55, false,
		Color(0.52, 0.52, 0.48)
	)


func get_biome_data(bid: BiomeData.BiomeId) -> BiomeData:
	return biomes.get(bid, biomes[BiomeData.BiomeId.GRASSLAND]) as BiomeData


func sample_height(wx: float, wz: float) -> float:
	var cont := _continental_noise.get_noise_2d(wx, wz)
	var det := _detail_noise.get_noise_2d(wx, wz)

	# Keep spawn clearing gently above sea level so the player never spawns underwater
	var spawn_d := sqrt(wx * wx + wz * wz)
	var spawn_lift := clampf(1.0 - spawn_d / 38.0, 0.0, 1.0) * 0.26
	var base := cont + spawn_lift

	var h: float
	if base < -0.22:
		# Lake basins below sea level
		var basin_t := clampf((-0.22 - base) / 0.55, 0.0, 1.0)
		h = config.sea_level - 0.35 - basin_t * 4.8 + det * 0.5
	elif base < 0.34:
		# Beach -> Grassland / Dense Forest rolling terrain
		var land_t := clampf((base + 0.22) / 0.56, 0.0, 1.0)
		h = config.sea_level + land_t * 9.8 + det * 2.1
	else:
		# Mountain ridges & alpine peaks
		var m_t := clampf((base - 0.34) / 0.52, 0.0, 1.0)
		h = 9.8 + pow(m_t, 1.45) * (config.max_height - 9.8) + det * 2.8

	# Carve sinuous River channels across land
	var r_abs := absf(_river_noise.get_noise_2d(wx, wz))
	if r_abs < config.river_threshold and h > config.sea_level - 0.8 and spawn_d > 14.0:
		var river_t := 1.0 - (r_abs / config.river_threshold)
		var smooth_t := river_t * river_t * (3.0 - 2.0 * river_t)
		var river_bed := config.sea_level - 1.55
		h = lerpf(h, minf(h - config.river_depth, river_bed), smooth_t * 0.92)

	# Slightly flatten Abandoned Area plateaus for clean ruins placement
	var feat := _feature_noise.get_noise_2d(wx, wz)
	if feat < -0.52 and h > config.beach_height + 0.8 and h < config.mountain_height - 1.0:
		var flat_t := clampf((-0.52 - feat) / 0.16, 0.0, 1.0)
		h = lerpf(h, roundf(h * 0.5) * 2.0, flat_t * 0.45)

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
	if moist > 0.04:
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

	# Mountain snow caps on high elevations
	if bid == BiomeData.BiomeId.MOUNTAIN and h > config.mountain_height + 6.8:
		var snow_t := clampf((h - (config.mountain_height + 6.8)) / 4.2, 0.0, 1.0)
		col = col.lerp(Color(0.86, 0.90, 0.94), snow_t * 0.85)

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
