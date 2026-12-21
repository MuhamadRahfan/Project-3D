class_name BuildingSystem
extends RefCounted
## Modular enterable building system: interactive doors, walkable multi-story stairs,
## furnished interiors, and functional gameplay stations (Inn, Merchant, Forge, Study, Loot Chest).

const VIL := "res://assets/medieval/village/"
const PROP := "res://assets/medieval/props/"


class InteractiveDoor extends Node3D:
	var door_id: String = ""
	var door_label: String = "Door"
	var is_open: bool = false
	var interact_radius: float = 3.0
	var open_angle_rad: float = deg_to_rad(95.0)
	var _pivot: Node3D = null
	var _leaf_body: StaticBody3D = null
	var _leaf_col: CollisionShape3D = null
	var _target_angle: float = 0.0

	func setup(p_id: String, p_label: String, door_mesh_path: String, prop_range: float = 85.0) -> void:
		door_id = p_id
		door_label = p_label
		name = "Door_" + p_id

		# Hinge on left edge of a ~1.4m doorway so swinging +95 deg opens cleanly inward/outward
		_pivot = Node3D.new()
		_pivot.name = "HingePivot"
		_pivot.position = Vector3(-0.68, 0.0, 0.0)
		add_child(_pivot)

		MedievalBuilder.spawn_asset(_pivot, door_mesh_path, Vector3(0.68, 0.0, 0.0), 0.0, Vector3.ONE, prop_range)

		_leaf_body = StaticBody3D.new()
		_leaf_body.name = "DoorLeafBody"
		_leaf_body.collision_layer = 8
		_leaf_body.collision_mask = 0
		_pivot.add_child(_leaf_body)

		_leaf_col = CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(1.36, 2.25, 0.18)
		_leaf_col.shape = box
		_leaf_col.position = Vector3(0.68, 1.12, 0.0)
		_leaf_body.add_child(_leaf_col)

	func toggle() -> bool:
		set_open(not is_open)
		return is_open

	func set_open(open_state: bool) -> void:
		is_open = open_state
		_target_angle = open_angle_rad if is_open else 0.0
		if _leaf_col != null:
			_leaf_col.disabled = is_open
		if _pivot != null and not is_inside_tree():
			_pivot.rotation.y = _target_angle

	func _process(delta: float) -> void:
		if _pivot != null and absf(_pivot.rotation.y - _target_angle) > 0.005:
			_pivot.rotation.y = lerp_angle(_pivot.rotation.y, _target_angle, minf(1.0, delta * 9.0))


class BuildingStation extends Node3D:
	var station_id: String = ""
	var station_type: String = ""  # "inn_rest", "forge_anvil", "merchant_counter", "lore_tome", "loot_chest"
	var display_name: String = ""
	var interact_radius: float = 3.2
	var loot_gold: int = 0
	var loot_potions: int = 0
	var is_looted: bool = false

	func setup(p_id: String, p_type: String, p_name: String, p_radius: float = 3.2, p_gold: int = 0, p_potions: int = 0) -> void:
		station_id = p_id
		station_type = p_type
		display_name = p_name
		interact_radius = p_radius
		loot_gold = p_gold
		loot_potions = p_potions
		name = "Station_" + p_id


static func attach_interactive_door(
	building_root: Node3D,
	local_pos: Vector3,
	door_id: String,
	door_label: String,
	brick_style: bool,
	prop_range: float,
	doors_out: Array
) -> InteractiveDoor:
	var door := InteractiveDoor.new()
	door.position = local_pos
	var mesh_path := VIL + ("Door_2_Round.gltf" if brick_style else "Door_1_Flat.gltf")
	door.setup(door_id, door_label, mesh_path, prop_range)
	building_root.add_child(door)
	doors_out.append(door)
	return door


static func attach_station(
	building_root: Node3D,
	local_pos: Vector3,
	station_id: String,
	station_type: String,
	display_name: String,
	stations_out: Array,
	radius: float = 3.2,
	gold: int = 0,
	potions: int = 0
) -> BuildingStation:
	var st := BuildingStation.new()
	st.position = local_pos
	st.setup(station_id, station_type, display_name, radius, gold, potions)
	building_root.add_child(st)
	stations_out.append(st)
	return st


## Builds walkable 2nd-floor deck + interior staircase collider & mesh so 2-story buildings
## (such as Hearthstone Tavern & Inn) are genuinely traversable upstairs without clipping.
static func build_second_story_access(
	root: Node3D,
	body: StaticBody3D,
	w_m: float,
	d_m: float,
	vis_range: float
) -> void:
	var half_w := w_m * 0.5
	var half_d := d_m * 0.5
	# Walkable 2nd-floor deck slabs leaving stairwell opening on the right-back (+X, -Z) corner
	# Main left + front deck
	MedievalBuilder.add_box_collider(body, Vector3(-half_w * 0.28, 2.98, 0.0), Vector3(w_m * 0.68, 0.22, d_m - 0.5))
	# Back-right landing platform at top of stairs
	MedievalBuilder.add_box_collider(body, Vector3(half_w * 0.58, 2.98, -half_d + 1.15), Vector3(w_m * 0.34, 0.22, 2.1))

	# Visual interior stairs rising along the right wall (+X) from front-middle toward back landing
	var stair_x := half_w - 0.95
	MedievalBuilder.spawn_asset(root, VIL + "Stair_Interior_Rails.gltf", Vector3(stair_x, 0.04, 0.35), PI, Vector3(0.95, 1.0, 1.15), vis_range)

	# Smooth walkable ramp collider matching the staircase (slope ~36 deg < 52 deg floor_max_angle)
	var ramp_cs := CollisionShape3D.new()
	var ramp_box := BoxShape3D.new()
	ramp_box.size = Vector3(1.35, 0.22, 4.95)
	ramp_cs.shape = ramp_box
	ramp_cs.position = Vector3(stair_x, 1.52, 0.55)
	ramp_cs.rotation.x = deg_to_rad(36.0)
	body.add_child(ramp_cs)


## Populates a modular building interior with props, light, simple colliders, and interactive stations.
static func furnish_interior(
	root: Node3D,
	body: StaticBody3D,
	preset: String,
	w_m: float,
	d_m: float,
	two_story: bool,
	prop_range: float,
	stations_out: Array
) -> void:
	var half_w := w_m * 0.5
	var half_d := d_m * 0.5

	match preset:
		"tavern_inn":
			# Ground floor: hearth cauldron, dining table + benches, mugs, barrels, warm chandelier
			MedievalBuilder.spawn_asset(root, PROP + "Chandelier.gltf", Vector3(-0.3, 2.65, 0.0), 0.0, Vector3.ONE, prop_range)
			MedievalBuilder.add_warm_lantern_light(root, Vector3(-0.3, 2.35, 0.0), Color(1.0, 0.72, 0.34), 1.6, 11.0)
			MedievalBuilder.spawn_asset(root, PROP + "Table_Large.gltf", Vector3(-1.35, 0.04, 0.45), 0.0, Vector3.ONE, prop_range)
			MedievalBuilder.spawn_asset(root, PROP + "Bench.gltf", Vector3(-1.35, 0.04, 1.55), 0.0, Vector3.ONE, prop_range)
			MedievalBuilder.spawn_asset(root, PROP + "Stool.gltf", Vector3(-1.35, 0.04, -0.65), 0.0, Vector3.ONE, prop_range)
			MedievalBuilder.spawn_asset(root, PROP + "Mug.gltf", Vector3(-1.15, 0.86, 0.35), 0.3, Vector3.ONE, prop_range)
			MedievalBuilder.spawn_asset(root, PROP + "Cauldron.gltf", Vector3(-half_w + 0.95, 0.04, -half_d + 0.95), 0.0, Vector3.ONE, prop_range)
			MedievalBuilder.spawn_asset(root, PROP + "Barrel_Holder.gltf", Vector3(0.15, 0.04, -half_d + 0.85), 0.0, Vector3.ONE, prop_range)
			MedievalBuilder.add_box_collider(body, Vector3(-1.35, 0.45, 0.45), Vector3(1.6, 0.9, 1.0))

			# Ground floor inn counter / rest trigger (accessible immediately inside tavern)
			attach_station(root, Vector3(-0.6, 0.5, -half_d + 1.4), "hearthstone_inn_rest", "inn_rest", "Hearthstone Inn (Rest & Recover)", stations_out, 3.4)

			# Second story bedroom: bed, nightstand, chest, candle, warm bedroom light
			if two_story:
				MedievalBuilder.spawn_asset(root, PROP + "Bed_Twin1.gltf", Vector3(-half_w + 1.35, 3.09, -half_d + 1.55), 0.0, Vector3.ONE, prop_range)
				MedievalBuilder.spawn_asset(root, PROP + "Nightstand_Shelf.gltf", Vector3(-half_w + 1.35, 3.09, 0.25), 0.0, Vector3.ONE, prop_range)
				MedievalBuilder.spawn_asset(root, PROP + "CandleStick.gltf", Vector3(-half_w + 1.35, 3.92, 0.25), 0.0, Vector3.ONE, prop_range)
				MedievalBuilder.spawn_asset(root, PROP + "Chest_Wood.gltf", Vector3(-0.2, 3.09, half_d - 1.05), PI, Vector3.ONE, prop_range)
				MedievalBuilder.add_warm_lantern_light(root, Vector3(-0.6, 5.2, 0.0), Color(1.0, 0.78, 0.44), 1.3, 10.0)
				attach_station(root, Vector3(-half_w + 1.35, 3.6, -half_d + 1.55), "tavern_upstairs_bed", "inn_rest", "Inn Bed (Rest & Save)", stations_out, 3.2)
				attach_station(root, Vector3(-0.2, 3.5, half_d - 1.05), "tavern_upstairs_chest", "loot_chest", "Traveler's Chest", stations_out, 2.8, 35, 1)

		"elder_study":
			MedievalBuilder.add_warm_lantern_light(root, Vector3(0.0, 2.35, 0.0), Color(1.0, 0.80, 0.48), 1.35, 9.0)
			MedievalBuilder.spawn_asset(root, PROP + "Bookcase_2.gltf", Vector3(-half_w + 0.65, 0.04, -half_d + 0.55), 0.0, Vector3.ONE, prop_range)
			MedievalBuilder.spawn_asset(root, PROP + "Bookcase_2.gltf", Vector3(half_w - 0.65, 0.04, -half_d + 0.55), 0.0, Vector3.ONE, prop_range)
			MedievalBuilder.spawn_asset(root, PROP + "Table_Large.gltf", Vector3(0.0, 0.04, -0.35), 0.0, Vector3(0.82, 0.9, 0.82), prop_range)
			MedievalBuilder.spawn_asset(root, PROP + "Scroll_1.gltf", Vector3(-0.15, 0.82, -0.35), 0.3, Vector3.ONE, prop_range)
			MedievalBuilder.spawn_asset(root, PROP + "CandleStick_Triple.gltf", Vector3(0.35, 0.82, -0.45), 0.0, Vector3.ONE, prop_range)
			MedievalBuilder.spawn_asset(root, PROP + "Chair_1.gltf", Vector3(0.0, 0.04, -1.15), 0.0, Vector3.ONE, prop_range)
			attach_station(root, Vector3(0.0, 0.8, -0.35), "elder_lore_tome", "lore_tome", "Chronicles of Eternal Ruin", stations_out, 3.0)

		"merchant_post":
			MedievalBuilder.add_warm_lantern_light(root, Vector3(0.0, 2.35, 0.0), Color(1.0, 0.78, 0.40), 1.4, 10.0)
			MedievalBuilder.spawn_asset(root, PROP + "Cabinet.gltf", Vector3(-half_w + 0.65, 0.04, -half_d + 0.75), 0.0, Vector3.ONE, prop_range)
			MedievalBuilder.spawn_asset(root, PROP + "Shelf_Small_Bottles.gltf", Vector3(half_w - 0.65, 0.04, -half_d + 0.75), 0.0, Vector3.ONE, prop_range)
			MedievalBuilder.spawn_asset(root, PROP + "Workbench_Drawers.gltf", Vector3(0.0, 0.04, -0.55), 0.0, Vector3.ONE, prop_range)
			MedievalBuilder.spawn_asset(root, PROP + "Pouch_Large.gltf", Vector3(0.25, 0.92, -0.55), 0.4, Vector3.ONE, prop_range)
			MedievalBuilder.spawn_asset(root, PROP + "Potion_1.gltf", Vector3(-0.25, 0.92, -0.55), 0.0, Vector3.ONE, prop_range)
			MedievalBuilder.spawn_asset(root, PROP + "Barrel_Apples.gltf", Vector3(-half_w + 0.75, 0.04, 0.95), 0.0, Vector3.ONE, prop_range)
			MedievalBuilder.spawn_asset(root, PROP + "Crate_Wooden.gltf", Vector3(half_w - 0.75, 0.04, 0.95), 0.25, Vector3.ONE, prop_range)
			attach_station(root, Vector3(0.0, 0.8, -0.55), "merchant_counter", "merchant_counter", "Merchant Maren's Counter (Trade)", stations_out, 3.3)

		"villager_cottage":
			MedievalBuilder.add_warm_lantern_light(root, Vector3(0.0, 2.35, 0.0), Color(1.0, 0.76, 0.42), 1.25, 8.5)
			MedievalBuilder.spawn_asset(root, PROP + "Bed_Twin2.gltf", Vector3(-half_w + 0.95, 0.04, -half_d + 1.05), 0.0, Vector3.ONE, prop_range)
			MedievalBuilder.spawn_asset(root, PROP + "Shelf_Simple.gltf", Vector3(half_w - 0.65, 0.04, -half_d + 0.65), 0.0, Vector3.ONE, prop_range)
			MedievalBuilder.spawn_asset(root, PROP + "Pot_1.gltf", Vector3(half_w - 0.75, 0.04, 0.45), 0.0, Vector3.ONE, prop_range)
			MedievalBuilder.spawn_asset(root, PROP + "Chest_Wood.gltf", Vector3(half_w - 0.85, 0.04, -0.25), -PI * 0.5, Vector3.ONE, prop_range)
			attach_station(root, Vector3(half_w - 0.85, 0.5, -0.25), "cottage_supply_chest", "loot_chest", "Villager Supply Chest", stations_out, 2.8, 25, 1)

		"ruined_house":
			MedievalBuilder.spawn_asset(root, PROP + "Chest_Wood.gltf", Vector3(0.0, 0.04, -half_d + 1.05), 0.0, Vector3.ONE, prop_range)
			MedievalBuilder.spawn_asset(root, PROP + "Vase_Rubble_Medium.gltf", Vector3(-half_w + 0.85, 0.04, -0.4), 0.4, Vector3.ONE, prop_range)
			MedievalBuilder.spawn_asset(root, PROP + "Crate_Wooden.gltf", Vector3(half_w - 0.85, 0.04, 0.35), -0.5, Vector3.ONE, prop_range)
			MedievalBuilder.spawn_asset(root, PROP + "Barrel.gltf", Vector3(-half_w + 0.85, 0.04, 0.85), 0.2, Vector3.ONE, prop_range)
			MedievalBuilder.add_warm_lantern_light(root, Vector3(0.0, 1.8, -0.6), Color(0.55, 0.75, 1.0), 1.0, 8.0)
			attach_station(root, Vector3(0.0, 0.5, -half_d + 1.05), "ruined_settlement_chest", "loot_chest", "Ancient Relic Chest", stations_out, 3.0, 85, 2)
