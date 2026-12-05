class_name CharacterVisualHelper
extends RefCounted

const UBC_DIR := "res://assets/characters/ubc/"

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
	"Walking_A", "Walking_Backwards", "Walk_Loop", "Walk_Formal_Loop", "Walk", "Walk_Formal",
	"Jog_Fwd_Loop", "Jog_Fwd", "Running_A", "Running_B", "Sprint_Loop", "Sprint",
	"Running_Strafe_Left", "Running_Strafe_Right",
	"Jump_Idle", "Jump_Loop",
	"Skeletons_Idle", "Skeletons_Walking",
	"Crouch_Idle_Loop", "Crouch_Fwd_Loop", "Crouch_Idle", "Crouch_Fwd", "Sword_Idle",
]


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
		grip.position = Vector3(0.0, 0.085, 0.020)
		grip.rotation_degrees = Vector3(84.0, 0.0, 0.0)
		ba2.add_child(grip)
		return grip

	return null


static func apply_medieval_ubc_appearance(model_root: Node3D, skel: Skeleton3D, role_id: String) -> void:
	if model_root == null or skel == null:
		return
	var r := role_id.to_lower()
	var use_light_skin := r in ["elder_rowan", "blacksmith_garrick", "scout_lyra", "villager_m", "villager_f"]
	_tint_ubc_body_materials(model_root, r, use_light_skin)

	match r:
		"assassin", "player", "rogue", "rogue_hooded":
			_attach_hair_mesh(skel, "buzzed", Color(0.14, 0.12, 0.11))
			_attach_medieval_cloak_and_hood(skel, Color(0.10, 0.11, 0.14), Color(0.24, 0.17, 0.13), Color(0.56, 0.44, 0.22), true, true)
		"elder_rowan":
			_attach_hair_mesh(skel, "parted", Color(0.84, 0.84, 0.86))
			_attach_hair_mesh(skel, "beard", Color(0.84, 0.84, 0.86))
			_attach_medieval_cloak_and_hood(skel, Color(0.20, 0.26, 0.34), Color(0.46, 0.36, 0.20), Color(0.86, 0.72, 0.28), false, true)
		"blacksmith_garrick":
			_attach_hair_mesh(skel, "buzzed", Color(0.24, 0.16, 0.11))
			_attach_hair_mesh(skel, "beard", Color(0.24, 0.16, 0.11))
			_attach_medieval_cloak_and_hood(skel, Color(0.28, 0.17, 0.11), Color(0.32, 0.33, 0.36), Color(0.76, 0.46, 0.20), false, false)
		"scout_lyra":
			_attach_hair_mesh(skel, "long", Color(0.32, 0.20, 0.12))
			_attach_medieval_cloak_and_hood(skel, Color(0.14, 0.24, 0.18), Color(0.28, 0.20, 0.13), Color(0.42, 0.72, 0.48), false, true)
		"villager_f":
			_attach_hair_mesh(skel, "buns", Color(0.30, 0.20, 0.14))
			_attach_medieval_cloak_and_hood(skel, Color(0.32, 0.24, 0.20), Color(0.38, 0.30, 0.22), Color(0.54, 0.44, 0.32), false, false)
		_:
			_attach_hair_mesh(skel, "parted", Color(0.24, 0.18, 0.13))
			_attach_medieval_cloak_and_hood(skel, Color(0.22, 0.18, 0.15), Color(0.34, 0.28, 0.22), Color(0.52, 0.44, 0.30), false, false)


static func _tint_ubc_body_materials(root: Node, role_id: String, use_light_skin: bool) -> void:
	var light_m_path := UBC_DIR + "T_Superhero_Male_Ligh.png"
	var light_f_path := UBC_DIR + "T_Superhero_Female_Light_BaseColor.png"
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(root, meshes)
	for mi in meshes:
		if mi.mesh == null:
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
			# Darken bodysuit surfaces subtly into medieval leather/cloth tones
			if tex_name.contains("Superhero"):
				match role_id:
					"assassin", "player":
						dup.albedo_color = Color(0.76, 0.78, 0.84)
					"elder_rowan":
						dup.albedo_color = Color(0.84, 0.86, 0.94)
					"blacksmith_garrick":
						dup.albedo_color = Color(0.92, 0.84, 0.78)
					"scout_lyra":
						dup.albedo_color = Color(0.82, 0.92, 0.86)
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
		for s in new_mi.mesh.get_surface_count():
			var mat := src_mi.get_active_material(s)
			if mat is BaseMaterial3D:
				var d := mat.duplicate(false) as BaseMaterial3D
				d.albedo_color = tint
				new_mi.set_surface_override_material(s, d)
		skel.add_child(new_mi)
		new_mi.skeleton = NodePath("..")
	inst.free()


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

	# Belt + Buckle on pelvis
	if skel.find_bone("pelvis") != -1:
		var pel_att := BoneAttachment3D.new()
		pel_att.name = "MedievalBeltAttach"
		pel_att.bone_name = "pelvis"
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

	# Medieval Tunic Mantle + Draped Cloak on spine_03
	if skel.find_bone("spine_03") != -1:
		var sp_att := BoneAttachment3D.new()
		sp_att.name = "MedievalTorsoAttach"
		sp_att.bone_name = "spine_03"
		skel.add_child(sp_att)

		var mantle := MeshInstance3D.new()
		var mm := CylinderMesh.new()
		mm.top_radius = 0.16
		mm.bottom_radius = 0.24
		mm.height = 0.16
		mm.radial_segments = 12
		mantle.mesh = mm
		mantle.material_override = cloth_mat
		mantle.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		mantle.position = Vector3(0.0, 0.11, 0.0)
		sp_att.add_child(mantle)

		if with_cape:
			var cape := MeshInstance3D.new()
			var cm := BoxMesh.new()
			cm.size = Vector3(0.46, 0.035, 0.86)
			cape.mesh = cm
			cape.material_override = cloth_mat
			cape.position = Vector3(0.0, -0.20, -0.17)
			cape.rotation_degrees = Vector3(76.0, 0.0, 0.0)
			sp_att.add_child(cape)

	# Shoulder Pauldrons
	for side_bone in ["upperarm_l", "upperarm_r"]:
		if skel.find_bone(side_bone) != -1:
			var sh_att := BoneAttachment3D.new()
			sh_att.name = "Pauldron_" + side_bone
			sh_att.bone_name = side_bone
			skel.add_child(sh_att)
			var paul := MeshInstance3D.new()
			var pm := SphereMesh.new()
			pm.radius = 0.105
			pm.height = 0.14
			pm.radial_segments = 10
			pm.rings = 5
			paul.mesh = pm
			paul.material_override = armor_mat
			paul.position = Vector3(0.0, 0.03, 0.0)
			sh_att.add_child(paul)

	# Dark Fantasy Hood on Head
	if with_hood and skel.find_bone("Head") != -1:
		var hd_att := BoneAttachment3D.new()
		hd_att.name = "MedievalHoodAttach"
		hd_att.bone_name = "Head"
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

		var hood_tail := MeshInstance3D.new()
		var htm := PrismMesh.new()
		htm.size = Vector3(0.20, 0.22, 0.20)
		hood_tail.mesh = htm
		hood_tail.material_override = cloth_mat
		hood_tail.position = Vector3(0.0, 0.06, -0.13)
		hood_tail.rotation_degrees = Vector3(-58.0, 0.0, 0.0)
		hd_att.add_child(hood_tail)


static func _collect_meshes(node: Node, out: Array[MeshInstance3D]) -> void:
	if node == null:
		return
	if node is MeshInstance3D:
		out.append(node)
	for c in node.get_children():
		_collect_meshes(c, out)
