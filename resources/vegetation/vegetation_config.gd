class_name VegetationConfig
extends Resource

const TREES_FOREST: Array[String] = [
	"res://assets/nature/CommonTree_1.gltf",
	"res://assets/nature/CommonTree_2.gltf",
	"res://assets/nature/CommonTree_3.gltf",
	"res://assets/nature/CommonTree_4.gltf",
	"res://assets/nature/CommonTree_5.gltf",
	"res://assets/nature/Pine_1.gltf",
	"res://assets/nature/Pine_2.gltf",
	"res://assets/nature/Pine_3.gltf",
]
const TREES_MOUNTAIN: Array[String] = [
	"res://assets/nature/Pine_1.gltf",
	"res://assets/nature/Pine_2.gltf",
	"res://assets/nature/Pine_3.gltf",
	"res://assets/nature/Pine_4.gltf",
	"res://assets/nature/Pine_5.gltf",
]
const TREES_TWISTED: Array[String] = [
	"res://assets/nature/TwistedTree_1.gltf",
	"res://assets/nature/TwistedTree_2.gltf",
	"res://assets/nature/TwistedTree_3.gltf",
]
const TREES_DEAD: Array[String] = [
	"res://assets/nature/DeadTree_1.gltf",
	"res://assets/nature/DeadTree_2.gltf",
	"res://assets/nature/DeadTree_3.gltf",
	"res://assets/nature/DeadTree_4.gltf",
]
const ROCKS: Array[String] = [
	"res://assets/nature/Rock_Medium_1.gltf",
	"res://assets/nature/Rock_Medium_2.gltf",
	"res://assets/nature/Rock_Medium_3.gltf",
]
const BUSHES: Array[String] = [
	"res://assets/nature/Bush_Common.gltf",
	"res://assets/nature/Bush_Common_Flowers.gltf",
	"res://assets/nature/Fern_1.gltf",
	"res://assets/nature/Plant_1.gltf",
	"res://assets/nature/Plant_7.gltf",
]
const GRASS_COMMON: Array[String] = [
	"res://assets/nature/Grass_Common_Short.gltf",
	"res://assets/nature/Grass_Common_Tall.gltf",
]
const GRASS_WISPY: Array[String] = [
	"res://assets/nature/Grass_Wispy_Short.gltf",
	"res://assets/nature/Grass_Wispy_Tall.gltf",
]
const FLOWERS: Array[String] = [
	"res://assets/nature/Flower_3_Group.gltf",
	"res://assets/nature/Flower_4_Group.gltf",
	"res://assets/nature/Clover_1.gltf",
	"res://assets/nature/Clover_2.gltf",
]
const FALLEN_LEAVES: Array[String] = [
	"res://assets/nature/Petal_1.gltf",
	"res://assets/nature/Petal_2.gltf",
	"res://assets/nature/Petal_3.gltf",
	"res://assets/nature/Petal_4.gltf",
	"res://assets/nature/Petal_5.gltf",
]
const MUSHROOMS: Array[String] = [
	"res://assets/nature/Mushroom_Common.gltf",
	"res://assets/nature/Mushroom_Laetiporus.gltf",
]
const PEBBLES: Array[String] = [
	"res://assets/nature/Pebble_Round_1.gltf",
	"res://assets/nature/Pebble_Round_2.gltf",
	"res://assets/nature/Pebble_Round_3.gltf",
	"res://assets/nature/Pebble_Round_4.gltf",
	"res://assets/nature/Pebble_Square_1.gltf",
	"res://assets/nature/Pebble_Square_2.gltf",
	"res://assets/nature/Pebble_Square_3.gltf",
]
const PATH_STONES: Array[String] = [
	"res://assets/nature/RockPath_Round_Small_1.gltf",
	"res://assets/nature/RockPath_Round_Small_2.gltf",
	"res://assets/nature/RockPath_Square_Small_1.gltf",
	"res://assets/nature/RockPath_Square_Small_2.gltf",
]
const RUIN_SLABS: Array[String] = [
	"res://assets/nature/RockPath_Square_Wide.gltf",
	"res://assets/nature/RockPath_Square_Thin.gltf",
	"res://assets/nature/RockPath_Round_Wide.gltf",
]

@export var max_trees_per_chunk: int = 16
@export var max_grass_per_chunk: int = 104
@export var max_bushes_per_chunk: int = 12
@export var max_rocks_per_chunk: int = 10
@export var max_flowers_per_chunk: int = 20
@export var max_pebbles_per_chunk: int = 18
@export var max_leaves_per_chunk: int = 16
@export var max_fallen_per_chunk: int = 3
