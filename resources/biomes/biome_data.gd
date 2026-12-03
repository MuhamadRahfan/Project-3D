class_name BiomeData
extends Resource

enum BiomeId {
	DENSE_FOREST,
	GRASSLAND,
	MOUNTAIN,
	RIVER,
	LAKE,
	BEACH,
	CAVE,
	ABANDONED_AREA,
}

@export var biome_id: BiomeId = BiomeId.GRASSLAND
@export var display_name: String = "Grassland"
@export var ground_color: Color = Color(0.26, 0.44, 0.20)
@export var slope_color: Color = Color(0.38, 0.36, 0.33)
@export var fog_color: Color = Color(0.46, 0.58, 0.56)
@export var fog_density: float = 0.0055
@export var tree_density: float = 0.25
@export var grass_density: float = 1.0
@export var rock_density: float = 0.2
@export var bush_density: float = 0.3
@export var flower_density: float = 0.5
@export var fallen_tree_density: float = 0.08
@export var has_water: bool = false
@export var ambient_tint: Color = Color(0.62, 0.70, 0.64)


static func create(
	p_id: BiomeId,
	p_name: String,
	p_ground: Color,
	p_slope: Color,
	p_fog: Color,
	p_fog_dens: float,
	p_tree: float,
	p_grass: float,
	p_rock: float,
	p_bush: float,
	p_flower: float,
	p_fallen: float,
	p_water: bool,
	p_amb: Color
) -> BiomeData:
	var bd := BiomeData.new()
	bd.biome_id = p_id
	bd.display_name = p_name
	bd.ground_color = p_ground
	bd.slope_color = p_slope
	bd.fog_color = p_fog
	bd.fog_density = p_fog_dens
	bd.tree_density = p_tree
	bd.grass_density = p_grass
	bd.rock_density = p_rock
	bd.bush_density = p_bush
	bd.flower_density = p_flower
	bd.fallen_tree_density = p_fallen
	bd.has_water = p_water
	bd.ambient_tint = p_amb
	return bd
