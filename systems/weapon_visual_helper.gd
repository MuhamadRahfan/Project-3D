class_name WeaponVisualHelper
extends RefCounted

const _WEAPON_DIR := "res://assets/weapons/"
const _TEX_DIR := "res://assets/textures/weapons/"

const SWORD_IDS: Array[String] = ["sword_A", "sword_B", "sword_C", "sword_D", "sword_E"]

static var _scene_cache: Dictionary = {}
static var _sword_mesh_cache: Dictionary = {}
static var _tex_cache: Dictionary = {}
static var _collar_mesh: TorusMesh = null
static var _spark_mesh: SphereMesh = null


const _PATH_TO_WEAPON_ID: Dictionary = {
	"ornate_war_hammer_1k": "hammer_A",
	"ornate_medieval_dagger_1k": "dagger_B",
	"medieval-longsword": "sword_B",
	"runic-fantasy-sword": "sword_C",
	"cursed-claymore": "sword_D",
	"antique_estoc_1k": "sword_E",
	"dark-knight-halberd": "halberd",
	"wooden_handle_saber_1k": "saber_pbr",
	"Skeleton_Blade": "skel_blade",
}


static func infer_weapon_id_from_path(model_path: String) -> String:
	if model_path == "":
		return ""
	var bname := model_path.get_file().get_basename()
	return String(_PATH_TO_WEAPON_ID.get(bname, bname))


static func get_weapon_profile(weapon_id: String) -> Dictionary:
	var wid := weapon_id
	var cfg: Dictionary = {}
	if RPGEquipment.WEAPON_CATALOG.has(wid):
		cfg = RPGEquipment.WEAPON_CATALOG[wid] as Dictionary

	var rarity: String = String(cfg.get("rarity", ""))
	var accent: Color = cfg.get("accent", Color(-1.0, -1.0, -1.0)) as Color
	if rarity == "":
		if wid in ["sword_E", "halberd"]:
			rarity = "Legendary"
		elif wid in ["sword_D", "axe_C", "staff_B", "hammer_C", "bow_B_withString"]:
			rarity = "Epic"
		elif wid in ["sword_B", "sword_C", "axe_B", "spear_A", "dagger_B", "hammer_B", "bow_A_withString", "staff_A", "saber_pbr"]:
			rarity = "Rare"
		else:
			rarity = "Common"

	if accent.r < 0.0:
		match rarity:
			"Legendary":
				accent = Color(1.0, 0.78, 0.24)
			"Epic":
				accent = Color(0.84, 0.48, 1.0)
			"Rare":
				accent = Color(0.40, 0.78, 1.0)
			_:
				accent = Color(0.82, 0.86, 0.92)

	var kind := "sword_small"
	if wid.begins_with("dagger"):
		kind = "dagger"
	elif wid in ["sword_D", "sword_E"]:
		kind = "sword_great"
	elif wid in ["saber_pbr", "skel_blade"]:
		kind = "saber"
	elif wid.begins_with("axe"):
		kind = "axe"
	elif wid.begins_with("hammer"):
		kind = "hammer"
	elif wid in ["spear_A", "halberd"]:
		kind = "polearm"
	elif wid.begins_with("staff") or wid.begins_with("wand"):
		kind = "staff"
	elif wid.begins_with("bow"):
		kind = "bow"

	var tpp_scale := 1.0
	var tpp_offset := Vector3.ZERO
	var tpp_rot_deg := Vector3.ZERO
	var fpp_scale := 0.72
	var fpp_offset := Vector3(0.0, -0.02, -0.01)
	var fpp_rot_deg := Vector3(-16.0, 168.0, 10.0)
	var aura_y := 0.46
	var aura_len := 0.72
	var aura_rad := 0.026
	var collar_y := 0.085

	match wid:
		"sword_A":
			var spec := _get_sword_geometry_spec(wid)
			var grip_h: float = float(spec["grip_len"])
			var blade_h: float = float(spec["blade_len"])
			collar_y = grip_h * 0.5 + 0.015
			aura_y = collar_y + blade_h * 0.46
			aura_len = blade_h * 0.78
			aura_rad = float(spec["blade_w"]) * 0.58
		"sword_B":
			# Stuffin3D medieval-longsword (0..1.20m) -> grip ~0.16m from pommel
			tpp_scale = 0.88
			tpp_offset = Vector3(0.0, -0.14, 0.0)
			fpp_scale = 0.66
			fpp_offset = Vector3(0.0, -0.11, -0.01)
			collar_y = 0.12
			aura_y = 0.55
			aura_len = 0.76
			aura_rad = 0.038
		"sword_C":
			# Stuffin3D runic-fantasy-sword (0..1.20m)
			tpp_scale = 0.92
			tpp_offset = Vector3(0.0, -0.15, 0.0)
			fpp_scale = 0.66
			fpp_offset = Vector3(0.0, -0.11, -0.02)
			collar_y = 0.13
			aura_y = 0.58
			aura_len = 0.80
			aura_rad = 0.044
		"sword_D":
			# Stuffin3D cursed-claymore (0..1.50m)
			tpp_scale = 0.90
			tpp_offset = Vector3(0.0, -0.18, 0.0)
			fpp_scale = 0.58
			fpp_offset = Vector3(-0.01, -0.12, -0.04)
			fpp_rot_deg = Vector3(-20.0, 166.0, 12.0)
			collar_y = 0.18
			aura_y = 0.74
			aura_len = 0.98
			aura_rad = 0.056
		"sword_E":
			# Poly Haven antique_estoc (-0.20..+1.29m, grip centered at Y=0)
			tpp_scale = 0.94
			tpp_offset = Vector3.ZERO
			fpp_scale = 0.62
			fpp_offset = Vector3(-0.01, -0.02, -0.04)
			fpp_rot_deg = Vector3(-20.0, 166.0, 12.0)
			collar_y = 0.12
			aura_y = 0.66
			aura_len = 0.96
			aura_rad = 0.036
		_:
			match kind:
				"dagger":
					if wid == "dagger_B":
						# Poly Haven ornate_medieval_dagger (-0.08..+0.27m)
						tpp_scale = 1.24
						tpp_offset = Vector3(0.0, 0.02, 0.0)
						fpp_scale = 0.92
						fpp_offset = Vector3(0.01, -0.01, 0.01)
						aura_y = 0.18
						aura_len = 0.24
						aura_rad = 0.026
						collar_y = 0.06
					else:
						tpp_scale = 0.78
						tpp_offset = Vector3(0.0, -0.01, 0.0)
						fpp_scale = 0.64
						fpp_offset = Vector3(0.01, -0.02, 0.01)
						aura_y = 0.34
						aura_len = 0.40
						aura_rad = 0.045
						collar_y = 0.08
				"saber":
					# Poly Haven wooden_handle_saber (-0.096..+0.839) & Skeleton_Blade (-0.33..+1.17)
					tpp_scale = 0.96 if wid == "saber_pbr" else 0.78
					tpp_offset = Vector3.ZERO
					fpp_scale = 0.68
					aura_y = 0.44
					aura_len = 0.66
					aura_rad = 0.032
					collar_y = 0.09
				"axe":
					tpp_scale = 0.94 if wid == "axe_C" else 0.84
					tpp_offset = Vector3(0.0, 0.03, 0.0)
					fpp_scale = 0.62 if wid == "axe_C" else 0.58
					fpp_offset = Vector3(0.0, -0.01, -0.02)
					aura_y = 0.56 if wid == "axe_C" else 0.48
					aura_len = 0.40
					aura_rad = 0.12
					collar_y = 0.20
				"hammer":
					if wid == "hammer_A":
						# Poly Haven ornate_war_hammer (-0.15..+0.56m)
						tpp_scale = 1.08
						tpp_offset = Vector3(0.0, 0.04, 0.0)
						fpp_scale = 0.74
						fpp_offset = Vector3(0.0, 0.0, -0.03)
						aura_y = 0.46
						aura_len = 0.28
						aura_rad = 0.075
						collar_y = 0.14
					else:
						tpp_scale = 0.88
						tpp_offset = Vector3(0.0, 0.04, 0.0)
						fpp_scale = 0.58
						fpp_offset = Vector3(0.0, -0.01, -0.03)
						aura_y = 0.58
						aura_len = 0.38
						aura_rad = 0.14
						collar_y = 0.22
				"polearm":
					if wid == "halberd":
						# Stuffin3D dark-knight-halberd (0..2.20m)
						tpp_scale = 0.74
						tpp_offset = Vector3(0.0, -0.54, 0.0)
						fpp_scale = 0.44
						fpp_offset = Vector3(-0.02, -0.38, -0.08)
						fpp_rot_deg = Vector3(-24.0, 165.0, 10.0)
						collar_y = 0.88
						aura_y = 1.56
						aura_len = 0.64
						aura_rad = 0.16
					else:
						tpp_scale = 0.92
						tpp_offset = Vector3(0.0, 0.12, 0.0)
						fpp_scale = 0.52
						fpp_offset = Vector3(-0.02, -0.08, -0.07)
						fpp_rot_deg = Vector3(-24.0, 165.0, 10.0)
						aura_y = 1.04
						aura_len = 0.60
						aura_rad = 0.08
						collar_y = 0.54
				"staff":
					tpp_scale = 0.90
					tpp_offset = Vector3(0.0, 0.08, 0.0)
					fpp_scale = 0.54
					fpp_offset = Vector3(0.0, -0.05, -0.04)
					aura_y = 0.98
					aura_len = 0.34
					aura_rad = 0.11
					collar_y = 0.66
				"bow":
					tpp_scale = 0.86
					tpp_rot_deg = Vector3(0.0, 90.0, 0.0)
					fpp_scale = 0.56
					aura_y = 0.0
					aura_len = 0.56
					aura_rad = 0.07
					collar_y = 0.0

	var reach_bonus := float(cfg.get("reach", 0.15))
	var reach_scale := clampf(0.95 + reach_bonus * 0.42, 0.88, 1.38)

	return {
		"id": wid,
		"kind": kind,
		"rarity": rarity,
		"accent": accent,
		"tpp_scale": tpp_scale,
		"tpp_offset": tpp_offset,
		"tpp_rot_deg": tpp_rot_deg,
		"fpp_scale": fpp_scale,
		"fpp_offset": fpp_offset,
		"fpp_rot_deg": fpp_rot_deg,
		"aura_y": aura_y,
		"aura_len": aura_len,
		"aura_rad": aura_rad,
		"collar_y": collar_y,
		"reach_scale": reach_scale,
	}


static func _has_model_asset(model_path: String) -> bool:
	if model_path == "":
		return false
	return ResourceLoader.exists(model_path) or FileAccess.file_exists(ProjectSettings.globalize_path(model_path))


static func _instantiate_model_scene(model_path: String) -> Node3D:
	if model_path == "":
		return null
	if ResourceLoader.exists(model_path):
		var packed := _load_cached_scene(model_path)
		if packed != null:
			return packed.instantiate() as Node3D
	const _CVH_M := preload("res://systems/character_visual_helper.gd")
	return _CVH_M._load_scene_instance(model_path)


static func build_weapon_node(
	model_path: String,
	weapon_id: String = "",
	upgrade_level: int = 0,
	is_fpp: bool = false,
	enable_light: bool = false
) -> Node3D:
	var wid := weapon_id if weapon_id != "" else infer_weapon_id_from_path(model_path)
	var has_file := _has_model_asset(model_path)
	var use_pbr_model := has_file and model_path.contains("/pbr/")
	var is_procedural_sword := (wid in SWORD_IDS) and not use_pbr_model
	if not is_procedural_sword and not has_file:
		if not (wid in SWORD_IDS):
			return null
		is_procedural_sword = true

	var prof := get_weapon_profile(wid)
	var rarity: String = String(prof["rarity"])
	var accent: Color = prof["accent"] as Color
	var upg := clampi(upgrade_level, 0, RPGEquipment.MAX_UPGRADE_LEVEL)

	var holder := Node3D.new()
	holder.name = "WeaponVisual_" + (wid if wid != "" else "prop")

	var model: Node3D = null
	if is_procedural_sword:
		model = _build_realistic_sword_node(wid, rarity, accent, upg, is_fpp)
	else:
		model = _instantiate_model_scene(model_path)
		if model != null:
			_strip_loose_accessories(model)

	if model == null:
		return holder

	if is_fpp:
		model.scale = Vector3.ONE * float(prof["fpp_scale"])
		model.position = prof["fpp_offset"] as Vector3
		model.rotation_degrees = prof["fpp_rot_deg"] as Vector3
	else:
		model.scale = Vector3.ONE * float(prof["tpp_scale"])
		model.position = prof["tpp_offset"] as Vector3
		model.rotation_degrees = prof["tpp_rot_deg"] as Vector3

	holder.add_child(model)
	if not is_procedural_sword:
		_upgrade_weapon_materials(model, rarity, accent, upg, is_fpp)
	_attach_weapon_tempering_fx(model, prof, rarity, accent, upg, is_fpp, enable_light)
	return holder


static func _strip_loose_accessories(root: Node) -> void:
	for ch in root.get_children():
		if String(ch.name).to_lower().contains("scabbard"):
			root.remove_child(ch)
			ch.queue_free()
		else:
			_strip_loose_accessories(ch)


static func get_armor_shield_spec(armor_id: String) -> Dictionary:
	match armor_id:
		"leather_jerkin":
			return {
				"path": "res://assets/weapons/pbr/viking-round-shield.glb",
				"scale": 0.68,
				"offset": Vector3(0.0, -0.27, 0.0),
				"rot_deg": Vector3(0.0, 180.0, 0.0),
				"tint": Color(0.95, 0.92, 0.88),
			}
		"ironbark_mail":
			return {
				"path": "res://assets/weapons/pbr/viking-round-shield.glb",
				"scale": 0.72,
				"offset": Vector3(0.0, -0.28, 0.0),
				"rot_deg": Vector3(0.0, 180.0, 0.0),
				"tint": Color(0.86, 0.90, 0.95),
			}
		"knight_plate":
			return {
				"path": "res://assets/weapons/pbr/kite_shield/kite_shield_1k.gltf",
				"scale": 0.50,
				"offset": Vector3(0.0, -0.02, 0.0),
				"rot_deg": Vector3.ZERO,
				"tint": Color(0.98, 0.98, 1.02),
			}
		"dark_knight":
			return {
				"path": "res://assets/weapons/pbr/fallen-black-knight-shield.glb",
				"scale": 0.74,
				"offset": Vector3(0.0, -0.30, 0.0),
				"rot_deg": Vector3(0.0, 180.0, 0.0),
				"tint": Color(0.92, 0.88, 0.90),
			}
		"grove_aegis":
			return {
				"path": "res://assets/weapons/pbr/knight-shield.glb",
				"scale": 0.78,
				"offset": Vector3(0.0, -0.31, 0.0),
				"rot_deg": Vector3(0.0, 180.0, 0.0),
				"tint": Color(1.04, 0.96, 0.80),
			}
		_:
			return {}


static func build_shield_node(
	model_path: String,
	scale_val: float = 0.72,
	offset_v: Vector3 = Vector3.ZERO,
	rot_deg: Vector3 = Vector3.ZERO,
	tint: Color = Color.WHITE
) -> Node3D:
	var model := _instantiate_model_scene(model_path)
	if model == null:
		return null
	model.name = "ShieldVisual_" + model_path.get_file().get_basename()
	model.scale = Vector3.ONE * scale_val
	model.position = offset_v
	model.rotation_degrees = rot_deg
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(model, meshes)
	for mi in meshes:
		if mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var mat := mi.get_active_material(s)
			if not (mat is BaseMaterial3D):
				continue
			var d := mat.duplicate(false) as BaseMaterial3D
			var has_pbr := d.normal_enabled or d.metallic_texture != null or d.roughness_texture != null
			if has_pbr:
				d.albedo_color = d.albedo_color * tint
			else:
				d.albedo_color = d.albedo_color * tint
				d.metallic = clampf(d.metallic + 0.35, 0.25, 0.78)
				d.roughness = clampf(d.roughness, 0.35, 0.65)
			mi.set_surface_override_material(s, d)
	return model


static func _get_sword_geometry_spec(wid: String) -> Dictionary:
	# Proportions in real meters with grip centered at Y=0.0 (fits inside palm without forearm clipping)
	match wid:
		"sword_A":
			return {
				"blade_len": 0.72, "blade_w": 0.044, "blade_t": 0.010,
				"grip_len": 0.15, "guard_w": 0.19, "guard_curve": 0.008, "pommel_r": 0.025,
				"guard_col": Color(0.50, 0.52, 0.55), "leather_col": Color(0.76, 0.62, 0.52),
				"blade_tint": Color(0.86, 0.88, 0.91), "wear_rgh": 0.06,
			}
		"sword_B":
			return {
				"blade_len": 0.84, "blade_w": 0.048, "blade_t": 0.011,
				"grip_len": 0.16, "guard_w": 0.22, "guard_curve": -0.018, "pommel_r": 0.027,
				"guard_col": Color(0.68, 0.71, 0.76), "leather_col": Color(0.68, 0.52, 0.42),
				"blade_tint": Color(0.95, 0.98, 1.02), "wear_rgh": 0.02,
			}
		"sword_C":
			return {
				"blade_len": 0.93, "blade_w": 0.052, "blade_t": 0.012,
				"grip_len": 0.18, "guard_w": 0.24, "guard_curve": 0.022, "pommel_r": 0.029,
				"guard_col": Color(0.56, 0.62, 0.72), "leather_col": Color(0.52, 0.40, 0.42),
				"blade_tint": Color(0.92, 0.97, 1.04), "wear_rgh": 0.0,
			}
		"sword_D":
			return {
				"blade_len": 1.06, "blade_w": 0.060, "blade_t": 0.014,
				"grip_len": 0.22, "guard_w": 0.28, "guard_curve": 0.028, "pommel_r": 0.032,
				"guard_col": Color(0.82, 0.68, 0.40), "leather_col": Color(0.46, 0.34, 0.28),
				"blade_tint": Color(1.02, 0.98, 0.92), "wear_rgh": -0.02,
			}
		_:
			return {
				"blade_len": 1.14, "blade_w": 0.064, "blade_t": 0.015,
				"grip_len": 0.24, "guard_w": 0.31, "guard_curve": 0.034, "pommel_r": 0.034,
				"guard_col": Color(0.48, 0.46, 0.54), "leather_col": Color(0.36, 0.32, 0.34),
				"blade_tint": Color(0.98, 0.96, 1.02), "wear_rgh": -0.03,
			}


static func _build_realistic_sword_node(
	wid: String,
	rarity: String,
	accent: Color,
	upg: int,
	is_fpp: bool
) -> Node3D:
	var root := Node3D.new()
	root.name = "MedievalSword_" + wid
	var spec := _get_sword_geometry_spec(wid)

	var mesh := _get_or_build_sword_mesh(wid, spec)
	var mi := MeshInstance3D.new()
	mi.name = "SwordMesh"
	mi.mesh = mesh
	if is_fpp:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Surface 0: Forged Steel Blade (PBR albedo + normal + roughness map)
	var blade_mat := StandardMaterial3D.new()
	blade_mat.albedo_color = spec["blade_tint"] as Color
	blade_mat.albedo_texture = _load_weapon_texture("sword_blade_albedo.png")
	blade_mat.normal_enabled = true
	blade_mat.normal_texture = _load_weapon_texture("sword_blade_normal.png")
	blade_mat.normal_scale = 0.85
	blade_mat.roughness = clampf(0.95 + float(spec["wear_rgh"]) - float(upg) * 0.04, 0.72, 1.05)
	blade_mat.roughness_texture = _load_weapon_texture("sword_blade_roughness.png")
	var base_met := 0.88 if rarity == "Common" else (0.91 if rarity == "Rare" else 0.93)
	blade_mat.metallic = clampf(base_met + float(upg) * 0.012, 0.86, 0.96)
	if upg > 0 or rarity == "Epic" or rarity == "Legendary":
		blade_mat.emission_enabled = true
		blade_mat.emission = accent
		blade_mat.emission_energy_multiplier = 0.04 + float(upg) * 0.045
	mi.set_surface_override_material(0, blade_mat)

	# Surface 1: Medieval Crossguard, Bolster & Pommel (hammered iron/steel/burnished metal)
	var metal_mat := StandardMaterial3D.new()
	metal_mat.albedo_color = spec["guard_col"] as Color
	metal_mat.albedo_texture = _load_weapon_texture("sword_metal_albedo.png")
	metal_mat.normal_enabled = true
	metal_mat.normal_texture = _load_weapon_texture("sword_metal_normal.png")
	metal_mat.normal_scale = 0.92
	metal_mat.metallic = clampf(0.84 + float(upg) * 0.015, 0.82, 0.93)
	metal_mat.roughness = clampf(0.40 - float(upg) * 0.022, 0.24, 0.44)
	mi.set_surface_override_material(1, metal_mat)

	# Surface 2: Leather-Wrapped Grip (matte/satin non-metallic leather with diagonal cord wrap)
	var leather_mat := StandardMaterial3D.new()
	leather_mat.albedo_color = spec["leather_col"] as Color
	leather_mat.albedo_texture = _load_weapon_texture("sword_leather_albedo.png")
	leather_mat.normal_enabled = true
	leather_mat.normal_texture = _load_weapon_texture("sword_leather_normal.png")
	leather_mat.normal_scale = 1.15
	leather_mat.metallic = 0.02
	leather_mat.roughness = 0.78
	mi.set_surface_override_material(2, leather_mat)

	root.add_child(mi)
	return root


static func _get_or_build_sword_mesh(wid: String, spec: Dictionary) -> ArrayMesh:
	if _sword_mesh_cache.has(wid):
		return _sword_mesh_cache[wid] as ArrayMesh

	var arr := ArrayMesh.new()
	var grip_len: float = float(spec["grip_len"])
	var blade_len: float = float(spec["blade_len"])
	var blade_w: float = float(spec["blade_w"])
	var blade_t: float = float(spec["blade_t"])
	var guard_w: float = float(spec["guard_w"])
	var guard_curve: float = float(spec["guard_curve"])
	var pommel_r: float = float(spec["pommel_r"])

	var y_grip_bot := -grip_len * 0.5
	var y_grip_top := grip_len * 0.5
	var y_guard := y_grip_top + 0.014
	var y_blade_base := y_guard + 0.012

	# --- Surface 0: Forged Steel Blade (fuller + hexagonal/diamond bevel + spear-point) ---
	var st_b := SurfaceTool.new()
	st_b.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Blade stations: [frac_y, width_mult, thickness_mult, fuller_depth]
	var stations: Array = [
		[0.00, 1.00, 1.00, 0.00], # Ricasso base
		[0.08, 0.96, 0.95, 0.35], # Fuller start
		[0.32, 0.90, 0.88, 0.42],
		[0.58, 0.80, 0.78, 0.38],
		[0.76, 0.68, 0.66, 0.14], # Fuller fades into diamond ridge
		[0.90, 0.44, 0.48, 0.00],
		[0.97, 0.18, 0.28, 0.00],
	]
	var rings: Array = []
	for s_v in stations:
		var s: Array = s_v as Array
		var fy: float = float(s[0])
		var wm: float = float(s[1])
		var tm: float = float(s[2])
		var fd: float = float(s[3])
		var y := y_blade_base + blade_len * fy
		var hw := blade_w * 0.5 * wm
		var ht := blade_t * 0.5 * tm
		var f_off := hw * 0.24
		var f_z := ht * (1.0 - fd * 0.55)
		var r_z := ht * 0.94
		# 8-point symmetric cross-section around blade perimeter (CW/CCW order for clean normals)
		# Order: +X edge, +X/+Z ridge, 0/+Z fuller, -X/+Z ridge, -X edge, -X/-Z ridge, 0/-Z fuller, +X/-Z ridge
		rings.append({
			"v": fy,
			"pts": [
				Vector3(hw, y, 0.0),
				Vector3(f_off, y, r_z),
				Vector3(0.0, y, f_z),
				Vector3(-f_off, y, r_z),
				Vector3(-hw, y, 0.0),
				Vector3(-f_off, y, -r_z),
				Vector3(0.0, y, -f_z),
				Vector3(f_off, y, -r_z),
			],
			"us": [1.0, 0.66, 0.50, 0.34, 0.0, 0.34, 0.50, 0.66],
		})

	for r_i in range(rings.size() - 1):
		var r0: Dictionary = rings[r_i] as Dictionary
		var r1: Dictionary = rings[r_i + 1] as Dictionary
		var p0: Array = r0["pts"] as Array
		var p1: Array = r1["pts"] as Array
		var u0: Array = r0["us"] as Array
		var u1: Array = r1["us"] as Array
		var v0: float = float(r0["v"])
		var v1: float = float(r1["v"])
		for k in range(8):
			var kn := (k + 1) % 8
			_add_quad_st(
				st_b,
				p0[k] as Vector3, p0[kn] as Vector3, p1[kn] as Vector3, p1[k] as Vector3,
				Vector2(float(u0[k]), v0), Vector2(float(u0[kn]), v0),
				Vector2(float(u1[kn]), v1), Vector2(float(u1[k]), v1)
			)

	# Acute sword point apex
	var last_r: Dictionary = rings[rings.size() - 1] as Dictionary
	var lp: Array = last_r["pts"] as Array
	var lu: Array = last_r["us"] as Array
	var lv: float = float(last_r["v"])
	var tip_pt := Vector3(0.0, y_blade_base + blade_len, 0.0)
	for k in range(8):
		var kn := (k + 1) % 8
		_add_tri_st(
			st_b,
			lp[k] as Vector3, lp[kn] as Vector3, tip_pt,
			Vector2(float(lu[k]), lv), Vector2(float(lu[kn]), lv), Vector2(0.5, 1.0)
		)

	st_b.generate_normals()
	st_b.commit(arr)

	# --- Surface 1: Medieval Crossguard, Ecusson Collar, Bolsters & Faceted Pommel ---
	var st_m := SurfaceTool.new()
	st_m.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Upper & lower grip bolsters (metallic ferrules framing the leather)
	_add_ring_tube_st(st_m, y_grip_top - 0.008, y_grip_top + 0.008, 0.020, 0.015, 0.022, 0.017, 10)
	_add_ring_tube_st(st_m, y_grip_bot - 0.008, y_grip_bot + 0.008, 0.019, 0.015, 0.017, 0.013, 10)

	# Sculpted central ecusson block around blade root
	_add_tapered_box_st(st_m, Vector3(0.0, y_guard, 0.0), Vector3(0.056, 0.026, 0.028), Vector3(0.068, 0.022, 0.030))

	# Left & Right medieval quillons (3 segments each for natural flare & curve)
	for side in [-1.0, 1.0]:
		var sx := float(side)
		var q_pts := [
			Vector3(sx * 0.024, y_guard, 0.0),
			Vector3(sx * guard_w * 0.24, y_guard + guard_curve * 0.25, 0.0),
			Vector3(sx * guard_w * 0.43, y_guard + guard_curve * 0.72, 0.0),
			Vector3(sx * guard_w * 0.50, y_guard + guard_curve, 0.0),
		]
		var q_sizes := [
			Vector2(0.022, 0.024),
			Vector2(0.016, 0.018),
			Vector2(0.013, 0.015),
			Vector2(0.018, 0.020), # Flared medieval finial
		]
		_add_arm_beam_st(st_m, q_pts, q_sizes, sx > 0.0)

	# Faceted medieval wheel / scent-stopper pommel below grip
	var y_pom_top := y_grip_bot - 0.008
	var y_pom_mid := y_pom_top - pommel_r * 0.85
	var y_pom_bot := y_pom_mid - pommel_r * 0.90
	_add_ring_tube_st(st_m, y_pom_mid, y_pom_top, pommel_r * 1.02, pommel_r * 0.68, pommel_r * 0.65, pommel_r * 0.52, 8)
	_add_ring_tube_st(st_m, y_pom_bot, y_pom_mid, pommel_r * 0.42, pommel_r * 0.32, pommel_r * 1.02, pommel_r * 0.68, 8)
	_add_cap_st(st_m, y_pom_bot, pommel_r * 0.42, pommel_r * 0.32, 8, false)

	st_m.generate_normals()
	st_m.commit(arr)

	# --- Surface 2: Leather-Wrapped Ergonomic Grip with Cord-Wrap Ridges ---
	var st_l := SurfaceTool.new()
	st_l.begin(Mesh.PRIMITIVE_TRIANGLES)
	var l_segs := 10
	var l_rad_segs := 10
	for i in range(l_segs):
		var f0 := float(i) / float(l_segs)
		var f1 := float(i + 1) / float(l_segs)
		var y0 := lerpf(y_grip_bot + 0.006, y_grip_top - 0.006, f0)
		var y1 := lerpf(y_grip_bot + 0.006, y_grip_top - 0.006, f1)
		# Subtle ergonomic waist + cord-wrap ridge bumps every segment
		var swell0 := 1.0 + sin(f0 * PI) * 0.10 + (0.09 if (i % 2 == 1) else -0.03)
		var swell1 := 1.0 + sin(f1 * PI) * 0.10 + (0.09 if ((i + 1) % 2 == 1) else -0.03)
		_add_ring_tube_st(st_l, y0, y1, 0.0165 * swell0, 0.0125 * swell0, 0.0165 * swell1, 0.0125 * swell1, l_rad_segs, f0, f1)

	st_l.generate_normals()
	st_l.commit(arr)

	_sword_mesh_cache[wid] = arr
	return arr


static func _add_tri_st(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, uva: Vector2, uvb: Vector2, uvc: Vector2) -> void:
	st.set_uv(uva)
	st.add_vertex(a)
	st.set_uv(uvb)
	st.add_vertex(b)
	st.set_uv(uvc)
	st.add_vertex(c)


static func _add_quad_st(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, uva: Vector2, uvb: Vector2, uvc: Vector2, uvd: Vector2) -> void:
	_add_tri_st(st, a, b, c, uva, uvb, uvc)
	_add_tri_st(st, a, c, d, uva, uvc, uvd)


static func _add_ring_tube_st(
	st: SurfaceTool,
	y0: float,
	y1: float,
	rx0: float,
	rz0: float,
	rx1: float,
	rz1: float,
	sides: int,
	v0: float = 0.0,
	v1: float = 1.0
) -> void:
	for s in range(sides):
		var a0 := (float(s) / float(sides)) * TAU
		var a1 := (float(s + 1) / float(sides)) * TAU
		var p00 := Vector3(cos(a0) * rx0, y0, sin(a0) * rz0)
		var p01 := Vector3(cos(a1) * rx0, y0, sin(a1) * rz0)
		var p11 := Vector3(cos(a1) * rx1, y1, sin(a1) * rz1)
		var p10 := Vector3(cos(a0) * rx1, y1, sin(a0) * rz1)
		var u0 := float(s) / float(sides)
		var u1 := float(s + 1) / float(sides)
		_add_quad_st(st, p00, p10, p11, p01, Vector2(u0, v0), Vector2(u0, v1), Vector2(u1, v1), Vector2(u1, v0))


static func _add_cap_st(st: SurfaceTool, y: float, rx: float, rz: float, sides: int, top_up: bool) -> void:
	var center := Vector3(0.0, y, 0.0)
	for s in range(sides):
		var a0 := (float(s) / float(sides)) * TAU
		var a1 := (float(s + 1) / float(sides)) * TAU
		var p0 := Vector3(cos(a0) * rx, y, sin(a0) * rz)
		var p1 := Vector3(cos(a1) * rx, y, sin(a1) * rz)
		if top_up:
			_add_tri_st(st, center, p1, p0, Vector2(0.5, 0.5), Vector2(1.0, 0.5), Vector2(0.5, 1.0))
		else:
			_add_tri_st(st, center, p0, p1, Vector2(0.5, 0.5), Vector2(0.5, 1.0), Vector2(1.0, 0.5))


static func _add_tapered_box_st(st: SurfaceTool, center: Vector3, bot_sz: Vector3, top_sz: Vector3) -> void:
	var hy := bot_sz.y * 0.5
	var b0 := center + Vector3(-bot_sz.x * 0.5, -hy, -bot_sz.z * 0.5)
	var b1 := center + Vector3(bot_sz.x * 0.5, -hy, -bot_sz.z * 0.5)
	var b2 := center + Vector3(bot_sz.x * 0.5, -hy, bot_sz.z * 0.5)
	var b3 := center + Vector3(-bot_sz.x * 0.5, -hy, bot_sz.z * 0.5)
	var t0 := center + Vector3(-top_sz.x * 0.5, hy, -top_sz.z * 0.5)
	var t1 := center + Vector3(top_sz.x * 0.5, hy, -top_sz.z * 0.5)
	var t2 := center + Vector3(top_sz.x * 0.5, hy, top_sz.z * 0.5)
	var t3 := center + Vector3(-top_sz.x * 0.5, hy, top_sz.z * 0.5)
	_add_quad_st(st, b0, b1, t1, t0, Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1))
	_add_quad_st(st, b1, b2, t2, t1, Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1))
	_add_quad_st(st, b2, b3, t3, t2, Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1))
	_add_quad_st(st, b3, b0, t0, t3, Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1))
	_add_quad_st(st, t0, t1, t2, t3, Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1))
	_add_quad_st(st, b3, b2, b1, b0, Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1))


static func _add_arm_beam_st(st: SurfaceTool, pts: Array, sizes: Array, pos_x: bool) -> void:
	for i in range(pts.size() - 1):
		var c0: Vector3 = pts[i] as Vector3
		var c1: Vector3 = pts[i + 1] as Vector3
		var s0: Vector2 = sizes[i] as Vector2 # (half_y, half_z)
		var s1: Vector2 = sizes[i + 1] as Vector2
		var hy0 := s0.x * 0.5
		var hz0 := s0.y * 0.5
		var hy1 := s1.x * 0.5
		var hz1 := s1.y * 0.5
		var r0 := [
			c0 + Vector3(0.0, hy0, -hz0),
			c0 + Vector3(0.0, hy0, hz0),
			c0 + Vector3(0.0, -hy0, hz0),
			c0 + Vector3(0.0, -hy0, -hz0),
		]
		var r1 := [
			c1 + Vector3(0.0, hy1, -hz1),
			c1 + Vector3(0.0, hy1, hz1),
			c1 + Vector3(0.0, -hy1, hz1),
			c1 + Vector3(0.0, -hy1, -hz1),
		]
		for k in range(4):
			var kn := (k + 1) % 4
			if pos_x:
				_add_quad_st(st, r0[k], r0[kn], r1[kn], r1[k], Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1))
			else:
				_add_quad_st(st, r0[kn], r0[k], r1[k], r1[kn], Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1))
	# Cap tip of quillon
	var tip_c: Vector3 = pts[pts.size() - 1] as Vector3
	var tip_s: Vector2 = sizes[sizes.size() - 1] as Vector2
	var thy := tip_s.x * 0.5
	var thz := tip_s.y * 0.5
	var e0 := tip_c + Vector3(0.0, thy, -thz)
	var e1 := tip_c + Vector3(0.0, thy, thz)
	var e2 := tip_c + Vector3(0.0, -thy, thz)
	var e3 := tip_c + Vector3(0.0, -thy, -thz)
	if pos_x:
		_add_quad_st(st, e0, e1, e2, e3, Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1))
	else:
		_add_quad_st(st, e3, e2, e1, e0, Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1))


static func _load_weapon_texture(fname: String) -> Texture2D:
	var res_path := _TEX_DIR + fname
	if _tex_cache.has(res_path):
		return _tex_cache[res_path] as Texture2D
	var tex: Texture2D = null
	if ResourceLoader.exists(res_path):
		tex = ResourceLoader.load(res_path) as Texture2D
	if tex == null:
		var abs_p := ProjectSettings.globalize_path(res_path)
		var img := Image.new()
		if img.load(abs_p) == OK:
			img.generate_mipmaps()
			tex = ImageTexture.create_from_image(img)
	_tex_cache[res_path] = tex
	return tex


static func _load_cached_scene(path: String) -> PackedScene:
	if _scene_cache.has(path):
		return _scene_cache[path] as PackedScene
	var sc := load(path) as PackedScene
	if sc != null:
		_scene_cache[path] = sc
	return sc


static func _upgrade_weapon_materials(
	root: Node,
	rarity: String,
	accent: Color,
	upg: int,
	is_fpp: bool
) -> void:
	var base_met := 0.62
	var base_rgh := 0.38
	var tint := Color(1.0, 1.0, 1.0)
	var base_emis := 0.0

	match rarity:
		"Rare":
			base_met = 0.74
			base_rgh = 0.30
			tint = Color(0.95, 0.98, 1.04)
			base_emis = 0.08
		"Epic":
			base_met = 0.82
			base_rgh = 0.24
			tint = Color(0.98, 0.94, 1.04)
			base_emis = 0.16
		"Legendary":
			base_met = 0.90
			base_rgh = 0.19
			tint = Color(1.06, 1.00, 0.90)
			base_emis = 0.28

	var met := clampf(base_met + float(upg) * 0.025, 0.55, 0.96)
	var rgh := clampf(base_rgh - float(upg) * 0.024, 0.14, 0.45)
	var emis_energy := base_emis + (0.14 + float(upg) * 0.18 if upg > 0 else 0.0)

	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(root, meshes)
	for mi in meshes:
		if is_fpp:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var mat := mi.get_active_material(s)
			if not (mat is BaseMaterial3D):
				continue
			var d := mat.duplicate(false) as BaseMaterial3D
			var has_pbr := d.normal_enabled or d.metallic_texture != null or d.roughness_texture != null
			if has_pbr:
				d.albedo_color = d.albedo_color * tint
				if d.roughness_texture != null:
					d.roughness = clampf(1.0 - float(upg) * 0.03, 0.80, 1.0)
				if d.metallic_texture != null:
					d.metallic = 1.0
				if emis_energy > 0.05 and upg > 0:
					d.emission_enabled = true
					d.emission = accent
					d.emission_energy_multiplier = emis_energy * 0.35
			else:
				d.metallic = met
				d.roughness = rgh
				d.albedo_color = d.albedo_color * tint
				if emis_energy > 0.01:
					d.emission_enabled = true
					d.emission = accent
					d.emission_energy_multiplier = emis_energy
			mi.set_surface_override_material(s, d)


static func _attach_weapon_tempering_fx(
	model: Node3D,
	prof: Dictionary,
	rarity: String,
	accent: Color,
	upg: int,
	is_fpp: bool,
	enable_light: bool
) -> void:
	var show_collar := (upg >= 1 or rarity == "Epic" or rarity == "Legendary")
	var show_aura := (upg >= 3 or rarity == "Legendary")
	var show_sparks := (upg >= 5 or rarity == "Legendary")
	if not show_collar and not show_aura and not show_sparks:
		return

	var kind: String = String(prof["kind"])
	if kind == "bow":
		return

	if show_collar:
		if _collar_mesh == null:
			_collar_mesh = TorusMesh.new()
			_collar_mesh.inner_radius = 0.022
			_collar_mesh.outer_radius = 0.032
			_collar_mesh.rings = 10
			_collar_mesh.ring_segments = 5
		var cmat := StandardMaterial3D.new()
		cmat.albedo_color = accent.lerp(Color.WHITE, 0.25)
		cmat.metallic = 0.88
		cmat.roughness = 0.22
		cmat.emission_enabled = true
		cmat.emission = accent
		cmat.emission_energy_multiplier = 0.45 + float(upg) * 0.14
		var collar := MeshInstance3D.new()
		collar.name = "TemperedRuneCollar"
		collar.mesh = _collar_mesh
		collar.material_override = cmat
		collar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		collar.position = Vector3(0.0, float(prof["collar_y"]), 0.0)
		model.add_child(collar)

	if show_aura:
		var aura_mesh := CylinderMesh.new()
		var r_top := 0.008 if (kind == "sword_small" or kind == "sword_great" or kind == "dagger") else float(prof["aura_rad"]) * 0.70
		aura_mesh.top_radius = r_top
		aura_mesh.bottom_radius = float(prof["aura_rad"])
		aura_mesh.height = float(prof["aura_len"])
		aura_mesh.radial_segments = 6
		aura_mesh.rings = 1
		var amat := StandardMaterial3D.new()
		amat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		amat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		amat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		amat.cull_mode = BaseMaterial3D.CULL_DISABLED
		amat.albedo_color = Color(accent.r, accent.g, accent.b, 0.10 + float(upg) * 0.020)
		var aura := MeshInstance3D.new()
		aura.name = "TemperedBladeAura"
		aura.mesh = aura_mesh
		aura.material_override = amat
		aura.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		aura.position = Vector3(0.0, float(prof["aura_y"]), 0.0)
		model.add_child(aura)

	if show_sparks:
		if _spark_mesh == null:
			_spark_mesh = SphereMesh.new()
			_spark_mesh.radius = 0.016
			_spark_mesh.height = 0.032
			_spark_mesh.radial_segments = 6
			_spark_mesh.rings = 3
		var smat := StandardMaterial3D.new()
		smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		smat.albedo_color = accent.lerp(Color.WHITE, 0.50)
		smat.emission_enabled = true
		smat.emission = accent
		smat.emission_energy_multiplier = 1.6
		var ay: float = float(prof["aura_y"])
		for sx in [-0.045, 0.045]:
			var sp := MeshInstance3D.new()
			sp.name = "RuneSpark"
			sp.mesh = _spark_mesh
			sp.material_override = smat
			sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			sp.position = Vector3(sx, ay + (0.10 if sx > 0.0 else -0.08), 0.0)
			model.add_child(sp)

	if enable_light and (upg >= 4 or rarity == "Legendary") and is_fpp:
		var wl := OmniLight3D.new()
		wl.name = "WeaponRuneLight"
		wl.light_color = accent
		wl.light_energy = 0.45 + float(upg) * 0.08
		wl.omni_range = 3.8
		wl.shadow_enabled = false
		wl.light_bake_mode = Light3D.BAKE_DISABLED
		wl.position = Vector3(0.0, float(prof["aura_y"]), 0.0)
		model.add_child(wl)


static func get_fp_armor_colors(armor_id: String) -> Dictionary:
	match armor_id:
		"leather_jerkin":
			return {"sleeve": Color(0.28, 0.22, 0.16), "glove": Color(0.42, 0.28, 0.18), "metallic": 0.05, "roughness": 0.72}
		"ironbark_mail":
			return {"sleeve": Color(0.34, 0.40, 0.46), "glove": Color(0.26, 0.24, 0.22), "metallic": 0.48, "roughness": 0.48}
		"knight_plate":
			return {"sleeve": Color(0.58, 0.62, 0.68), "glove": Color(0.48, 0.52, 0.58), "metallic": 0.78, "roughness": 0.34}
		"dark_knight":
			return {"sleeve": Color(0.18, 0.19, 0.22), "glove": Color(0.32, 0.12, 0.12), "metallic": 0.84, "roughness": 0.30}
		"grove_aegis":
			return {"sleeve": Color(0.76, 0.66, 0.36), "glove": Color(0.20, 0.24, 0.18), "metallic": 0.82, "roughness": 0.28}
		_:
			return {"sleeve": Color(0.24, 0.26, 0.28), "glove": Color(0.32, 0.22, 0.15), "metallic": 0.0, "roughness": 0.80}


static func _collect_meshes(node: Node, out: Array[MeshInstance3D]) -> void:
	if node == null:
		return
	if node is MeshInstance3D:
		out.append(node)
	for c in node.get_children():
		_collect_meshes(c, out)
