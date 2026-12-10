class_name CharacterVisualHelper
extends RefCounted

const UBC_DIR := "res://assets/characters/ubc/"
const OUTFIT_DIR := "res://assets/characters/outfits/"
const ARMOR_DIR := "res://assets/characters/armors/"
const ARMOR_TEX_DIR := "res://assets/textures/armor/"

const HAIR_PATHS := {
	"beard": UBC_DIR + "Hair_Beard.gltf",
	"long": UBC_DIR + "Hair_Long.gltf",
	"buns": UBC_DIR + "Hair_Buns.gltf",
	"buzzed": UBC_DIR + "Hair_Buzzed.gltf",
	"parted": UBC_DIR + "Hair_SimpleParted.gltf",
}

const LOOP_ANIMS: Array[String] = [
	"Idle_A", "Idle_B", "Idle_Loop", "Idle_Talking_Loop", "Idle_Torch_Loop",
	"Idle", "Idle_Talking", "Idle_Torch",
	"Idle_FoldArms_Loop", "Idle_FoldArms", "Idle_Lantern_Loop", "Idle_Lantern",
	"Idle_No_Loop", "Idle_No", "Idle_Rail_Loop", "Idle_Rail",
	"Idle_Shield_Loop", "Idle_Shield", "Idle_TalkingPhone_Loop", "Idle_TalkingPhone",
	"Walking_A", "Walking_Backwards", "Walk_Loop", "Walk_Formal_Loop", "Walk", "Walk_Formal",
	"Walk_Carry_Loop", "Walk_Carry",
	"Jog_Fwd_Loop", "Jog_Fwd", "Running_A", "Running_B", "Sprint_Loop", "Sprint",
	"Running_Strafe_Left", "Running_Strafe_Right",
	"Jump_Idle", "Jump_Loop", "NinjaJump_Idle_Loop", "NinjaJump_Idle",
	"Slide_Loop", "Slide", "TreeChopping_Loop", "TreeChopping",
	"Skeletons_Idle", "Skeletons_Walking", "Zombie_Idle_Loop", "Zombie_Idle",
	"Zombie_Walk_Fwd_Loop", "Zombie_Walk_Fwd",
	"Crouch_Idle_Loop", "Crouch_Fwd_Loop", "Crouch_Idle", "Crouch_Fwd",
	"Sword_Idle", "Idle_Sword",
]

static var _head_mesh_cache: Dictionary = {}
static var _mirrored_pauldron_cache: Dictionary = {}
static var _armor_tex_cache: Dictionary = {}


static func apply_loop_modes(anim_player: AnimationPlayer) -> void:
	if anim_player == null:
		return
	for an: StringName in anim_player.get_animation_list():
		var s := String(an)
		var anim := anim_player.get_animation(an)
		if anim != null:
			anim.loop_mode = Animation.LOOP_LINEAR if s in LOOP_ANIMS else Animation.LOOP_NONE


static func create_hand_attachment(skel: Skeleton3D, right_hand: bool = true) -> Node3D:
	if skel == null:
		return null
	var slot_name := "handslot.r" if right_hand else "handslot.l"
	if skel.find_bone(slot_name) != -1:
		var ba := BoneAttachment3D.new()
		ba.name = "HandSlotAttach" if right_hand else "OffHandSlotAttach"
		ba.bone_name = slot_name
		skel.add_child(ba)
		return ba

	var ual_bone := "hand_r" if right_hand else "hand_l"
	if skel.find_bone(ual_bone) != -1:
		var ba2 := BoneAttachment3D.new()
		ba2.name = "HandBoneAttach" if right_hand else "OffHandBoneAttach"
		ba2.bone_name = ual_bone
		skel.add_child(ba2)
		var grip := Node3D.new()
		grip.name = "WeaponGripPivot"
		grip.position = Vector3(-0.002 if right_hand else 0.002, 0.058, 0.010)
		grip.rotation_degrees = Vector3(76.0, 0.0, 0.0)
		grip.scale = Vector3.ONE
		ba2.add_child(grip)
		return grip

	return null


static func create_shield_attachment(skel: Skeleton3D) -> Node3D:
	if skel == null:
		return null
	if skel.find_bone("handslot.l") != -1:
		var ba := BoneAttachment3D.new()
		ba.name = "ShieldSlotAttach"
		ba.bone_name = "handslot.l"
		skel.add_child(ba)
		var sp := Node3D.new()
		sp.name = "ShieldMountPivot"
		sp.position = Vector3(-0.04, 0.0, 0.0)
		sp.rotation_degrees = Vector3(0.0, -90.0, 0.0)
		ba.add_child(sp)
		return sp

	if skel.find_bone("lowerarm_l") != -1:
		var ba2 := BoneAttachment3D.new()
		ba2.name = "ShieldForearmAttach"
		ba2.bone_name = "lowerarm_l"
		skel.add_child(ba2)
		var sp2 := Node3D.new()
		sp2.name = "ShieldMountPivot"
		sp2.position = Vector3(-0.082, 0.145, 0.015)
		sp2.basis = Basis(Vector3(0.0, 0.0, -1.0), Vector3(0.0, -1.0, 0.0), Vector3(-1.0, 0.0, 0.0))
		ba2.add_child(sp2)
		return sp2

	return create_hand_attachment(skel, false)


static func apply_medieval_ubc_appearance(model_root: Node3D, skel: Skeleton3D, role_id: String, armor_id: String = "adventurer_tunic") -> void:
	if model_root == null or skel == null:
		return
	_clear_outfit_parts(skel)

	var r := role_id.to_lower()
	var use_light_skin := r in ["elder_rowan", "blacksmith_garrick", "scout_lyra", "villager_m", "villager_f"]
	_tint_ubc_body_materials(model_root, r, use_light_skin)

	var spec := _resolve_outfit_spec(r, armor_id)
	var outfit_attached := _attach_fantasy_outfit(skel, spec, use_light_skin)
	if bool(spec.get("mirror_pauldron", false)):
		_attach_mirrored_pauldron_r(skel, spec)
	if outfit_attached:
		_slice_ubc_to_head_only(model_root, skel)

	var helm_attached := false
	var helm_path := String(spec.get("helm", ""))
	if helm_path != "":
		helm_attached = _attach_helm_mesh(
			skel,
			helm_path,
			spec.get("helm_scale", 0.92),
			spec.get("helm_offset", Vector3(0.0, -0.055, -0.012)) as Vector3,
			spec.get("helm_tint", Color.WHITE) as Color
		)

	var hair_key: String = "" if helm_attached else String(spec.get("hair", "buzzed"))
	var hair_col: Color = spec.get("hair_color", Color(0.16, 0.13, 0.12)) as Color
	if hair_key != "":
		_attach_hair_mesh(skel, hair_key, hair_col)
	if not helm_attached and bool(spec.get("beard", false)):
		_attach_hair_mesh(skel, "beard", hair_col)

	if bool(spec.get("with_cloak", false)):
		_attach_draped_cloak(
			skel,
			spec.get("cloak_color", Color(0.10, 0.11, 0.14)) as Color,
			spec.get("trim_color", Color(0.76, 0.62, 0.28)) as Color,
			String(spec.get("armor_tex", ""))
		)
	elif not outfit_attached:
		# Fallback primitive cloak/hood only if fantasy outfit files are unavailable
		_attach_medieval_cloak_and_hood(
			skel,
			spec.get("cloak_color", Color(0.14, 0.14, 0.16)) as Color,
			Color(0.28, 0.24, 0.20),
			spec.get("trim_color", Color(0.60, 0.48, 0.24)) as Color,
			bool(spec.get("fallback_hood", false)),
			true
		)


static func _clear_outfit_parts(skel: Skeleton3D) -> void:
	for ch in skel.get_children():
		if ch.has_meta("ubc_outfit_part"):
			skel.remove_child(ch)
			ch.queue_free()


static func _resolve_outfit_spec(role_lower: String, armor_id: String) -> Dictionary:
	match role_lower:
		"assassin", "player", "rogue", "rogue_hooded":
			match armor_id:
				"leather_jerkin":
					return {
						"outfit": OUTFIT_DIR + "Male_Ranger.gltf",
						"extras": [],
						"tex_override": OUTFIT_DIR + "T_Ranger_BaseColor.png",
						"armor_tex": "Leather034C",
						"tint": Color(0.88, 0.86, 0.84),
						"metallic_boost": 0.0,
						"roughness_override": -1.0,
						"hair": "buzzed",
						"hair_color": Color(0.14, 0.12, 0.11),
						"with_cloak": false,
						"fallback_hood": true,
					}
				"ironbark_mail":
					return {
						"outfit": OUTFIT_DIR + "Male_Ranger.gltf",
						"extras": [OUTFIT_DIR + "Male_Ranger_Acc_Pauldron.gltf"],
						"mirror_pauldron": true,
						"tex_override": OUTFIT_DIR + "T_Ranger_3_BaseColor.png",
						"armor_tex": "Chainmail004",
						"tint": Color(0.76, 0.82, 0.90),
						"metallic_boost": 0.42,
						"roughness_override": 0.46,
						"helm": ARMOR_DIR + "dwarven-helmet-hammered.glb",
						"helm_scale": 0.68,
						"helm_offset": Vector3(0.0, -0.055, -0.016),
						"helm_tint": Color(0.88, 0.92, 0.96),
						"hair": "buzzed",
						"hair_color": Color(0.14, 0.12, 0.11),
						"with_cloak": false,
						"fallback_hood": true,
					}
				"knight_plate":
					return {
						"outfit": ARMOR_DIR + "ubc_armor_knight.gltf",
						"extras": [],
						"mirror_pauldron": false,
						"pbr_primary": "Metal055A",
						"pbr_trim": "Metal046B",
						"pbr_under": "Chainmail004",
						"armor_tex": "Metal055A",
						"tint": Color(0.92, 0.96, 1.02),
						"trim_tint": Color(0.96, 0.86, 0.56),
						"under_tint": Color(0.42, 0.44, 0.48),
						"metallic_boost": 0.78,
						"roughness_override": 0.34,
						"helm": ARMOR_DIR + "knight-great-helm.glb",
						"helm_scale": Vector3(0.94, 0.94, 0.94),
						"helm_offset": Vector3(0.0, -0.058, -0.012),
						"helm_tint": Color(0.95, 0.97, 1.02),
						"hair": "buzzed",
						"hair_color": Color(0.14, 0.12, 0.11),
						"with_cloak": true,
						"cloak_color": Color(0.15, 0.16, 0.22),
						"trim_color": Color(0.76, 0.78, 0.84),
						"fallback_hood": true,
					}
				"dark_knight":
					return {
						"outfit": ARMOR_DIR + "ubc_armor_dark_knight.gltf",
						"extras": [],
						"mirror_pauldron": false,
						"pbr_primary": "Metal055A",
						"pbr_trim": "Metal055A",
						"pbr_under": "Chainmail004",
						"armor_tex": "Metal055A",
						"tint": Color(0.28, 0.29, 0.34),
						"trim_tint": Color(0.82, 0.20, 0.18),
						"trim_emission": Color(0.65, 0.08, 0.05),
						"under_tint": Color(0.22, 0.22, 0.25),
						"metallic_boost": 0.84,
						"roughness_override": 0.30,
						"helm": ARMOR_DIR + "warlord-draconic-helm.glb",
						"helm_scale": Vector3(0.98, 0.84, 1.48),
						"helm_offset": Vector3(0.0, -0.068, 0.008),
						"helm_tint": Color(0.62, 0.56, 0.60),
						"hair": "buzzed",
						"hair_color": Color(0.14, 0.12, 0.11),
						"with_cloak": true,
						"cloak_color": Color(0.12, 0.05, 0.06),
						"trim_color": Color(0.66, 0.16, 0.14),
						"fallback_hood": true,
					}
				"grove_aegis":
					return {
						"outfit": ARMOR_DIR + "ubc_armor_ancient_guardian.gltf",
						"extras": [],
						"mirror_pauldron": false,
						"pbr_primary": "Metal046B",
						"pbr_trim": "Metal046B",
						"pbr_under": "Chainmail004",
						"armor_tex": "Metal046B",
						"tint": Color(1.02, 0.88, 0.54),
						"trim_tint": Color(0.32, 0.86, 0.80),
						"trim_emission": Color(0.10, 0.58, 0.54),
						"under_tint": Color(0.34, 0.36, 0.32),
						"metallic_boost": 0.82,
						"roughness_override": 0.28,
						"helm": ARMOR_DIR + "dwarven-helmet-hammered.glb",
						"helm_scale": Vector3(0.74, 0.74, 0.74),
						"helm_offset": Vector3(0.0, -0.068, -0.012),
						"helm_tint": Color(1.06, 0.90, 0.54),
						"hair": "buzzed",
						"hair_color": Color(0.14, 0.12, 0.11),
						"with_cloak": true,
						"cloak_color": Color(0.10, 0.16, 0.13),
						"trim_color": Color(0.96, 0.78, 0.26),
						"fallback_hood": true,
					}
				_:
					# Starter "adventurer_tunic": weathered Peasant traveler tunic + Ranger dark hood
					return {
						"outfit": OUTFIT_DIR + "Male_Peasant.gltf",
						"extras": [OUTFIT_DIR + "Male_Ranger_Head_Hood.gltf"],
						"tex_override": OUTFIT_DIR + "T_Peasant_BaseColor.png",
						"tint": Color(0.68, 0.66, 0.68),
						"metallic_boost": 0.0,
						"roughness_override": -1.0,
						"hair": "buzzed",
						"hair_color": Color(0.14, 0.12, 0.11),
						"with_cloak": false,
						"fallback_hood": true,
					}
		"elder_rowan":
			return {
				"outfit": OUTFIT_DIR + "Male_Peasant.gltf",
				"extras": [],
				"tex_override": OUTFIT_DIR + "T_Peasant_2_BaseColor.png",
				"tint": Color(0.84, 0.88, 0.96),
				"metallic_boost": 0.0,
				"roughness_override": -1.0,
				"hair": "parted",
				"hair_color": Color(0.84, 0.84, 0.86),
				"beard": true,
				"with_cloak": true,
				"cloak_color": Color(0.20, 0.26, 0.34),
				"trim_color": Color(0.86, 0.72, 0.28),
			}
		"blacksmith_garrick":
			return {
				"outfit": OUTFIT_DIR + "Male_Peasant.gltf",
				"extras": [],
				"tex_override": OUTFIT_DIR + "T_Peasant_BaseColor.png",
				"tint": Color(0.84, 0.76, 0.70),
				"metallic_boost": 0.12,
				"roughness_override": -1.0,
				"hair": "buzzed",
				"hair_color": Color(0.24, 0.16, 0.11),
				"beard": true,
				"with_cloak": false,
			}
		"scout_lyra":
			return {
				"outfit": OUTFIT_DIR + "Female_Ranger.gltf",
				"extras": [],
				"tex_override": OUTFIT_DIR + "T_Ranger_BaseColor.png",
				"tint": Color(0.86, 0.94, 0.88),
				"metallic_boost": 0.0,
				"roughness_override": -1.0,
				"hair": "long",
				"hair_color": Color(0.32, 0.20, 0.12),
				"with_cloak": false,
			}
		"villager_f":
			return {
				"outfit": OUTFIT_DIR + "Female_Peasant.gltf",
				"extras": [],
				"tex_override": OUTFIT_DIR + "T_Peasant_2_BaseColor.png",
				"tint": Color(0.92, 0.88, 0.84),
				"metallic_boost": 0.0,
				"roughness_override": -1.0,
				"hair": "buns",
				"hair_color": Color(0.30, 0.20, 0.14),
				"with_cloak": false,
			}
		_:
			return {
				"outfit": OUTFIT_DIR + "Male_Peasant.gltf",
				"extras": [],
				"tex_override": OUTFIT_DIR + "T_Peasant_BaseColor.png",
				"tint": Color(0.86, 0.84, 0.80),
				"metallic_boost": 0.0,
				"roughness_override": -1.0,
				"hair": "parted",
				"hair_color": Color(0.24, 0.18, 0.13),
				"with_cloak": false,
			}


static func _load_scene_instance(path: String) -> Node3D:
	if path == "":
		return null
	if ResourceLoader.exists(path):
		var packed := load(path) as PackedScene
		if packed != null:
			return packed.instantiate() as Node3D
	var abs_p := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(abs_p) and (path.ends_with(".gltf") or path.ends_with(".glb")):
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		if doc.append_from_file(abs_p, state) == OK:
			return doc.generate_scene(state) as Node3D
	return null


static func _apply_pbr_armor_maps(mat: StandardMaterial3D, tex_prefix: String, uv_scale: float = 2.4) -> void:
	if mat == null or tex_prefix == "":
		return
	var col_t := _load_armor_tex(tex_prefix + "_1K-JPG_Color.jpg")
	var nrm_t := _load_armor_tex(tex_prefix + "_1K-JPG_NormalGL.jpg")
	var rgh_t := _load_armor_tex(tex_prefix + "_1K-JPG_Roughness.jpg")
	var met_t := _load_armor_tex(tex_prefix + "_1K-JPG_Metalness.jpg")
	if col_t != null:
		mat.albedo_texture = col_t
	if nrm_t != null:
		mat.normal_enabled = true
		mat.normal_texture = nrm_t
	if rgh_t != null:
		mat.roughness_texture = rgh_t
		mat.roughness = 1.0
	if met_t != null:
		mat.metallic_texture = met_t
		mat.metallic = 1.0
	mat.uv1_scale = Vector3(uv_scale, uv_scale, 1.0)


static func _attach_fantasy_outfit(skel: Skeleton3D, spec: Dictionary, use_light_skin: bool) -> bool:
	var outfit_paths: Array[String] = []
	var main_p := String(spec.get("outfit", ""))
	if main_p != "":
		outfit_paths.append(main_p)
	var extras_v: Variant = spec.get("extras", [])
	if extras_v is Array:
		for ep_v in (extras_v as Array):
			var ep := String(ep_v)
			if ep != "" and not outfit_paths.has(ep):
				outfit_paths.append(ep)

	var tex_override := String(spec.get("tex_override", ""))
	var tint: Color = spec.get("tint", Color.WHITE) as Color
	var trim_tint: Color = spec.get("trim_tint", tint) as Color
	var under_tint: Color = spec.get("under_tint", Color(0.38, 0.40, 0.44)) as Color
	var pbr_primary := String(spec.get("pbr_primary", ""))
	var pbr_trim := String(spec.get("pbr_trim", ""))
	var pbr_under := String(spec.get("pbr_under", ""))
	var has_trim_em: bool = spec.has("trim_emission")
	var trim_em: Color = spec.get("trim_emission", Color.BLACK) as Color
	var met_boost: float = float(spec.get("metallic_boost", 0.0))
	var rough_ovr: float = float(spec.get("roughness_override", -1.0))

	var attached_count := 0
	var seen_mesh_names: Dictionary = {}
	for path in outfit_paths:
		var inst := _load_scene_instance(path)
		if inst == null:
			continue
		var meshes: Array[MeshInstance3D] = []
		_collect_meshes(inst, meshes)
		for src_mi in meshes:
			if src_mi.mesh == null or seen_mesh_names.has(src_mi.name):
				continue
			seen_mesh_names[src_mi.name] = true
			var new_mi := MeshInstance3D.new()
			new_mi.name = "Outfit_" + src_mi.name
			new_mi.mesh = src_mi.mesh
			if src_mi.skin != null:
				var dup_skin := src_mi.skin.duplicate(true) as Skin
				for bi in dup_skin.get_bind_count():
					var bname := dup_skin.get_bind_name(bi)
					if bname != "":
						var tb := skel.find_bone(bname)
						if tb != -1:
							dup_skin.set_bind_bone(bi, tb)
				new_mi.skin = dup_skin
			new_mi.set_meta("ubc_outfit_part", true)
			for s in new_mi.mesh.get_surface_count():
				var mat := src_mi.get_active_material(s)
				var mname := mat.resource_name if mat != null else ""
				if mname in ["Mat_Armor_Primary", "Mat_Armor_Trim", "Mat_Armor_Under"]:
					var pbr := StandardMaterial3D.new()
					if mname == "Mat_Armor_Primary":
						_apply_pbr_armor_maps(pbr, pbr_primary, 2.2)
						pbr.albedo_color = tint
						pbr.metallic = clampf(maxf(pbr.metallic, met_boost), 0.0, 0.92)
						if rough_ovr >= 0.0:
							pbr.roughness = rough_ovr
					elif mname == "Mat_Armor_Trim":
						_apply_pbr_armor_maps(pbr, pbr_trim, 2.6)
						pbr.albedo_color = trim_tint
						pbr.metallic = clampf(maxf(pbr.metallic, met_boost), 0.0, 0.95)
						if rough_ovr >= 0.0:
							pbr.roughness = maxf(0.22, rough_ovr - 0.06)
						if has_trim_em:
							pbr.emission_enabled = true
							pbr.emission = trim_em
							pbr.emission_energy_multiplier = 1.45
					else:
						_apply_pbr_armor_maps(pbr, pbr_under, 4.5)
						pbr.albedo_color = under_tint
						pbr.metallic = 0.52
						pbr.roughness = 0.56
					new_mi.set_surface_override_material(s, pbr)
				elif mat is BaseMaterial3D:
					var d := mat.duplicate(false) as BaseMaterial3D
					var tpath := d.albedo_texture.resource_path if d.albedo_texture != null else ""
					var is_skin_surf := tpath.contains("Regular_") or mname.contains("Regular")
					if is_skin_surf:
						if use_light_skin:
							d.albedo_color = Color(1.25, 1.15, 1.08)
					else:
						if tex_override != "" and ResourceLoader.exists(tex_override) and (tpath.contains("Peasant") or tpath.contains("Ranger") or tpath == ""):
							d.albedo_texture = load(tex_override) as Texture2D
						d.albedo_color = tint
						if met_boost > 0.0:
							d.metallic = clampf(d.metallic + met_boost, 0.0, 0.92)
						if rough_ovr >= 0.0:
							d.roughness = rough_ovr
					new_mi.set_surface_override_material(s, d)
			skel.add_child(new_mi)
			new_mi.skeleton = NodePath("..")
			attached_count += 1
		inst.free()
	return attached_count > 0


static func _slice_ubc_to_head_only(model_root: Node, skel: Skeleton3D) -> void:
	var head_b := skel.find_bone("Head")
	var neck_b := skel.find_bone("neck_01")
	if head_b == -1 or neck_b == -1:
		return
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(model_root, meshes)
	for mi in meshes:
		if mi.has_meta("ubc_outfit_part") or mi.mesh == null or mi.skin == null:
			continue
		var nlow := mi.name.to_lower()
		if nlow.contains("eye") or nlow.contains("face") or nlow.contains("brow"):
			# Separate Eyebrows / Eyes meshes (note: Superhero_Male names Eyebrows="Face", Eyes="Face.001")
			if mi.mesh.get_surface_count() > 0 and mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size() < 1500:
				continue
		var orig_mesh: Mesh = mi.get_meta("orig_fullbody_mesh") if mi.has_meta("orig_fullbody_mesh") else mi.mesh
		if not mi.has_meta("orig_fullbody_mesh"):
			mi.set_meta("orig_fullbody_mesh", orig_mesh)
		var cache_key := "%d_%d_%d" % [orig_mesh.get_instance_id(), head_b, neck_b]
		if _head_mesh_cache.has(cache_key):
			mi.mesh = _head_mesh_cache[cache_key] as Mesh
			continue
		var sliced := _build_head_only_array_mesh(orig_mesh, mi.skin, head_b, neck_b)
		if sliced != null:
			_head_mesh_cache[cache_key] = sliced
			mi.mesh = sliced


static func _build_head_only_array_mesh(src_mesh: Mesh, skin: Skin, head_b: int, neck_b: int) -> ArrayMesh:
	var head_bind := -1
	var neck_bind := -1
	for bi in skin.get_bind_count():
		var bb := skin.get_bind_bone(bi)
		var bn := skin.get_bind_name(bi)
		if bb == head_b or bn == "Head":
			head_bind = bi
		elif bb == neck_b or bn == "neck_01":
			neck_bind = bi
	if head_bind == -1 and neck_bind == -1:
		return null

	var out_mesh := ArrayMesh.new()
	var added_surf := false
	for s in src_mesh.get_surface_count():
		var arr := src_mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
		var wgts: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
		if verts.is_empty() or idx.is_empty() or bones.is_empty() or wgts.is_empty():
			continue
		var bone_stride := bones.size() / verts.size()
		var keep_v: Array[bool] = []
		keep_v.resize(verts.size())
		for vi in verts.size():
			var is_head := false
			for k in bone_stride:
				var b_id := bones[vi * bone_stride + k]
				var w := wgts[vi * bone_stride + k]
				if (b_id == head_bind or b_id == neck_bind) and w > 0.15:
					is_head = true
					break
			keep_v[vi] = is_head

		var new_idx := PackedInt32Array()
		for ti in range(0, idx.size(), 3):
			var i0 := idx[ti]
			var i1 := idx[ti + 1]
			var i2 := idx[ti + 2]
			if keep_v[i0] and keep_v[i1] and keep_v[i2]:
				new_idx.append(i0)
				new_idx.append(i1)
				new_idx.append(i2)
		if new_idx.is_empty():
			continue

		var new_arr := arr.duplicate()
		new_arr[Mesh.ARRAY_INDEX] = new_idx
		out_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, new_arr)
		var mat := src_mesh.surface_get_material(s)
		if mat != null:
			out_mesh.surface_set_material(out_mesh.get_surface_count() - 1, mat)
		added_surf = true
	return out_mesh if added_surf else null


static func _tint_ubc_body_materials(root: Node, role_id: String, use_light_skin: bool) -> void:
	var light_m_path := UBC_DIR + "T_Superhero_Male_Ligh.png"
	var light_f_path := UBC_DIR + "T_Superhero_Female_Light_BaseColor.png"
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(root, meshes)
	for mi in meshes:
		if mi.has_meta("ubc_outfit_part") or mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var mat := mi.get_active_material(s)
			if not (mat is BaseMaterial3D):
				continue
			var dup := mat.duplicate(false) as BaseMaterial3D
			var tex := dup.albedo_texture
			var tex_name := tex.resource_path if tex != null else ""
			if use_light_skin:
				if tex_name.contains("Female") and ResourceLoader.exists(light_f_path):
					dup.albedo_texture = load(light_f_path) as Texture2D
				elif tex_name.contains("Male") and ResourceLoader.exists(light_m_path):
					dup.albedo_texture = load(light_m_path) as Texture2D
			if tex_name.contains("Superhero"):
				match role_id:
					"assassin", "player":
						dup.albedo_color = Color(0.84, 0.84, 0.86)
					"elder_rowan":
						dup.albedo_color = Color(0.92, 0.90, 0.90)
					"blacksmith_garrick":
						dup.albedo_color = Color(0.94, 0.88, 0.84)
					"scout_lyra":
						dup.albedo_color = Color(0.94, 0.92, 0.90)
			mi.set_surface_override_material(s, dup)


static func _attach_hair_mesh(skel: Skeleton3D, hair_key: String, tint: Color) -> void:
	var hp := String(HAIR_PATHS.get(hair_key, ""))
	if hp == "" or not ResourceLoader.exists(hp):
		return
	var packed := load(hp) as PackedScene
	if packed == null:
		return
	var inst := packed.instantiate()
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(inst, meshes)
	for src_mi in meshes:
		if src_mi.mesh == null:
			continue
		var new_mi := MeshInstance3D.new()
		new_mi.name = "Hair_" + hair_key
		new_mi.mesh = src_mi.mesh
		if src_mi.skin != null:
			new_mi.skin = src_mi.skin
		new_mi.set_meta("ubc_outfit_part", true)
		for s in new_mi.mesh.get_surface_count():
			var mat := src_mi.get_active_material(s)
			if mat is BaseMaterial3D:
				var d := mat.duplicate(false) as BaseMaterial3D
				d.albedo_color = tint
				new_mi.set_surface_override_material(s, d)
		skel.add_child(new_mi)
		new_mi.skeleton = NodePath("..")
	inst.free()


static func _load_armor_tex(fname: String) -> Texture2D:
	if fname == "":
		return null
	if _armor_tex_cache.has(fname):
		return _armor_tex_cache[fname] as Texture2D
	var rp := ARMOR_TEX_DIR + fname
	var tex: Texture2D = null
	if ResourceLoader.exists(rp):
		tex = load(rp) as Texture2D
	else:
		var abs_p := ProjectSettings.globalize_path(rp)
		if FileAccess.file_exists(abs_p):
			var img := Image.load_from_file(abs_p)
			if img != null and not img.is_empty():
				tex = ImageTexture.create_from_image(img)
	_armor_tex_cache[fname] = tex
	return tex


static func _attach_helm_mesh(skel: Skeleton3D, helm_path: String, helm_scale: Variant, helm_offset: Vector3, tint: Color, bone_name: String = "Head") -> bool:
	if skel == null or helm_path == "" or skel.find_bone(bone_name) == -1:
		return false
	var helm_inst := _load_scene_instance(helm_path)
	if helm_inst == null:
		return false
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(helm_inst, meshes)
	for mi in meshes:
		if mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var mat := mi.get_active_material(s)
			if mat is BaseMaterial3D:
				var d := mat.duplicate(false) as BaseMaterial3D
				d.albedo_color = d.albedo_color * tint
				mi.set_surface_override_material(s, d)

	var hd_att := BoneAttachment3D.new()
	hd_att.name = "MedievalHelmAttach"
	hd_att.bone_name = bone_name
	hd_att.set_meta("ubc_outfit_part", true)
	skel.add_child(hd_att)

	helm_inst.scale = (helm_scale as Vector3) if (helm_scale is Vector3) else (Vector3.ONE * float(helm_scale))
	helm_inst.position = helm_offset
	hd_att.add_child(helm_inst)
	return true


static func apply_elite_enemy_armor(model_root: Node3D, skel: Skeleton3D, armor_style: String) -> void:
	if model_root == null or skel == null or armor_style == "":
		return
	var kn := _load_scene_instance("res://assets/heroes/Knight.glb")
	if kn == null:
		return

	var tex_prefix := "Metal055A"
	var body_tint := Color(0.92, 0.96, 1.04)
	var cape_tint := Color(0.18, 0.22, 0.34)
	var helm_path := ARMOR_DIR + "knight-great-helm.glb"
	var helm_scale := Vector3(3.4, 3.2, 3.4)
	var helm_offset := Vector3(0.0, -0.05, 0.0)
	var helm_tint := Color(0.94, 0.96, 1.02)
	var hide_skull := true
	var em_col := Color.BLACK

	match armor_style:
		"dark_knight":
			tex_prefix = "Metal055A"
			body_tint = Color(0.28, 0.28, 0.33)
			cape_tint = Color(0.32, 0.08, 0.08)
			helm_path = ARMOR_DIR + "warlord-draconic-helm.glb"
			helm_scale = Vector3(3.3, 2.7, 4.9)
			helm_offset = Vector3(0.0, -0.08, 0.02)
			helm_tint = Color(0.55, 0.50, 0.56)
			em_col = Color(0.38, 0.04, 0.03)
		"ancient_guardian":
			tex_prefix = "Metal046B"
			body_tint = Color(1.04, 0.88, 0.52)
			cape_tint = Color(0.14, 0.28, 0.22)
			helm_path = ARMOR_DIR + "dwarven-helmet-hammered.glb"
			helm_scale = Vector3(2.5, 2.5, 2.5)
			helm_offset = Vector3(0.0, -0.05, -0.03)
			helm_tint = Color(1.06, 0.90, 0.54)
			hide_skull = false
			em_col = Color(0.05, 0.28, 0.26)

	var base_meshes: Array[MeshInstance3D] = []
	_collect_meshes(model_root, base_meshes)
	for bmi in base_meshes:
		var bn := bmi.name
		if bn.ends_with("_Body") or bn.ends_with("_ArmLeft") or bn.ends_with("_ArmRight") or bn.ends_with("_LegLeft") or bn.ends_with("_LegRight") or bn.ends_with("_Helmet") or bn.ends_with("_Cloak"):
			bmi.visible = false
		elif hide_skull and (bn.ends_with("_Head") or bn.ends_with("_Jaw") or bn.ends_with("_Eyes")):
			bmi.visible = false

	var kn_meshes: Array[MeshInstance3D] = []
	_collect_meshes(kn, kn_meshes)
	for km in kn_meshes:
		if km.mesh == null or not (km.name in ["Knight_Body", "Knight_ArmLeft", "Knight_ArmRight", "Knight_LegLeft", "Knight_LegRight", "Knight_Cape"]):
			continue
		var new_mi := MeshInstance3D.new()
		new_mi.name = "Elite_" + km.name
		new_mi.mesh = km.mesh
		if km.skin != null:
			var dup_skin := km.skin.duplicate(true) as Skin
			for bi in dup_skin.get_bind_count():
				var bname := dup_skin.get_bind_name(bi)
				var tb := skel.find_bone(bname)
				if tb != -1:
					dup_skin.set_bind_bone(bi, tb)
			new_mi.skin = dup_skin
		new_mi.set_meta("ubc_outfit_part", true)
		var is_cape := (km.name == "Knight_Cape")
		for s in new_mi.mesh.get_surface_count():
			var pbr := StandardMaterial3D.new()
			if is_cape:
				pbr.albedo_color = cape_tint
				pbr.roughness = 0.88
				pbr.metallic = 0.08
			else:
				_apply_pbr_armor_maps(pbr, tex_prefix, 2.0)
				pbr.albedo_color = body_tint
				pbr.metallic = 0.84
				pbr.roughness = 0.32
				if em_col != Color.BLACK:
					pbr.emission_enabled = true
					pbr.emission = em_col
					pbr.emission_energy_multiplier = 0.65
			new_mi.set_surface_override_material(s, pbr)
		skel.add_child(new_mi)
		new_mi.skeleton = NodePath("..")
	kn.free()

	if skel.find_bone("head") != -1:
		_attach_helm_mesh(skel, helm_path, helm_scale, helm_offset, helm_tint, "head")



static func _attach_mirrored_pauldron_r(skel: Skeleton3D, spec: Dictionary) -> void:
	var ppath := OUTFIT_DIR + "Male_Ranger_Acc_Pauldron.gltf"
	if skel == null or not ResourceLoader.exists(ppath):
		return
	var packed := load(ppath) as PackedScene
	if packed == null:
		return
	var inst := packed.instantiate()
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(inst, meshes)
	var tex_override := String(spec.get("tex_override", ""))
	var tint: Color = spec.get("tint", Color.WHITE) as Color
	var met_boost: float = float(spec.get("metallic_boost", 0.0))
	var rough_ovr: float = float(spec.get("roughness_override", -1.0))

	for src_mi in meshes:
		if src_mi.mesh == null or src_mi.skin == null:
			continue
		var cache_key := "%d_pauldron_r" % src_mi.mesh.get_instance_id()
		var mirrored_mesh: ArrayMesh = null
		if _mirrored_pauldron_cache.has(cache_key):
			mirrored_mesh = _mirrored_pauldron_cache[cache_key] as ArrayMesh
		else:
			var bind_remap: Dictionary = {}
			var name_to_bind: Dictionary = {}
			for bi in src_mi.skin.get_bind_count():
				var bname := String(src_mi.skin.get_bind_name(bi))
				if bname == "":
					var bidx := src_mi.skin.get_bind_bone(bi)
					if bidx >= 0 and bidx < skel.get_bone_count():
						bname = skel.get_bone_name(bidx)
				if bname != "":
					name_to_bind[bname] = bi
			for bname_k: String in name_to_bind.keys():
				var swapped := bname_k
				if bname_k.ends_with("_l"):
					swapped = bname_k.substr(0, bname_k.length() - 2) + "_r"
				elif bname_k.ends_with("_r"):
					swapped = bname_k.substr(0, bname_k.length() - 2) + "_l"
				if swapped != bname_k and name_to_bind.has(swapped):
					bind_remap[int(name_to_bind[bname_k])] = int(name_to_bind[swapped])

			mirrored_mesh = ArrayMesh.new()
			for s in src_mi.mesh.get_surface_count():
				var arr := src_mi.mesh.surface_get_arrays(s)
				var vs: PackedVector3Array = (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate()
				var idx: PackedInt32Array = (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).duplicate()
				for i in vs.size():
					vs[i] = Vector3(-vs[i].x, vs[i].y, vs[i].z)
				arr[Mesh.ARRAY_VERTEX] = vs
				if arr[Mesh.ARRAY_NORMAL] != null:
					var ns: PackedVector3Array = (arr[Mesh.ARRAY_NORMAL] as PackedVector3Array).duplicate()
					for i in ns.size():
						ns[i] = Vector3(-ns[i].x, ns[i].y, ns[i].z)
					arr[Mesh.ARRAY_NORMAL] = ns
				if arr[Mesh.ARRAY_BONES] != null:
					var bns: PackedInt32Array = (arr[Mesh.ARRAY_BONES] as PackedInt32Array).duplicate()
					for i in bns.size():
						if bind_remap.has(bns[i]):
							bns[i] = int(bind_remap[bns[i]])
					arr[Mesh.ARRAY_BONES] = bns
				if not idx.is_empty():
					for ti in range(0, idx.size(), 3):
						var tmp := idx[ti + 1]
						idx[ti + 1] = idx[ti + 2]
						idx[ti + 2] = tmp
					arr[Mesh.ARRAY_INDEX] = idx
				mirrored_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
				var smat := src_mi.mesh.surface_get_material(s)
				if smat != null:
					mirrored_mesh.surface_set_material(mirrored_mesh.get_surface_count() - 1, smat)
			_mirrored_pauldron_cache[cache_key] = mirrored_mesh

		var new_mi := MeshInstance3D.new()
		new_mi.name = "Outfit_" + src_mi.name + "_R"
		new_mi.mesh = mirrored_mesh
		new_mi.skin = src_mi.skin
		new_mi.set_meta("ubc_outfit_part", true)
		for s in new_mi.mesh.get_surface_count():
			var mat := src_mi.get_active_material(s)
			if mat is BaseMaterial3D:
				var d := mat.duplicate(false) as BaseMaterial3D
				if tex_override != "" and ResourceLoader.exists(tex_override):
					d.albedo_texture = load(tex_override) as Texture2D
				d.albedo_color = tint
				if met_boost > 0.0:
					d.metallic = clampf(d.metallic + met_boost, 0.0, 0.92)
				if rough_ovr >= 0.0:
					d.roughness = rough_ovr
				new_mi.set_surface_override_material(s, d)
		skel.add_child(new_mi)
		new_mi.skeleton = NodePath("..")
	inst.free()


static func _attach_draped_cloak(skel: Skeleton3D, cloth_col: Color, trim_col: Color, armor_tex: String = "") -> void:
	if skel.find_bone("spine_03") == -1:
		return
	var cloth_mat := StandardMaterial3D.new()
	cloth_mat.albedo_color = cloth_col
	cloth_mat.roughness = 0.90

	var trim_mat := StandardMaterial3D.new()
	trim_mat.albedo_color = trim_col
	trim_mat.roughness = 0.42
	trim_mat.metallic = 0.65
	if armor_tex != "":
		_apply_pbr_armor_maps(trim_mat, armor_tex, 1.0)

	var sp_att := BoneAttachment3D.new()
	sp_att.name = "MedievalCloakAttach"
	sp_att.bone_name = "spine_03"
	sp_att.set_meta("ubc_outfit_part", true)
	skel.add_child(sp_att)

	var clasp := MeshInstance3D.new()
	var clm := BoxMesh.new()
	clm.size = Vector3(0.24, 0.05, 0.06)
	clasp.mesh = clm
	clasp.material_override = trim_mat
	clasp.position = Vector3(0.0, 0.15, 0.13)
	sp_att.add_child(clasp)

	var cape := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(0.46, 0.032, 0.88)
	cape.mesh = cm
	cape.material_override = cloth_mat
	cape.position = Vector3(0.0, -0.22, -0.18)
	cape.rotation_degrees = Vector3(76.0, 0.0, 0.0)
	sp_att.add_child(cape)


static func _attach_medieval_cloak_and_hood(
	skel: Skeleton3D,
	cloth_col: Color,
	armor_col: Color,
	trim_col: Color,
	with_hood: bool,
	with_cape: bool
) -> void:
	var cloth_mat := StandardMaterial3D.new()
	cloth_mat.albedo_color = cloth_col
	cloth_mat.roughness = 0.90

	var armor_mat := StandardMaterial3D.new()
	armor_mat.albedo_color = armor_col
	armor_mat.roughness = 0.62
	armor_mat.metallic = 0.35

	var trim_mat := StandardMaterial3D.new()
	trim_mat.albedo_color = trim_col
	trim_mat.roughness = 0.42
	trim_mat.metallic = 0.65

	if skel.find_bone("pelvis") != -1:
		var pel_att := BoneAttachment3D.new()
		pel_att.name = "MedievalBeltAttach"
		pel_att.bone_name = "pelvis"
		pel_att.set_meta("ubc_outfit_part", true)
		skel.add_child(pel_att)

		var belt := MeshInstance3D.new()
		var bm := CylinderMesh.new()
		bm.top_radius = 0.175
		bm.bottom_radius = 0.185
		bm.height = 0.11
		bm.radial_segments = 12
		belt.mesh = bm
		belt.material_override = armor_mat
		belt.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		belt.position = Vector3(0.0, 0.03, 0.02)
		pel_att.add_child(belt)

		var buckle := MeshInstance3D.new()
		var bkm := BoxMesh.new()
		bkm.size = Vector3(0.075, 0.065, 0.04)
		buckle.mesh = bkm
		buckle.material_override = trim_mat
		buckle.position = Vector3(0.0, 0.05, 0.175)
		pel_att.add_child(buckle)

	if skel.find_bone("spine_03") != -1 and with_cape:
		_attach_draped_cloak(skel, cloth_col, trim_col)

	if with_hood and skel.find_bone("Head") != -1:
		var hd_att := BoneAttachment3D.new()
		hd_att.name = "MedievalHoodAttach"
		hd_att.bone_name = "Head"
		hd_att.set_meta("ubc_outfit_part", true)
		skel.add_child(hd_att)

		var hood := MeshInstance3D.new()
		var hm := SphereMesh.new()
		hm.radius = 0.148
		hm.height = 0.28
		hm.radial_segments = 12
		hm.rings = 6
		hood.mesh = hm
		hood.material_override = cloth_mat
		hood.position = Vector3(0.0, 0.085, -0.025)
		hd_att.add_child(hood)


static func _collect_meshes(node: Node, out: Array[MeshInstance3D]) -> void:
	if node == null:
		return
	if node is MeshInstance3D:
		out.append(node)
	for c in node.get_children():
		_collect_meshes(c, out)
