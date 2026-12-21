class_name MedievalBuilder
extends RefCounted

const VIL := "res://assets/medieval/village/"
const PROP := "res://assets/medieval/props/"
const _BS := preload("res://world/building_system.gd")

static var _mesh_cache: Dictionary = {} # path -> Array[Dictionary] {mesh, xform}


static func _get_asset_parts(path: String) -> Array:
	if _mesh_cache.has(path):
		return _mesh_cache[path] as Array
	var parts: Array = []
	if not ResourceLoader.exists(path):
		_mesh_cache[path] = parts
		return parts
	var packed := load(path) as PackedScene
	if packed == null:
		_mesh_cache[path] = parts
		return parts
	var inst := packed.instantiate()
	if inst != null:
		_collect_mesh_parts(inst, Transform3D.IDENTITY, parts)
		inst.free()
	_mesh_cache[path] = parts
	return parts


static func _collect_mesh_parts(node: Node, parent_xf: Transform3D, out: Array) -> void:
	var cur_xf := parent_xf
	if node is Node3D:
		cur_xf = parent_xf * (node as Node3D).transform
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			out.append({"mesh": mi.mesh, "xf": cur_xf})
	for ch in node.get_children():
		_collect_mesh_parts(ch, cur_xf, out)


static func spawn_asset(
	parent: Node3D,
	path: String,
	pos: Vector3,
	rot_y: float = 0.0,
	scale_vec: Vector3 = Vector3.ONE,
	vis_end: float = 120.0
) -> Node3D:
	var parts := _get_asset_parts(path)
	if parts.is_empty():
		return null
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation.y = rot_y
	holder.scale = scale_vec
	parent.add_child(holder)
	for p_v in parts:
		var p: Dictionary = p_v as Dictionary
		var mi := MeshInstance3D.new()
		mi.mesh = p["mesh"] as Mesh
		mi.transform = p["xf"] as Transform3D
		if vis_end > 0.0:
			mi.visibility_range_begin = 0.0
			mi.visibility_range_end = vis_end
			mi.visibility_range_end_margin = minf(16.0, vis_end * 0.2)
			mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		holder.add_child(mi)
	return holder


static func add_box_collider(body: StaticBody3D, pos: Vector3, size: Vector3, rot_y: float = 0.0) -> void:
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = size
	cs.shape = bx
	cs.position = pos
	cs.rotation.y = rot_y
	body.add_child(cs)


static func add_warm_lantern_light(parent: Node3D, pos: Vector3, col: Color = Color(1.0, 0.70, 0.34), energy: float = 1.35, rng: float = 11.0) -> void:
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = energy
	l.omni_range = rng
	l.shadow_enabled = false
	l.light_bake_mode = Light3D.BAKE_DISABLED
	l.distance_fade_enabled = true
	l.distance_fade_begin = 26.0
	l.distance_fade_length = 10.0
	l.position = pos
	parent.add_child(l)


static func build_cottage(
	parent: Node3D,
	origin: Vector3,
	yaw: float,
	w_tiles: int = 2,
	d_tiles: int = 2,
	two_story: bool = false,
	brick_ground: bool = false,
	vis_range: float = 130.0,
	prop_range: float = 75.0,
	interior_preset: String = "",
	door_id: String = "",
	door_label: String = "House Door",
	doors_out: Array = [],
	stations_out: Array = []
) -> Node3D:
	var root := Node3D.new()
	root.position = origin
	root.rotation.y = yaw
	root.set_meta("building_role", "enterable" if interior_preset != "" else "decorative")
	parent.add_child(root)

	var body := StaticBody3D.new()
	body.collision_layer = 8
	body.collision_mask = 0
	root.add_child(body)

	var w_m := float(w_tiles) * 2.0
	var d_m := float(d_tiles) * 2.0
	var half_w := w_m * 0.5
	var half_d := d_m * 0.5
	var floor_asset := VIL + ("Floor_UnevenBrick.gltf" if brick_ground else "Floor_Brick.gltf")
	var wall_plain := VIL + ("Wall_UnevenBrick_Straight.gltf" if brick_ground else "Wall_Plaster_Straight.gltf")
	var wall_door := VIL + ("Wall_UnevenBrick_Door_Round.gltf" if brick_ground else "Wall_Plaster_Door_Flat.gltf")
	var wall_win := VIL + ("Wall_UnevenBrick_Window_Wide_Round.gltf" if brick_ground else "Wall_Plaster_Window_Wide_Flat.gltf")
	var corner_asset := VIL + ("Corner_Exterior_Brick.gltf" if brick_ground else "Corner_Exterior_Wood.gltf")

	# Foundation floor + single box floor collider
	for iz in d_tiles:
		for ix in w_tiles:
			var fx := -half_w + 1.0 + float(ix) * 2.0
			var fz := -half_d + 1.0 + float(iz) * 2.0
			spawn_asset(root, floor_asset, Vector3(fx, 0.04, fz), 0.0, Vector3.ONE, vis_range)
	add_box_collider(body, Vector3(0.0, -0.15, 0.0), Vector3(w_m + 0.4, 0.4, d_m + 0.4))

	# Ground-story perimeter walls (front +Z has door at center)
	var door_ix := w_tiles / 2
	for ix in w_tiles:
		var wx := -half_w + 1.0 + float(ix) * 2.0
		var front_w := wall_door if ix == door_ix else wall_win
		spawn_asset(root, front_w, Vector3(wx, 0.0, half_d), 0.0, Vector3.ONE, vis_range)
		spawn_asset(root, wall_plain, Vector3(wx, 0.0, -half_d), PI, Vector3.ONE, vis_range)
	for iz in d_tiles:
		var wz := -half_d + 1.0 + float(iz) * 2.0
		var side_w := wall_win if (iz == d_tiles / 2) else wall_plain
		spawn_asset(root, side_w, Vector3(-half_w, 0.0, wz), -PI * 0.5, Vector3.ONE, vis_range)
		spawn_asset(root, side_w, Vector3(half_w, 0.0, wz), PI * 0.5, Vector3.ONE, vis_range)

	# Corner posts
	for sx in [-half_w, half_w]:
		for sz in [-half_d, half_d]:
			spawn_asset(root, corner_asset, Vector3(sx, 0.0, sz), 0.0, Vector3.ONE, vis_range)

	# Wall colliders (front split around door so player can walk inside!)
	var wall_h := 6.0 if two_story else 3.1
	add_box_collider(body, Vector3(0.0, wall_h * 0.5, -half_d), Vector3(w_m, wall_h, 0.45))
	add_box_collider(body, Vector3(-half_w, wall_h * 0.5, 0.0), Vector3(0.45, wall_h, d_m))
	add_box_collider(body, Vector3(half_w, wall_h * 0.5, 0.0), Vector3(0.45, wall_h, d_m))
	# Front side segments leaving 1.7m doorway open at door_ix
	var door_cx := -half_w + 1.0 + float(door_ix) * 2.0
	var left_w := (door_cx - 0.85) - (-half_w)
	if left_w > 0.25:
		add_box_collider(body, Vector3(-half_w + left_w * 0.5, wall_h * 0.5, half_d), Vector3(left_w, wall_h, 0.45))
	var right_w := half_w - (door_cx + 0.85)
	if right_w > 0.25:
		add_box_collider(body, Vector3(half_w - right_w * 0.5, wall_h * 0.5, half_d), Vector3(right_w, wall_h, 0.45))

	# Interactive swinging door in the doorway
	if door_id != "":
		_BS.attach_interactive_door(root, Vector3(door_cx, 0.0, half_d), door_id, door_label, brick_ground, prop_range, doors_out)

	# Second story if tavern/inn (skip stairwell opening on right-middle tiles so player walks upstairs cleanly)
	if two_story:
		for iz in d_tiles:
			for ix in w_tiles:
				if ix == w_tiles - 1 and iz >= 1 and iz <= d_tiles - 2:
					continue
				var fx := -half_w + 1.0 + float(ix) * 2.0
				var fz := -half_d + 1.0 + float(iz) * 2.0
				spawn_asset(root, VIL + "Floor_WoodDark.gltf", Vector3(fx, 3.05, fz), 0.0, Vector3.ONE, vis_range)
		_BS.build_second_story_access(root, body, w_m, d_m, vis_range)
		for ix in w_tiles:
			var wx := -half_w + 1.0 + float(ix) * 2.0
			spawn_asset(root, VIL + "Wall_Plaster_Window_Wide_Flat.gltf", Vector3(wx, 3.05, half_d), 0.0, Vector3.ONE, vis_range)
			spawn_asset(root, VIL + "Wall_Plaster_WoodGrid.gltf", Vector3(wx, 3.05, -half_d), PI, Vector3.ONE, vis_range)
		for iz in d_tiles:
			var wz := -half_d + 1.0 + float(iz) * 2.0
			spawn_asset(root, VIL + "Wall_Plaster_Window_Wide_Flat.gltf", Vector3(-half_w, 3.05, wz), -PI * 0.5, Vector3.ONE, vis_range)
			spawn_asset(root, VIL + "Wall_Plaster_Window_Wide_Flat.gltf", Vector3(half_w, 3.05, wz), PI * 0.5, Vector3.ONE, vis_range)
		for sx in [-half_w, half_w]:
			for sz in [-half_d, half_d]:
				spawn_asset(root, VIL + "Corner_Exterior_Wood.gltf", Vector3(sx, 3.05, sz), 0.0, Vector3.ONE, vis_range)

	# Roof selection matching tile dimensions
	var roof_y := 6.15 if two_story else 3.10
	var roof_path := VIL + "Roof_RoundTiles_4x4.gltf"
	var roof_rot := 0.0
	if w_tiles == 2 and d_tiles == 3:
		roof_path = VIL + "Roof_RoundTiles_4x6.gltf"
	elif w_tiles == 3 and d_tiles == 3:
		roof_path = VIL + "Roof_RoundTiles_6x6.gltf"
	elif w_tiles == 3 and d_tiles == 4:
		roof_path = VIL + "Roof_RoundTiles_6x8.gltf"
	elif w_tiles == 4 and d_tiles == 3:
		roof_path = VIL + "Roof_RoundTiles_6x8.gltf"
		roof_rot = PI * 0.5
	spawn_asset(root, roof_path, Vector3(0.0, roof_y, 0.0), roof_rot, Vector3.ONE, vis_range)
	spawn_asset(root, VIL + "Prop_Chimney.gltf", Vector3(-half_w + 0.9, roof_y + 1.4, -half_d + 0.9), 0.0, Vector3.ONE, vis_range)

	# Interior furnishings & interactive stations
	if interior_preset != "":
		_BS.furnish_interior(root, body, interior_preset, w_m, d_m, two_story, prop_range, stations_out)

	# Porch lantern + barrel props outside doorway
	spawn_asset(root, PROP + "Lantern_Wall.gltf", Vector3(door_cx + 1.05, 1.9, half_d + 0.12), 0.0, Vector3.ONE, prop_range)
	spawn_asset(root, PROP + "Barrel.gltf", Vector3(-half_w + 0.65, 0.0, half_d + 0.65), 0.2, Vector3.ONE, prop_range)
	spawn_asset(root, PROP + "Crate_Wooden.gltf", Vector3(half_w - 0.65, 0.0, half_d + 0.65), -0.3, Vector3.ONE, prop_range)
	return root


static func build_smithy(parent: Node3D, origin: Vector3, yaw: float, vis_range: float = 120.0, prop_range: float = 75.0, stations_out: Array = []) -> Node3D:
	var root := Node3D.new()
	root.position = origin
	root.rotation.y = yaw
	root.set_meta("building_role", "enterable")
	parent.add_child(root)

	var body := StaticBody3D.new()
	body.collision_layer = 8
	body.collision_mask = 0
	root.add_child(body)

	# Stone floor 6x4m
	for iz in 2:
		for ix in 3:
			spawn_asset(root, VIL + "Floor_Brick.gltf", Vector3(-2.0 + float(ix) * 2.0, 0.04, -1.0 + float(iz) * 2.0), 0.0, Vector3.ONE, vis_range)
	add_box_collider(body, Vector3(0.0, -0.15, 0.0), Vector3(6.2, 0.4, 4.2))

	# Back & side stone walls + chimney + wooden overhang roof
	for ix in 3:
		var wx := -2.0 + float(ix) * 2.0
		spawn_asset(root, VIL + "Wall_UnevenBrick_Straight.gltf", Vector3(wx, 0.0, -2.0), PI, Vector3.ONE, vis_range)
		spawn_asset(root, VIL + "Roof_Wooden_2x1.gltf", Vector3(wx, 3.05, -0.2), 0.0, Vector3(1.0, 1.0, 2.2), vis_range)
	add_box_collider(body, Vector3(0.0, 1.6, -2.0), Vector3(6.0, 3.2, 0.45))
	spawn_asset(root, VIL + "Prop_Chimney.gltf", Vector3(0.0, 3.1, -1.6), 0.0, Vector3.ONE, vis_range)

	# Blacksmith props (Anvil, Log, Whetstone, WeaponStand, Workbench, Barrels, Torch)
	spawn_asset(root, PROP + "Anvil_Log.gltf", Vector3(0.2, 0.04, 0.4), 0.2, Vector3.ONE, prop_range)
	spawn_asset(root, PROP + "Anvil.gltf", Vector3(0.2, 0.60, 0.4), 0.2, Vector3.ONE, prop_range)
	spawn_asset(root, PROP + "Whetstone.gltf", Vector3(-1.8, 0.04, 0.5), 0.5, Vector3.ONE, prop_range)
	spawn_asset(root, PROP + "WeaponStand.gltf", Vector3(1.85, 0.04, -0.8), -0.35, Vector3.ONE, prop_range)
	spawn_asset(root, PROP + "Workbench.gltf", Vector3(-1.6, 0.04, -1.1), 0.0, Vector3.ONE, prop_range)
	spawn_asset(root, PROP + "Barrel.gltf", Vector3(2.3, 0.04, 0.8), 0.0, Vector3.ONE, prop_range)
	spawn_asset(root, PROP + "Torch_Metal.gltf", Vector3(0.0, 1.9, -1.78), 0.0, Vector3.ONE, prop_range)
	add_box_collider(body, Vector3(0.2, 0.5, 0.4), Vector3(1.1, 1.0, 0.8))
	add_warm_lantern_light(root, Vector3(0.0, 2.2, -0.5), Color(1.0, 0.54, 0.18), 1.8, 13.0)
	_BS.attach_station(root, Vector3(0.2, 0.65, 0.4), "smithy_anvil", "forge_anvil", "Blacksmith's Forge Anvil", stations_out, 3.2)
	return root


static func build_gatehouse(parent: Node3D, origin: Vector3, yaw: float, vis_range: float = 130.0, prop_range: float = 75.0) -> Node3D:
	var root := Node3D.new()
	root.position = origin
	root.rotation.y = yaw
	parent.add_child(root)

	var body := StaticBody3D.new()
	body.collision_layer = 8
	body.collision_mask = 0
	root.add_child(body)

	# Flanking stone pillars + archways + banners + lanterns (leaves 3.4m wide central roadway open)
	for sx in [-2.8, 2.8]:
		spawn_asset(root, VIL + "Wall_UnevenBrick_Straight.gltf", Vector3(sx, 0.0, 0.0), 0.0, Vector3(0.95, 1.35, 1.4), vis_range)
		spawn_asset(root, VIL + "Roof_Tower_RoundTiles.gltf", Vector3(sx, 4.1, 0.0), 0.0, Vector3(0.55, 0.55, 0.55), vis_range)
		spawn_asset(root, PROP + "Lantern_Wall.gltf", Vector3(sx * 0.68, 2.4, 0.35), 0.0, Vector3.ONE, prop_range)
		add_box_collider(body, Vector3(sx, 2.1, 0.0), Vector3(1.9, 4.2, 1.4))
	# Overhead archway lintel
	spawn_asset(root, VIL + "Wall_Arch.gltf", Vector3(0.0, 1.35, 0.0), 0.0, Vector3(1.9, 1.3, 2.0), vis_range)
	spawn_asset(root, PROP + "Banner_1.gltf", Vector3(-2.8, 2.9, 0.42), 0.0, Vector3.ONE, prop_range)
	spawn_asset(root, PROP + "Banner_2.gltf", Vector3(2.0, 2.9, 0.42), 0.0, Vector3.ONE, prop_range)
	return root


static func build_watchtower(parent: Node3D, origin: Vector3, yaw: float, vis_range: float = 155.0, prop_range: float = 80.0) -> Node3D:
	var root := Node3D.new()
	root.position = origin
	root.rotation.y = yaw
	parent.add_child(root)

	var body := StaticBody3D.new()
	body.collision_layer = 8
	body.collision_mask = 0
	root.add_child(body)

	# 4m x 4m 2-level stone watchtower + conical tiled tower roof
	for iz in 2:
		for ix in 2:
			spawn_asset(root, VIL + "Floor_UnevenBrick.gltf", Vector3(-1.0 + float(ix) * 2.0, 0.05, -1.0 + float(iz) * 2.0), 0.0, Vector3.ONE, vis_range)
	for lvl in 2:
		var ly := float(lvl) * 3.05
		for ix in 2:
			var wx := -1.0 + float(ix) * 2.0
			var front := (VIL + "Wall_UnevenBrick_Door_Round.gltf") if (lvl == 0 and ix == 0) else (VIL + "Wall_UnevenBrick_Window_Thin_Round.gltf")
			spawn_asset(root, front, Vector3(wx, ly, 2.0), 0.0, Vector3.ONE, vis_range)
			spawn_asset(root, VIL + "Wall_UnevenBrick_Straight.gltf", Vector3(wx, ly, -2.0), PI, Vector3.ONE, vis_range)
		for iz in 2:
			var wz := -1.0 + float(iz) * 2.0
			spawn_asset(root, VIL + "Wall_UnevenBrick_Window_Thin_Round.gltf", Vector3(-2.0, ly, wz), -PI * 0.5, Vector3.ONE, vis_range)
			spawn_asset(root, VIL + "Wall_UnevenBrick_Window_Thin_Round.gltf", Vector3(2.0, ly, wz), PI * 0.5, Vector3.ONE, vis_range)
		for sx in [-2.0, 2.0]:
			for sz in [-2.0, 2.0]:
				spawn_asset(root, VIL + "Corner_Exterior_Brick.gltf", Vector3(sx, ly, sz), 0.0, Vector3.ONE, vis_range)

	spawn_asset(root, VIL + "Roof_Tower_RoundTiles.gltf", Vector3(0.0, 6.1, 0.0), 0.0, Vector3.ONE, vis_range)
	spawn_asset(root, PROP + "Banner_2.gltf", Vector3(-1.4, 4.6, 2.2), 0.0, Vector3.ONE, prop_range)
	spawn_asset(root, PROP + "Torch_Metal.gltf", Vector3(1.2, 2.2, 2.18), 0.0, Vector3.ONE, prop_range)
	add_box_collider(body, Vector3(0.0, 3.0, -0.35), Vector3(4.2, 6.2, 3.5))
	add_warm_lantern_light(root, Vector3(1.2, 2.6, 2.8), Color(1.0, 0.64, 0.28), 1.4, 14.0)
	return root


static func build_castle_keep(parent: Node3D, origin: Vector3, yaw: float, vis_range: float = 165.0, prop_range: float = 85.0) -> Node3D:
	var root := Node3D.new()
	root.position = origin
	root.rotation.y = yaw
	parent.add_child(root)

	var body := StaticBody3D.new()
	body.collision_layer = 8
	body.collision_mask = 0
	root.add_child(body)

	# 10m x 10m open medieval castle courtyard with 4 corner towers, stone curtain walls, grand south gate & banners
	for iz in 5:
		for ix in 5:
			spawn_asset(root, VIL + "Floor_UnevenBrick.gltf", Vector3(-4.0 + float(ix) * 2.0, 0.05, -4.0 + float(iz) * 2.0), 0.0, Vector3.ONE, vis_range)
	add_box_collider(body, Vector3(0.0, -0.15, 0.0), Vector3(10.6, 0.4, 10.6))

	# 4 Corner Watchtowers
	for sx in [-5.4, 5.4]:
		for sz in [-5.4, 5.4]:
			spawn_asset(root, VIL + "Wall_UnevenBrick_Straight.gltf", Vector3(sx, 0.0, sz), 0.0, Vector3(1.3, 1.85, 4.8), vis_range)
			spawn_asset(root, VIL + "Roof_Tower_RoundTiles.gltf", Vector3(sx, 5.7, sz), 0.0, Vector3(0.66, 0.66, 0.66), vis_range)
			add_box_collider(body, Vector3(sx, 3.0, sz), Vector3(2.8, 6.0, 2.8))

	# Curtain walls (north solid, east/west windowed, south open archway gate)
	for ix in range(-1, 2):
		var wx := float(ix) * 2.0
		spawn_asset(root, VIL + "Wall_UnevenBrick_Straight.gltf", Vector3(wx, 0.0, -5.2), PI, Vector3(1.0, 1.45, 1.2), vis_range)
		if ix != 0:
			spawn_asset(root, VIL + "Wall_UnevenBrick_Straight.gltf", Vector3(wx, 0.0, 5.2), 0.0, Vector3(1.0, 1.45, 1.2), vis_range)
		else:
			spawn_asset(root, VIL + "Wall_Arch.gltf", Vector3(0.0, 1.4, 5.2), 0.0, Vector3(1.5, 1.35, 2.0), vis_range)
	for iz in range(-1, 2):
		var wz := float(iz) * 2.0
		spawn_asset(root, VIL + "Wall_UnevenBrick_Window_Wide_Round.gltf", Vector3(-5.2, 0.0, wz), -PI * 0.5, Vector3(1.0, 1.45, 1.2), vis_range)
		spawn_asset(root, VIL + "Wall_UnevenBrick_Window_Wide_Round.gltf", Vector3(5.2, 0.0, wz), PI * 0.5, Vector3(1.0, 1.45, 1.2), vis_range)

	add_box_collider(body, Vector3(0.0, 2.2, -5.2), Vector3(8.5, 4.5, 0.65))
	add_box_collider(body, Vector3(-5.2, 2.2, 0.0), Vector3(0.65, 4.5, 8.5))
	add_box_collider(body, Vector3(5.2, 2.2, 0.0), Vector3(0.65, 4.5, 8.5))
	add_box_collider(body, Vector3(-2.6, 2.2, 5.2), Vector3(3.2, 4.5, 0.65))
	add_box_collider(body, Vector3(2.6, 2.2, 5.2), Vector3(3.2, 4.5, 0.65))

	spawn_asset(root, PROP + "Banner_2.gltf", Vector3(-2.4, 3.3, 5.45), 0.0, Vector3.ONE, prop_range)
	spawn_asset(root, PROP + "Banner_2.gltf", Vector3(1.6, 3.3, 5.45), 0.0, Vector3.ONE, prop_range)
	spawn_asset(root, PROP + "Torch_Metal.gltf", Vector3(-1.5, 2.0, 5.42), 0.0, Vector3.ONE, prop_range)
	spawn_asset(root, PROP + "Torch_Metal.gltf", Vector3(1.5, 2.0, 5.42), 0.0, Vector3.ONE, prop_range)
	add_warm_lantern_light(root, Vector3(0.0, 3.4, 0.0), Color(0.74, 0.42, 0.96), 1.6, 18.0)
	return root


static func build_stone_bridge(parent: Node3D, origin: Vector3, yaw: float, length_m: float = 14.0, vis_range: float = 135.0, prop_range: float = 75.0) -> Node3D:
	var root := Node3D.new()
	root.position = origin
	root.rotation.y = yaw
	parent.add_child(root)

	var body := StaticBody3D.new()
	body.collision_layer = 4 | 8
	body.collision_mask = 0
	root.add_child(body)

	var segs := maxi(4, int(round(length_m / 2.0)))
	var half_l := float(segs)
	for i in segs:
		var lz := -half_l + 1.0 + float(i) * 2.0
		var arch_lift := sin(float(i + 0.5) / float(segs) * PI) * 0.55
		for sx in [-1.0, 1.0]:
			spawn_asset(root, VIL + "Floor_UnevenBrick.gltf", Vector3(sx, arch_lift, lz), 0.0, Vector3.ONE, vis_range)
		spawn_asset(root, VIL + "Prop_ExteriorBorder_Straight1.gltf", Vector3(-2.05, arch_lift + 0.1, lz), PI * 0.5, Vector3.ONE, prop_range)
		spawn_asset(root, VIL + "Prop_ExteriorBorder_Straight1.gltf", Vector3(2.05, arch_lift + 0.1, lz), -PI * 0.5, Vector3.ONE, prop_range)
		if i == 0 or i == segs - 1:
			spawn_asset(root, VIL + "Stairs_Exterior_Straight.gltf", Vector3(-1.0, -0.45, lz + (-1.6 if i == 0 else 1.6)), PI if i == 0 else 0.0, Vector3.ONE, vis_range)
			spawn_asset(root, VIL + "Stairs_Exterior_Straight.gltf", Vector3(1.0, -0.45, lz + (-1.6 if i == 0 else 1.6)), PI if i == 0 else 0.0, Vector3.ONE, vis_range)
			spawn_asset(root, PROP + "Lantern_Wall.gltf", Vector3(-1.95, 0.55, lz), 0.0, Vector3.ONE, prop_range)

	# Bridge deck & parapet colliders
	add_box_collider(body, Vector3(0.0, 0.25, 0.0), Vector3(4.2, 0.55, float(segs) * 2.0 + 3.2))
	add_box_collider(body, Vector3(-2.15, 0.9, 0.0), Vector3(0.35, 1.1, float(segs) * 2.0))
	add_box_collider(body, Vector3(2.15, 0.9, 0.0), Vector3(0.35, 1.1, float(segs) * 2.0))
	return root


static func build_ancient_ruins_landmark(parent: Node3D, origin: Vector3, yaw: float, vis_range: float = 140.0, prop_range: float = 75.0) -> Node3D:
	var root := Node3D.new()
	root.position = origin
	root.rotation.y = yaw
	parent.add_child(root)

	var body := StaticBody3D.new()
	body.collision_layer = 8
	body.collision_mask = 0
	root.add_child(body)

	# Broken medieval stone courtyard with mossy tiles, arches, vines, and rubble
	for iz in range(-1, 2):
		for ix in range(-1, 2):
			if (ix + iz) % 2 == 0 or (ix == 0 and iz == 0):
				spawn_asset(root, VIL + "Floor_UnevenBrick.gltf", Vector3(float(ix) * 2.0, 0.04, float(iz) * 2.0), 0.0, Vector3.ONE, vis_range)
	spawn_asset(root, VIL + "Wall_UnevenBrick_Straight.gltf", Vector3(-2.0, 0.0, -3.5), PI, Vector3.ONE, vis_range)
	spawn_asset(root, VIL + "Wall_Arch.gltf", Vector3(0.0, 0.0, -3.5), PI, Vector3(1.2, 1.1, 1.5), vis_range)
	spawn_asset(root, VIL + "Wall_UnevenBrick_Window_Thin_Round.gltf", Vector3(2.5, 0.0, -3.2), PI + 0.35, Vector3.ONE, vis_range)
	spawn_asset(root, VIL + "Wall_UnevenBrick_Straight.gltf", Vector3(-3.6, 0.0, 0.5), -PI * 0.5, Vector3(1.0, 0.78, 1.0), vis_range)
	spawn_asset(root, VIL + "Prop_Vine1.gltf", Vector3(-2.0, 1.2, -3.3), 0.0, Vector3.ONE, prop_range)
	spawn_asset(root, VIL + "Prop_Brick1.gltf", Vector3(2.8, 0.04, 1.6), 0.7, Vector3.ONE, prop_range)
	spawn_asset(root, VIL + "Prop_Brick2.gltf", Vector3(-2.6, 0.04, 2.4), -0.4, Vector3.ONE, prop_range)
	spawn_asset(root, PROP + "Vase_Rubble_Medium.gltf", Vector3(1.4, 0.04, -2.5), 0.2, Vector3.ONE, prop_range)
	spawn_asset(root, PROP + "Torch_Metal.gltf", Vector3(-1.4, 1.8, -3.3), 0.0, Vector3.ONE, prop_range)
	add_box_collider(body, Vector3(-2.0, 1.5, -3.5), Vector3(2.1, 3.0, 0.5))
	add_box_collider(body, Vector3(2.5, 1.5, -3.2), Vector3(2.1, 3.0, 0.5), 0.35)
	add_box_collider(body, Vector3(-3.6, 1.2, 0.5), Vector3(0.5, 2.4, 2.1))
	add_warm_lantern_light(root, Vector3(0.0, 2.2, -1.8), Color(0.36, 0.84, 1.0), 1.35, 13.0)
	return root


static func build_camp_landmark(
	parent: Node3D,
	origin: Vector3,
	yaw: float,
	station_id: String,
	chest_label: String,
	gold: int,
	potions: int,
	prop_range: float,
	stations_out: Array
) -> Node3D:
	var root := Node3D.new()
	root.position = origin
	root.rotation.y = yaw
	root.set_meta("building_role", "enterable")
	parent.add_child(root)

	spawn_asset(root, PROP + "Cauldron.gltf", Vector3(0.0, 0.0, 0.0), 0.0, Vector3.ONE, prop_range)
	spawn_asset(root, PROP + "Bench.gltf", Vector3(-1.4, 0.0, 0.4), 0.5, Vector3.ONE, prop_range)
	spawn_asset(root, PROP + "Crate_Wooden.gltf", Vector3(1.4, 0.0, -0.5), -0.3, Vector3.ONE, prop_range)
	spawn_asset(root, PROP + "Barrel.gltf", Vector3(1.5, 0.0, 0.6), 0.2, Vector3.ONE, prop_range)
	spawn_asset(root, PROP + "Chest_Wood.gltf", Vector3(0.0, 0.0, -1.55), 0.0, Vector3.ONE, prop_range)
	spawn_asset(root, PROP + "Banner_1.gltf", Vector3(-1.6, 0.0, -1.4), 0.4, Vector3.ONE, prop_range)
	add_warm_lantern_light(root, Vector3(0.0, 1.4, 0.0), Color(1.0, 0.58, 0.20), 1.5, 11.0)
	_BS.attach_station(root, Vector3(0.0, 0.5, -1.55), station_id, "loot_chest", chest_label, stations_out, 3.0, gold, potions)
	return root


static func build_sanctuary_village(parent: Node3D, world_ref: Node, perf: PerformanceManager) -> Dictionary:
	var vis_r := perf.get_float("tree_visibility_range", 130.0) if perf != null else 130.0
	var prop_r := perf.get_float("prop_visibility_range", 75.0) if perf != null else 75.0
	var h := func(x: float, z: float) -> float:
		return maxf(float(world_ref.sample_ground_height(x, z)), float(world_ref.get_sea_level()) + 0.5)

	var doors: Array = []
	var stations: Array = []
	var footprints: Array = []
	var enterable_names: Array[String] = []
	var decorative_names: Array[String] = []

	# === A. SANCTUARY VILLAGE (Safe Hub — Enterable Functional Buildings) ===

	# 1. Hearthstone Tavern & Inn (2-story enterable with door, interior stairs, downstairs hearth, upstairs bed & chest)
	build_cottage(
		parent, Vector3(5.0, h.call(5.0, 11.5), 11.5), deg_to_rad(28.0), 3, 4, true, true, vis_r, prop_r,
		"tavern_inn", "tavern_door", "Hearthstone Tavern Door", doors, stations
	)
	footprints.append({"pos": Vector2(5.0, 11.5), "radius": 5.2})
	enterable_names.append("Hearthstone Tavern & Inn (2F + Stairs + Inn Rest + Chest)")
	spawn_asset(parent, PROP + "Table_Large.gltf", Vector3(8.5, h.call(8.5, 17.0), 17.0), 0.4, Vector3.ONE, prop_r)
	spawn_asset(parent, PROP + "Bench.gltf", Vector3(8.5, h.call(8.5, 18.2), 18.2), 0.4, Vector3.ONE, prop_r)
	spawn_asset(parent, PROP + "Barrel_Apples.gltf", Vector3(10.5, h.call(10.5, 16.0), 16.0), 0.1, Vector3.ONE, prop_r)

	# 2. Elder Rowan's Study Cottage (Enterable with door, bookshelves, study desk & interactive Lore Tome)
	build_cottage(
		parent, Vector3(16.0, h.call(16.0, 6.2), 6.2), 0.0, 2, 2, false, false, vis_r, prop_r,
		"elder_study", "elder_study_door", "Elder Rowan's Study Door", doors, stations
	)
	footprints.append({"pos": Vector2(16.0, 6.2), "radius": 3.4})
	enterable_names.append("Elder Rowan's Study (Door + Bookshelves + Lore Tome)")
	spawn_asset(parent, PROP + "BookStand.gltf", Vector3(14.3, h.call(14.3, 10.6), 10.6), 0.2, Vector3.ONE, prop_r)

	# 3. Blacksmith Garrick's Smithy (Open-front enterable forge with interactive Forge Anvil)
	build_smithy(parent, Vector3(26.5, h.call(26.5, 12.0), 12.0), deg_to_rad(-42.0), vis_r, prop_r, stations)
	footprints.append({"pos": Vector2(26.5, 12.0), "radius": 4.2})
	enterable_names.append("Blacksmith Garrick's Smithy (Open Forge + Interactive Anvil)")

	# 4. Merchant Maren's Trading Post & Market Barn (Enterable with door, shelves, supplies & Trade Counter)
	build_cottage(
		parent, Vector3(27.5, h.call(27.5, 22.0), 22.0), deg_to_rad(-115.0), 2, 3, false, true, vis_r, prop_r,
		"merchant_post", "merchant_door", "Trading Post Door", doors, stations
	)
	footprints.append({"pos": Vector2(27.5, 22.0), "radius": 4.2})
	enterable_names.append("Merchant Maren's Trading Post (Door + Trade Counter)")
	spawn_asset(parent, VIL + "Prop_Wagon.gltf", Vector3(22.5, h.call(22.5, 24.5), 24.5), deg_to_rad(32.0), Vector3.ONE, prop_r)
	spawn_asset(parent, PROP + "Stall_Empty.gltf", Vector3(19.5, h.call(19.5, 22.0), 22.0), deg_to_rad(-165.0), Vector3.ONE, prop_r)
	spawn_asset(parent, PROP + "FarmCrate_Apple.gltf", Vector3(20.6, h.call(20.6, 22.2), 22.2), 0.2, Vector3.ONE, prop_r)

	# 5. Villager Timber Cottage (Enterable with door, bed, interior props & Supply Chest)
	build_cottage(
		parent, Vector3(6.0, h.call(6.0, 24.5), 24.5), deg_to_rad(132.0), 2, 2, false, false, vis_r, prop_r,
		"villager_cottage", "villager_cottage_door", "Villager Cottage Door", doors, stations
	)
	footprints.append({"pos": Vector2(6.0, 24.5), "radius": 3.4})
	enterable_names.append("Villager Timber Cottage (Door + Interior + Supply Chest)")

	# 6. North & South Village Gatehouses + Perimeter Wooden Fences (Explicitly Decorative Archways)
	var g_north := build_gatehouse(parent, Vector3(16.0, h.call(16.0, -3.5), -3.5), 0.0, vis_r, prop_r)
	g_north.set_meta("building_role", "decorative")
	var g_south := build_gatehouse(parent, Vector3(16.0, h.call(16.0, 32.5), 32.5), PI, vis_r, prop_r)
	g_south.set_meta("building_role", "decorative")
	decorative_names.append("North & South Sanctuary Gatehouses (Open Stone Archways)")
	for fz in [-3.5, 32.5]:
		for fx in [8.5, 10.6, 21.4, 23.5]:
			spawn_asset(parent, VIL + "Prop_WoodenFence_Single.gltf", Vector3(fx, h.call(fx, fz), fz), 0.0, Vector3.ONE, prop_r)

	# === B. CRAGPEAK HIGHLANDS LANDMARKS ===
	build_camp_landmark(
		parent, Vector3(76.0, h.call(76.0, 56.0), 56.0), deg_to_rad(-135.0),
		"cragpeak_summit_chest", "Cragpeak Summit Relic Chest", 120, 2, prop_r, stations
	)
	footprints.append({"pos": Vector2(76.0, 56.0), "radius": 3.5})
	enterable_names.append("Cragpeak Summit Camp & Relic Chest (76, 56)")

	# === C. ANCIENT FOREST LANDMARKS ===
	build_camp_landmark(
		parent, Vector3(-34.0, h.call(-34.0, 6.0), 6.0), deg_to_rad(45.0),
		"forest_hunter_chest", "Ancient Forest Ranger Cache", 65, 2, prop_r, stations
	)
	footprints.append({"pos": Vector2(-34.0, 6.0), "radius": 3.5})
	enterable_names.append("Ancient Forest Ranger Camp & Cache (-34, 6)")

	# === D. RUINED SETTLEMENT LANDMARKS ===
	# Enterable Abandoned Stone House with Door + Relic Chest inside Ruined Settlement
	build_cottage(
		parent, Vector3(36.0, h.call(36.0, -32.0), -32.0), deg_to_rad(25.0), 2, 2, false, true, vis_r, prop_r,
		"ruined_house", "ruined_house_door", "Abandoned House Door", doors, stations
	)
	footprints.append({"pos": Vector2(36.0, -32.0), "radius": 3.8})
	enterable_names.append("Ruined Settlement Abandoned House (36, -32 — Door + Relic Chest)")

	# Regional Open-World Stone Landmarks (Explicitly Decorative Towers / Open Courtyard Arenas)
	var wt_west := build_watchtower(parent, Vector3(-58.0, h.call(-58.0, -14.0), -14.0), deg_to_rad(65.0), vis_r, prop_r)
	wt_west.set_meta("building_role", "decorative")
	footprints.append({"pos": Vector2(-58.0, -14.0), "radius": 3.6})
	var wt_south := build_watchtower(parent, Vector3(12.0, h.call(12.0, 62.0), 62.0), deg_to_rad(180.0), vis_r, prop_r)
	wt_south.set_meta("building_role", "decorative")
	footprints.append({"pos": Vector2(12.0, 62.0), "radius": 3.6})
	var wt_highland := build_watchtower(parent, Vector3(60.0, h.call(60.0, 48.0), 48.0), deg_to_rad(-45.0), vis_r, prop_r)
	wt_highland.set_meta("building_role", "decorative")
	footprints.append({"pos": Vector2(60.0, 48.0), "radius": 3.6})
	decorative_names.append("West, South & Cragpeak Stone Watchtowers (Sealed Masonry Lookouts)")

	var keep := build_castle_keep(parent, Vector3(-46.0, h.call(-46.0, -44.0), -44.0), deg_to_rad(35.0), vis_r, prop_r)
	keep.set_meta("building_role", "decorative")
	decorative_names.append("Blighted Castle Keep (-46, -44 — Open Boss Courtyard Arena)")
	var crypt := build_ancient_ruins_landmark(parent, Vector3(46.0, h.call(46.0, -24.0), -24.0), deg_to_rad(-25.0), vis_r, prop_r)
	crypt.set_meta("building_role", "decorative")
	decorative_names.append("Ancient Crypt Ruins Arches (46, -24 — Open Boss Arena)")

	var am: Node = (world_ref as Node).get_node_or_null("/root/AudioManager") if (world_ref is Node and (world_ref as Node).is_inside_tree()) else null
	if am != null and am.has_method("register_spatial_loop"):
		am.call("register_spatial_loop", parent, "campfire", Vector3(16.0, h.call(16.0, 14.5) + 0.6, 14.5), -11.5, 18.0)
		am.call("register_spatial_loop", parent, "campfire", Vector3(5.0, h.call(5.0, 11.5) + 0.8, 11.5), -11.0, 18.0)
		am.call("register_spatial_loop", parent, "campfire", Vector3(26.5, h.call(26.5, 12.0) + 0.8, 12.0), -10.0, 18.0)

	# 8. Stone Bridges at road river crossings (check along road segments for water dips)
	var bm := world_ref.biome_manager as BiomeManager
	if bm != null:
		var sea := float(world_ref.get_sea_level())
		var placed_bridges: Array[Vector2] = []
		for seg in BiomeManager.ROAD_SEGMENTS:
			var a: Vector2 = seg[0] as Vector2
			var b: Vector2 = seg[1] as Vector2
			var dir := (b - a).normalized()
			var yaw := atan2(dir.x, dir.y)
			var dist := a.distance_to(b)
			var step_m := 6.0
			var d := 24.0
			while d < dist - 14.0:
				var pt := a + dir * d
				var too_near := false
				for pb in placed_bridges:
					if pb.distance_to(pt) < 22.0:
						too_near = true
						break
				if not too_near and bm.sample_height(pt.x, pt.y) < sea + 0.15:
					build_stone_bridge(parent, Vector3(pt.x, sea + 0.15, pt.y), yaw, 14.0, vis_r, prop_r)
					if am != null and am.has_method("register_spatial_loop"):
						am.call("register_spatial_loop", parent, "water", Vector3(pt.x, sea + 0.35, pt.y), -11.0, 22.0)
					placed_bridges.append(pt)
					d += 20.0
				d += step_m

	return {
		"doors": doors,
		"stations": stations,
		"footprints": footprints,
		"enterable": enterable_names,
		"decorative": decorative_names,
	}
