class_name WorldInteractable
extends Node3D

signal interacted(item: WorldInteractable)

enum Kind { SANCTUARY, FORGE, SHRINE, CHEST, RELIC }

var item_id: String = ""
var kind: Kind = Kind.SHRINE
var title: String = "Ancient Shrine"
var biome_id: String = "sanctuary"
var is_completed: bool = false
var interact_radius: float = 3.6

var _crystal_node: Node3D = null
var _crystal_mat: StandardMaterial3D = null
var _ring_mat: StandardMaterial3D = null
var _ring_mesh: MeshInstance3D = null
var _lid_node: Node3D = null
var _label_3d: Label3D = null
var _anim_t: float = 0.0


func setup(cfg: Dictionary) -> void:
	item_id = String(cfg.get("id", ""))
	title = String(cfg.get("title", "Landmark"))
	biome_id = String(cfg.get("biome", "sanctuary"))
	var k_str: String = String(cfg.get("kind", "shrine"))
	match k_str:
		"sanctuary":
			kind = Kind.SANCTUARY
			interact_radius = 4.6
		"forge":
			kind = Kind.FORGE
			interact_radius = 3.6
		"chest":
			kind = Kind.CHEST
			interact_radius = 3.2
		"relic":
			kind = Kind.RELIC
			interact_radius = 2.8
		_:
			kind = Kind.SHRINE
			interact_radius = 3.8

	var pos: Vector3 = cfg.get("pos", Vector3.ZERO)
	global_position = Vector3(pos.x, 0.0, pos.z)
	is_completed = false
	_anim_t = randf() * TAU
	_build_visuals()


func reset_state() -> void:
	is_completed = false
	_refresh_visual_state()


func can_interact() -> bool:
	if kind == Kind.SANCTUARY:
		return false
	if kind == Kind.FORGE:
		return true
	return not is_completed


func get_prompt_text() -> String:
	match kind:
		Kind.FORGE:
			return "OPEN FORGE"
		Kind.SHRINE:
			return "CLEANSE SHRINE"
		Kind.CHEST:
			return "OPEN CHEST"
		Kind.RELIC:
			return "COLLECT RELIC"
		_:
			return ""


func trigger_interact() -> bool:
	if not can_interact():
		return false
	if kind != Kind.FORGE:
		is_completed = true
		_refresh_visual_state()
	interacted.emit(self)
	return true


func _process(delta: float) -> void:
	_anim_t += delta * 2.4
	if _crystal_node != null and _crystal_node.visible:
		_crystal_node.rotation.y += delta * (1.8 if not is_completed else 0.7)
		var base_y := 2.05 if kind == Kind.SANCTUARY else (1.45 if kind == Kind.FORGE else (1.15 if kind == Kind.RELIC else 1.85))
		_crystal_node.position.y = base_y + sin(_anim_t) * 0.16

	if _ring_mesh != null and _ring_mesh.visible:
		var pulse := 1.0 + sin(_anim_t * 1.4) * 0.05
		_ring_mesh.scale = Vector3(pulse, 1.0, pulse)


func _build_visuals() -> void:
	_ring_mesh = MeshInstance3D.new()
	var torus := TorusMesh.new()
	var r := 3.6 if kind == Kind.SANCTUARY else (2.5 if kind == Kind.SHRINE else (2.1 if kind == Kind.FORGE else (1.3 if kind == Kind.RELIC else 1.55)))
	torus.inner_radius = r - 0.16
	torus.outer_radius = r
	torus.rings = 32
	torus.ring_segments = 8
	_ring_mesh.mesh = torus
	_ring_mesh.position = Vector3(0.0, 0.08, 0.0)
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_mat.emission_enabled = true
	_ring_mat.emission_energy_multiplier = 1.6
	_ring_mesh.material_override = _ring_mat
	add_child(_ring_mesh)

	match kind:
		Kind.SANCTUARY, Kind.SHRINE:
			_build_shrine_architecture()
		Kind.FORGE:
			_build_forge_architecture()
		Kind.CHEST:
			_build_chest_architecture()
		Kind.RELIC:
			_build_relic_architecture()

	_label_3d = Label3D.new()
	_label_3d.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label_3d.font_size = 38
	_label_3d.outline_size = 10
	_label_3d.pixel_size = 0.011
	var ly := 3.35 if (kind == Kind.SANCTUARY or kind == Kind.SHRINE) else (2.6 if kind == Kind.FORGE else 1.95)
	_label_3d.position = Vector3(0.0, ly, 0.0)
	add_child(_label_3d)

	_refresh_visual_state()


func _build_shrine_architecture() -> void:
	var dais := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.45 if kind == Kind.SANCTUARY else 1.2
	cyl.bottom_radius = 1.75 if kind == Kind.SANCTUARY else 1.45
	cyl.height = 0.55
	cyl.radial_segments = 8
	dais.mesh = cyl
	dais.position = Vector3(0.0, 0.275, 0.0)
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.36, 0.39, 0.38)
	smat.roughness = 0.88
	dais.material_override = smat
	add_child(dais)

	var accent_path := "res://assets/nature/Flower_4_Group.gltf" if kind == Kind.SANCTUARY else "res://assets/nature/Mushroom_Common.gltf"
	var accent_sc := load(accent_path) as PackedScene
	if accent_sc != null:
		for i in 4:
			var ang := float(i) * (TAU * 0.25) + 0.4
			var inst := accent_sc.instantiate() as Node3D
			inst.position = Vector3(cos(ang) * 1.95, 0.0, sin(ang) * 1.95)
			inst.rotation.y = ang
			inst.scale = Vector3.ONE * (0.34 if kind == Kind.SANCTUARY else 1.35)
			add_child(inst)

	_crystal_node = Node3D.new()
	_crystal_node.position = Vector3(0.0, 2.0, 0.0)
	add_child(_crystal_node)

	var crystal_mi := MeshInstance3D.new()
	var prism := PrismMesh.new()
	prism.size = Vector3(0.75, 1.35, 0.75) if kind == Kind.SANCTUARY else Vector3(0.65, 1.15, 0.65)
	crystal_mi.mesh = prism
	_crystal_mat = StandardMaterial3D.new()
	_crystal_mat.emission_enabled = true
	_crystal_mat.emission_energy_multiplier = 2.1
	_crystal_mat.roughness = 0.25
	crystal_mi.material_override = _crystal_mat
	_crystal_node.add_child(crystal_mi)


func _build_forge_architecture() -> void:
	# Warm glowing camp brazier / anvil pedestal
	var base := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.95
	bm.bottom_radius = 1.25
	bm.height = 0.75
	bm.radial_segments = 8
	base.mesh = bm
	base.position = Vector3(0.0, 0.375, 0.0)
	var iron_mat := StandardMaterial3D.new()
	iron_mat.albedo_color = Color(0.24, 0.24, 0.28)
	iron_mat.metallic = 0.45
	iron_mat.roughness = 0.60
	base.material_override = iron_mat
	add_child(base)

	_crystal_node = Node3D.new()
	_crystal_node.position = Vector3(0.0, 1.45, 0.0)
	add_child(_crystal_node)

	var flame_mi := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.44
	sph.height = 0.88
	sph.radial_segments = 10
	sph.rings = 6
	flame_mi.mesh = sph
	_crystal_mat = StandardMaterial3D.new()
	_crystal_mat.albedo_color = Color(1.0, 0.56, 0.16)
	_crystal_mat.emission_enabled = true
	_crystal_mat.emission = Color(1.0, 0.46, 0.12)
	_crystal_mat.emission_energy_multiplier = 2.4
	flame_mi.material_override = _crystal_mat
	_crystal_node.add_child(flame_mi)


func _build_chest_architecture() -> void:
	var body_mi := MeshInstance3D.new()
	var bmesh := BoxMesh.new()
	bmesh.size = Vector3(1.15, 0.62, 0.78)
	body_mi.mesh = bmesh
	body_mi.position = Vector3(0.0, 0.31, 0.0)
	var wood_mat := StandardMaterial3D.new()
	wood_mat.albedo_color = Color(0.46, 0.27, 0.14)
	wood_mat.roughness = 0.78
	body_mi.material_override = wood_mat
	add_child(body_mi)

	var band_mi := MeshInstance3D.new()
	var band := BoxMesh.new()
	band.size = Vector3(1.20, 0.16, 0.82)
	band_mi.mesh = band
	band_mi.position = Vector3(0.0, 0.44, 0.0)
	var gold_mat := StandardMaterial3D.new()
	gold_mat.albedo_color = Color(0.92, 0.74, 0.22)
	gold_mat.metallic = 0.55
	gold_mat.roughness = 0.32
	band_mi.material_override = gold_mat
	add_child(band_mi)

	_lid_node = Node3D.new()
	_lid_node.position = Vector3(0.0, 0.62, -0.36)
	add_child(_lid_node)

	var lid_mi := MeshInstance3D.new()
	var lmesh := BoxMesh.new()
	lmesh.size = Vector3(1.18, 0.24, 0.80)
	lid_mi.mesh = lmesh
	lid_mi.position = Vector3(0.0, 0.12, 0.36)
	lid_mi.material_override = wood_mat
	_lid_node.add_child(lid_mi)


func _build_relic_architecture() -> void:
	_crystal_node = Node3D.new()
	_crystal_node.position = Vector3(0.0, 1.15, 0.0)
	add_child(_crystal_node)

	var relic_mi := MeshInstance3D.new()
	var prism := PrismMesh.new()
	prism.size = Vector3(0.55, 0.95, 0.55)
	relic_mi.mesh = prism
	_crystal_mat = StandardMaterial3D.new()
	_crystal_mat.albedo_color = Color(0.32, 0.98, 0.88)
	_crystal_mat.emission_enabled = true
	_crystal_mat.emission = Color(0.24, 0.95, 0.84)
	_crystal_mat.emission_energy_multiplier = 2.4
	relic_mi.material_override = _crystal_mat
	_crystal_node.add_child(relic_mi)


func _refresh_visual_state() -> void:
	match kind:
		Kind.SANCTUARY:
			_ring_mat.albedo_color = Color(0.32, 0.92, 0.72, 0.62)
			_ring_mat.emission = Color(0.28, 0.92, 0.72)
			if _crystal_mat != null:
				_crystal_mat.albedo_color = Color(0.45, 1.0, 0.82)
				_crystal_mat.emission = Color(0.30, 0.95, 0.76)
			if _label_3d != null:
				_label_3d.text = "SANCTUARY HEARTH\n(Stand Near to Heal)"
				_label_3d.modulate = Color(0.68, 1.0, 0.86)
		Kind.FORGE:
			_ring_mesh.visible = true
			_ring_mat.albedo_color = Color(1.0, 0.58, 0.18, 0.65)
			_ring_mat.emission = Color(1.0, 0.52, 0.15)
			if _label_3d != null:
				_label_3d.visible = true
				_label_3d.text = "GROVE FORGE\n(Spend Gold)"
				_label_3d.modulate = Color(1.0, 0.78, 0.36)
		Kind.SHRINE:
			if is_completed:
				_ring_mat.albedo_color = Color(0.35, 0.95, 0.52, 0.50)
				_ring_mat.emission = Color(0.30, 0.95, 0.48)
				if _crystal_mat != null:
					_crystal_mat.albedo_color = Color(0.55, 1.0, 0.62)
					_crystal_mat.emission = Color(0.35, 1.0, 0.52)
				if _label_3d != null:
					_label_3d.text = title + "\n[CLEANSED]"
					_label_3d.modulate = Color(0.55, 1.0, 0.65)
			else:
				_ring_mat.albedo_color = Color(0.95, 0.76, 0.25, 0.68)
				_ring_mat.emission = Color(0.98, 0.74, 0.20)
				if _crystal_mat != null:
					_crystal_mat.albedo_color = Color(0.88, 0.36, 0.98)
					_crystal_mat.emission = Color(0.84, 0.28, 1.0)
				if _label_3d != null:
					_label_3d.text = title + "\n[CORRUPTED]"
					_label_3d.modulate = Color(1.0, 0.88, 0.42)
		Kind.CHEST:
			if is_completed:
				_ring_mesh.visible = false
				if _lid_node != null:
					_lid_node.rotation_degrees.x = -72.0
				if _label_3d != null:
					_label_3d.visible = false
			else:
				_ring_mesh.visible = true
				_ring_mat.albedo_color = Color(1.0, 0.78, 0.24, 0.65)
				_ring_mat.emission = Color(1.0, 0.75, 0.18)
				if _lid_node != null:
					_lid_node.rotation_degrees.x = 0.0
				if _label_3d != null:
					_label_3d.visible = true
					_label_3d.text = title
					_label_3d.modulate = Color(1.0, 0.86, 0.40)
		Kind.RELIC:
			_ring_mesh.visible = not is_completed
			if _crystal_node != null:
				_crystal_node.visible = not is_completed
			if _label_3d != null:
				_label_3d.visible = not is_completed
				_label_3d.text = title
				_label_3d.modulate = Color(0.42, 1.0, 0.90)
			if not is_completed:
				_ring_mat.albedo_color = Color(0.28, 0.96, 0.86, 0.60)
				_ring_mat.emission = Color(0.22, 0.92, 0.84)
