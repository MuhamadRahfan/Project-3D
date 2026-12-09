class_name CharacterVisualHelper
extends RefCounted

const UBC_DIR := "res://assets/characters/ubc/"
const OUTFIT_DIR := "res://assets/characters/outfits/"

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
		ba.name = "HandSlotAttach"
		ba.bone_name = slot_name
		skel.add_child(ba)
		return ba

	var ual_bone := "hand_r" if right_hand else "hand_l"
	if skel.find_bone(ual_bone) != -1:
		var ba2 := BoneAttachment3D.new()
		ba2.name = "HandBoneAttach"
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


static func apply_medieval_ubc_appearance(model_root: Node3D, skel: Skeleton3D, role_id: String, armor_id: String = "adventurer_tunic") -> void:
	if model_root == null or skel == null:
		return
	_clear_outfit_parts(skel)

	var r := role_id.to_lower()
	var use_light_skin := r in ["elder_rowan", "blacksmith_garrick", "scout_lyra", "villager_m", "villager_f"]
	_tint_ubc_body_materials(model_root, r, use_light_skin)

	var spec := _resolve_outfit_spec(r, armor_id)
	var outfit_attached := _attach_fantasy_outfit(skel, spec, use_light_skin)
	if outfit_attached:
		_slice_ubc_to_head_only(model_root, skel)

	var hair_key: String = String(spec.get("hair", "buzzed"))
	var hair_col: Color = spec.get("hair_color", Color(0.16, 0.13, 0.12)) as Color
	if hair_key != "":
		_attach_hair_mesh(skel, hair_key, hair_col)
	if bool(spec.get("beard", false)):
		_attach_hair_mesh(skel, "beard", hair_col)

	if bool(spec.get("with_cloak", false)):
		_attach_draped_cloak(
			skel,
			spec.get("cloak_color", Color(0.10, 0.11, 0.14)) as Color,
			spec.get("trim_color", Color(0.76, 0.62, 0.28)) as Color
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
						"tex_override": OUTFIT_DIR + "T_Ranger_3_BaseColor.png",
						"tint": Color(0.78, 0.84, 0.90),
						"metallic_boost": 0.34,
						"roughness_override": 0.52,
						"hair": "buzzed",
						"hair_color": Color(0.14, 0.12, 0.11),
						"with_cloak": false,
						"fallback_hood": true,
					}
				"knight_plate":
					return {
						"outfit": OUTFIT_DIR + "Male_Ranger.gltf",
						"extras": [OUTFIT_DIR + "Male_Ranger_Acc_Pauldron.gltf"],
						"tex_override": OUTFIT_DIR + "T_Ranger_3_BaseColor.png",
						"tint": Color(0.86, 0.89, 0.96),
						"metallic_boost": 0.62,
						"roughness_override": 0.38,
						"hair": "buzzed",
						"hair_color": Color(0.14, 0.12, 0.11),
						"with_cloak": true,
						"cloak_color": Color(0.15, 0.16, 0.22),
						"trim_color": Color(0.76, 0.78, 0.84),
						"fallback_hood": true,
					}
				"grove_aegis":
					return {
						"outfit": OUTFIT_DIR + "Male_Ranger.gltf",
						"extras": [OUTFIT_DIR + "Male_Ranger_Acc_Pauldron.gltf"],
						"tex_override": OUTFIT_DIR + "T_Ranger_3_BaseColor.png",
						"tint": Color(0.96, 0.86, 0.58),
						"metallic_boost": 0.68,
						"roughness_override": 0.34,
						"hair": "buzzed",
						"hair_color": Color(0.14, 0.12, 0.11),
						"with_cloak": true,
						"cloak_color": Color(0.12, 0.14, 0.11),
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
	var met_boost: float = float(spec.get("metallic_boost", 0.0))
	var rough_ovr: float = float(spec.get("roughness_override", -1.0))

	var attached_count := 0
	var seen_mesh_names: Dictionary = {}
	for path in outfit_paths:
		if not ResourceLoader.exists(path):
			continue
		var packed := load(path) as PackedScene
		if packed == null:
			continue
		var inst := packed.instantiate()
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
				new_mi.skin = src_mi.skin
			new_mi.set_meta("ubc_outfit_part", true)
			for s in new_mi.mesh.get_surface_count():
				var mat := src_mi.get_active_material(s)
				if mat is BaseMaterial3D:
					var d := mat.duplicate(false) as BaseMaterial3D
					var tpath := d.albedo_texture.resource_path if d.albedo_texture != null else ""
					var is_skin_surf := tpath.contains("Regular_") or mat.resource_name.contains("Regular")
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


static func _attach_draped_cloak(skel: Skeleton3D, cloth_col: Color, trim_col: Color) -> void:
	if skel.find_bone("spine_03") == -1:
		return
	var cloth_mat := StandardMaterial3D.new()
	cloth_mat.albedo_color = cloth_col
	cloth_mat.roughness = 0.90

	var trim_mat := StandardMaterial3D.new()
	trim_mat.albedo_color = trim_col
	trim_mat.roughness = 0.42
	trim_mat.metallic = 0.65

	var sp_att := BoneAttachment3D.new()
	sp_att.name = "MedievalCloakAttach"
	sp_att.bone_name = "spine_03"
	sp_att.set_meta("ubc_outfit_part", true)
	skel.add_child(sp_att)

	var clasp := MeshInstance3D.new()
	var clm := BoxMesh.new()
	clm.size = Vector3(0.22, 0.04, 0.05)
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
