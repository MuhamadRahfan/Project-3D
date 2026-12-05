extends SceneTree

const RIG_DIR: String = "res://assets/rigs/"
const HERO_DIR: String = "res://assets/heroes/"
const ENEMY_DIR: String = "res://assets/enemies/"
const OUT_DIR: String = "res://assets/anim_generated/"

const RIG_FILES: Array[String] = [
	"Rig_Medium_General.glb",
	"Rig_Medium_MovementBasic.glb",
	"Rig_Medium_MovementAdvanced.glb",
	"Rig_Medium_CombatMelee.glb",
	"Rig_Medium_CombatRanged.glb",
	"Rig_Medium_Simulation.glb",
	"Rig_Medium_Special.glb",
	"Rig_Medium_Tools.glb",
	"Rig_Medium_QuaterniusUAL.glb",
]

const TARGET_CHARACTERS: Dictionary = {
	"Assassin": HERO_DIR + "hooded-rogue-assassin.glb",
	"Knight": HERO_DIR + "Knight.glb",
	"Ranger": HERO_DIR + "Ranger.glb",
	"Mage": HERO_DIR + "Mage.glb",
	"Barbarian": HERO_DIR + "Barbarian.glb",
	"Rogue": HERO_DIR + "Rogue.glb",
	"Rogue_Hooded": HERO_DIR + "Rogue_Hooded.glb",
	"Goblin": ENEMY_DIR + "fantasy-goblin.glb",
	"Skeleton_Minion": ENEMY_DIR + "Skeleton_Minion.glb",
	"Skeleton_Warrior": ENEMY_DIR + "Skeleton_Warrior.glb",
	"Skeleton_Rogue": ENEMY_DIR + "Skeleton_Rogue.glb",
	"Skeleton_Mage": ENEMY_DIR + "Skeleton_Mage.glb",
}


func _initialize() -> void:
	print("=== Bonefall Grove: Animation Bridge & Bone Validator ===")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))

	var rig_animations: Dictionary = {}
	var rig_bones_ref := PackedStringArray()
	var ref_bone_local_rest: Dictionary = {}
	var ref_bone_global_rest: Dictionary = {}
	var ref_hips_y: float = 0.4057
	var total_clips_found := 0

	for rig_file: String in RIG_FILES:
		var rig_path: String = RIG_DIR + rig_file
		if not ResourceLoader.exists(rig_path):
			push_warning("Optional/missing rig skipped: " + rig_path)
			continue
		var packed := ResourceLoader.load(rig_path) as PackedScene
		if packed == null:
			push_error("Failed to load rig: " + rig_path)
			continue
		var rig_root: Node = packed.instantiate()
		var skel: Skeleton3D = _find_first_skeleton(rig_root)
		var anim_player: AnimationPlayer = _find_first_anim_player(rig_root)

		if skel == null or anim_player == null:
			push_error("Missing Skeleton3D or AnimationPlayer in: " + rig_file)
			rig_root.free()
			continue

		if rig_bones_ref.is_empty():
			rig_bones_ref = _get_bone_names(skel)
			for b_i in skel.get_bone_count():
				var b_name: String = skel.get_bone_name(b_i)
				ref_bone_local_rest[b_name] = skel.get_bone_rest(b_i)
				ref_bone_global_rest[b_name] = skel.get_bone_global_rest(b_i)
			var hips_i := skel.find_bone("hips")
			if hips_i != -1:
				ref_hips_y = maxf(0.05, skel.get_bone_global_rest(hips_i).origin.y)
			print("\n[REF RIG] %s Skeleton3D path='%s' bones(%d) hips_y=%.4f: %s" % [
				rig_file,
				String(rig_root.get_path_to(skel)),
				rig_bones_ref.size(),
				ref_hips_y,
				", ".join(rig_bones_ref)
			])

		var lib_list: Array[StringName] = anim_player.get_animation_library_list()
		var rig_anim_count := 0
		var sample_tracks_printed := false
		for lib_name: StringName in lib_list:
			var lib: AnimationLibrary = anim_player.get_animation_library(lib_name)
			for anim_name: StringName in lib.get_animation_list():
				var anim: Animation = lib.get_animation(anim_name)
				var anim_key: String = String(anim_name)
				if not sample_tracks_printed and anim.get_track_count() > 0:
					var samples: Array[String] = []
					for t in mini(3, anim.get_track_count()):
						samples.append(String(anim.track_get_path(t)))
					print("[RIG] %-34s sample tracks (from '%s'): %s" % [
						rig_file, anim_key, ", ".join(samples)
					])
					sample_tracks_printed = true
				if rig_animations.has(anim_key):
					print("[WARN] Duplicate anim '%s' in %s (keeping earlier)" % [anim_key, rig_file])
				else:
					rig_animations[anim_key] = anim.duplicate(true)
					rig_anim_count += 1
					total_clips_found += 1

		print("[RIG] %-34s loaded %d unique clips" % [rig_file, rig_anim_count])
		rig_root.free()

	print("\n[SUMMARY] Total unique animation clips collected: %d" % total_clips_found)

	var all_ok := true
	for char_name_v in TARGET_CHARACTERS.keys():
		var char_name: String = String(char_name_v)
		var char_path: String = String(TARGET_CHARACTERS[char_name])
		var packed := ResourceLoader.load(char_path) as PackedScene
		if packed == null:
			push_error("Failed to load character: " + char_path)
			all_ok = false
			continue

		var char_root: Node = packed.instantiate()
		var skel: Skeleton3D = _find_first_skeleton(char_root)
		if skel == null:
			push_error("No Skeleton3D found in character: " + char_name)
			char_root.free()
			all_ok = false
			continue

		var rel_skel_path: String = String(char_root.get_path_to(skel))
		var target_bones: PackedStringArray = _get_bone_names(skel)
		var missing_from_target: PackedStringArray = _diff_bones(rig_bones_ref, target_bones)
		var has_slots: bool = (skel.find_bone("handslot.r") != -1 and skel.find_bone("handslot.l") != -1)
		var dst_hips_i: int = skel.find_bone("hips")
		var dst_hips_y: float = maxf(0.05, skel.get_bone_global_rest(dst_hips_i).origin.y) if dst_hips_i != -1 else ref_hips_y
		var hips_ratio: float = dst_hips_y / ref_hips_y

		print("\n[TARGET] %-18s Skeleton3D='%s' bones(%d) hips_y=%.4f ratio=%.3f slots=%s missing_vs_rig=%s" % [
			char_name,
			rel_skel_path,
			target_bones.size(),
			dst_hips_y,
			hips_ratio,
			str(has_slots),
			"NONE" if missing_from_target.is_empty() else ", ".join(missing_from_target)
		])
		if not has_slots:
			push_error("Missing handslot.r or handslot.l on " + char_name)
			all_ok = false

		# Precompute per-bone local & global rest retargeting transforms
		var dst_local_rest_q: Dictionary = {}
		var src_local_rest_q: Dictionary = {}
		var bone_rest_align: Dictionary = {}
		for b_i in skel.get_bone_count():
			var b_name: String = skel.get_bone_name(b_i)
			var dst_local_r: Transform3D = skel.get_bone_rest(b_i)
			var dst_global_r: Transform3D = skel.get_bone_global_rest(b_i)
			dst_local_rest_q[b_name] = dst_local_r.basis.get_rotation_quaternion()
			if ref_bone_local_rest.has(b_name) and ref_bone_global_rest.has(b_name):
				var src_local_r: Transform3D = ref_bone_local_rest[b_name] as Transform3D
				var src_global_r: Transform3D = ref_bone_global_rest[b_name] as Transform3D
				var q_src_loc: Quaternion = src_local_r.basis.get_rotation_quaternion()
				var q_src_glb: Quaternion = src_global_r.basis.get_rotation_quaternion()
				var q_dst_glb: Quaternion = dst_global_r.basis.get_rotation_quaternion()
				src_local_rest_q[b_name] = q_src_loc
				bone_rest_align[b_name] = q_src_glb.inverse() * q_dst_glb

		var out_lib := AnimationLibrary.new()
		var unmatched_bones: Dictionary = {}
		var remapped_tracks := 0
		var skipped_tracks := 0

		for anim_key_v in rig_animations.keys():
			var anim_key: String = String(anim_key_v)
			var src_anim := rig_animations[anim_key] as Animation
			var dst_anim := src_anim.duplicate(true) as Animation
			for i in range(dst_anim.get_track_count() - 1, -1, -1):
				var t_path: NodePath = dst_anim.track_get_path(i)
				var bone_sub: String = t_path.get_concatenated_subnames()
				if bone_sub == "":
					skipped_tracks += 1
					dst_anim.remove_track(i)
					continue
				if skel.find_bone(bone_sub) == -1:
					unmatched_bones[bone_sub] = true
					dst_anim.remove_track(i)
					continue

				var t_type := dst_anim.track_get_type(i)
				if t_type == Animation.TYPE_POSITION_3D:
					if bone_sub == "hips" or bone_sub == "root":
						if absf(hips_ratio - 1.0) > 0.005:
							for k in dst_anim.track_get_key_count(i):
								var p: Vector3 = dst_anim.track_get_key_value(i, k) as Vector3
								dst_anim.track_set_key_value(i, k, p * hips_ratio)
					else:
						# Preserve target character bone lengths instead of copying source rig translations
						skipped_tracks += 1
						dst_anim.remove_track(i)
						continue
				elif t_type == Animation.TYPE_ROTATION_3D and bone_rest_align.has(bone_sub):
					var q_align: Quaternion = bone_rest_align[bone_sub] as Quaternion
					if not q_align.is_equal_approx(Quaternion.IDENTITY):
						var q_src_rest: Quaternion = src_local_rest_q[bone_sub] as Quaternion
						var q_dst_rest: Quaternion = dst_local_rest_q[bone_sub] as Quaternion
						var q_align_inv: Quaternion = q_align.inverse()
						var q_src_rest_inv: Quaternion = q_src_rest.inverse()
						for k in dst_anim.track_get_key_count(i):
							var q_src_anim: Quaternion = dst_anim.track_get_key_value(i, k) as Quaternion
							var q_delta: Quaternion = q_src_rest_inv * q_src_anim
							var q_dst_anim: Quaternion = (q_dst_rest * (q_align_inv * q_delta * q_align)).normalized()
							dst_anim.track_set_key_value(i, k, q_dst_anim)

				dst_anim.track_set_path(i, NodePath(rel_skel_path + ":" + bone_sub))
				remapped_tracks += 1
			out_lib.add_animation(anim_key, dst_anim)

		var out_path: String = OUT_DIR + char_name + ".res"
		var err: Error = ResourceSaver.save(out_lib, out_path)
		if err != OK:
			push_error("Failed to save %s (err=%d)" % [out_path, err])
			all_ok = false
		else:
			var verify_lib := ResourceLoader.load(out_path) as AnimationLibrary
			var v_count: int = verify_lib.get_animation_list().size() if verify_lib != null else -1
			print("  -> Saved %s (%d anims, %d remapped tracks, %d stripped tracks, unmatched_bones=%d)" % [
				out_path, v_count, remapped_tracks, skipped_tracks, unmatched_bones.size()
			])
			if not unmatched_bones.is_empty():
				print("  -> UNMATCHED BONES: %s" % ", ".join(unmatched_bones.keys()))
				all_ok = false

		char_root.free()

	if not _build_ual_native_libraries():
		all_ok = false

	print("\n=== Animation Bridge Complete (all_ok=%s) ===" % str(all_ok))
	quit(0 if all_ok else 1)


const UAL_SOURCE_RIGS: Array[String] = [
	"res://assets/animations/UAL1_Standard_RM.glb",
	"res://assets/animations/UAL2_Standard_RM.glb",
]
const UAL_TARGETS: Dictionary = {
	"UBC_Male": "res://assets/characters/ubc/Superhero_Male_FullBody.gltf",
	"UBC_Female": "res://assets/characters/ubc/Superhero_Female_FullBody.gltf",
	"Imp": "res://assets/monsters/bestiary/Imp.glb",
	"Puglin": "res://assets/monsters/bestiary/Puglin.glb",
}
const UAL_ALIASES: Dictionary = {
	"Idle_A": ["Idle_Loop", "Idle"],
	"Idle_B": ["Idle_Talking_Loop", "Idle_Talking"],
	"Idle_Loop": ["Idle_Loop", "Idle"],
	"Sword_Idle": ["Sword_Idle", "Idle_Shield_Loop", "Idle_Shield", "Idle_Loop", "Idle"],
	"Walking_A": ["Walk_Loop", "Walk"],
	"Walking_Backwards": ["Walk_Loop", "Walk"],
	"Running_A": ["Sprint_Loop", "Sprint"],
	"Running_B": ["Jog_Fwd_Loop", "Jog_Fwd"],
	"Running_Strafe_Left": ["Jog_Fwd_Loop", "Jog_Fwd"],
	"Running_Strafe_Right": ["Jog_Fwd_Loop", "Jog_Fwd"],
	"Dodge_Roll": ["Roll"],
	"Dodge_Forward": ["Sword_Dash", "Roll"],
	"Dodge_Backward": ["Roll"],
	"Dodge_Left": ["Roll"],
	"Dodge_Right": ["Roll"],
	"Melee_1H_Attack_Slice_Horizontal": ["Sword_Regular_A", "Sword_Attack"],
	"Melee_1H_Attack_Slice_Diagonal": ["Sword_Regular_B", "Sword_Attack", "Punch_Cross"],
	"Melee_1H_Attack_Chop": ["Sword_Regular_C", "Sword_Attack"],
	"Melee_1H_Attack_Jump_Chop": ["Sword_Regular_C", "Sword_Attack"],
	"Melee_2H_Attack_Chop": ["Sword_Heavy_Combo", "Sword_Attack"],
	"Melee_2H_Attack_Spin": ["Sword_Regular_Combo", "Sword_Attack"],
	"Melee_Dualwield_Attack_Slice": ["Sword_Regular_B", "Punch_Cross"],
	"Melee_Unarmed_Attack": ["Melee_Hook", "Punch_Jab"],
	"Hit_A": ["Hit_Chest", "Hit_Knockback"],
	"Hit_B": ["Hit_Head", "Hit_Knockback"],
	"Death_A": ["Death01"],
	"Death_A_Pose": ["Death01"],
	"Use_Item": ["Consume", "Interact"],
	"PickUp": ["PickUp_Table", "Chest_Open"],
	"Skeletons_Idle": ["Idle_Loop", "Idle"],
	"Skeletons_Walking": ["Walk_Loop", "Walk"],
	"Skeletons_Awaken_Floor": ["Crouch_Idle_Loop", "Crouch_Idle"],
	"Skeletons_Taunt": ["Idle_Talking_Loop", "Idle_Talking"],
	"Skeletons_Death": ["Death01"],
}


func _build_ual_native_libraries() -> bool:
	# Load clips & source skeleton rest poses per rig so UAL1 and UAL2 each retarget cleanly
	var ual_entries: Array[Dictionary] = []
	var seen_clips: Dictionary = {}

	for rig_path: String in UAL_SOURCE_RIGS:
		if not ResourceLoader.exists(rig_path):
			push_warning("UAL source rig not found, skipping: " + rig_path)
			continue
		var src_packed := ResourceLoader.load(rig_path) as PackedScene
		if src_packed == null:
			push_error("Failed to load UAL source rig: " + rig_path)
			return false

		var src_root := src_packed.instantiate()
		var src_skel := _find_first_skeleton(src_root)
		var src_ap := _find_first_anim_player(src_root)
		if src_skel == null or src_ap == null:
			push_error("UAL source rig missing Skeleton3D or AnimationPlayer: " + rig_path)
			src_root.free()
			return false

		var src_local_rest: Dictionary = {}
		var src_global_rest: Dictionary = {}
		var src_pelvis_y: float = 0.9167
		for b_i in src_skel.get_bone_count():
			var bn := src_skel.get_bone_name(b_i)
			src_local_rest[bn] = src_skel.get_bone_rest(b_i)
			src_global_rest[bn] = src_skel.get_bone_global_rest(b_i)
		var pi := src_skel.find_bone("pelvis")
		if pi != -1:
			src_pelvis_y = maxf(0.05, src_skel.get_bone_global_rest(pi).origin.y)

		var loaded_from_rig := 0
		for lib_name: StringName in src_ap.get_animation_library_list():
			var lib := src_ap.get_animation_library(lib_name)
			for an: StringName in lib.get_animation_list():
				var s := String(an)
				if seen_clips.has(s):
					continue
				seen_clips[s] = true
				ual_entries.append({
					"name": s,
					"anim": lib.get_animation(an).duplicate(true),
					"src_local_rest": src_local_rest,
					"src_global_rest": src_global_rest,
					"src_pelvis_y": src_pelvis_y,
				})
				loaded_from_rig += 1
		src_root.free()
		print("\n[UAL PASS] Loaded %d clips from %s (pelvis_y=%.4f)" % [loaded_from_rig, rig_path, src_pelvis_y])

	if ual_entries.is_empty():
		push_warning("No UAL source clips found, skipping UAL pass.")
		return true

	var ok := true
	for char_name_v in UAL_TARGETS.keys():
		var char_name := String(char_name_v)
		var char_path := String(UAL_TARGETS[char_name])
		if not ResourceLoader.exists(char_path):
			push_error("Missing UAL target character: " + char_path)
			ok = false
			continue
		var packed := ResourceLoader.load(char_path) as PackedScene
		if packed == null:
			push_error("Failed to load UAL target character: " + char_path)
			ok = false
			continue
		var char_root := packed.instantiate()
		var skel := _find_first_skeleton(char_root)
		if skel == null:
			push_error("No Skeleton3D in UAL target: " + char_name)
			char_root.free()
			ok = false
			continue

		var rel_skel_path := String(char_root.get_path_to(skel))
		var dst_pi := skel.find_bone("pelvis")
		var dst_pelvis_y := maxf(0.05, skel.get_bone_global_rest(dst_pi).origin.y) if dst_pi != -1 else 0.9167

		var dst_local_q: Dictionary = {}
		var dst_global_q: Dictionary = {}
		for b_i in skel.get_bone_count():
			var bn := skel.get_bone_name(b_i)
			dst_local_q[bn] = skel.get_bone_rest(b_i).basis.get_rotation_quaternion()
			dst_global_q[bn] = skel.get_bone_global_rest(b_i).basis.get_rotation_quaternion()

		var out_lib := AnimationLibrary.new()
		var remapped := 0
		var stripped := 0
		for entry in ual_entries:
			var clip_name := String(entry["name"])
			var src_local_rest := entry["src_local_rest"] as Dictionary
			var src_global_rest := entry["src_global_rest"] as Dictionary
			var src_pelvis_y: float = float(entry["src_pelvis_y"])
			var pelvis_ratio := dst_pelvis_y / maxf(0.05, src_pelvis_y)

			var dst_anim := (entry["anim"] as Animation).duplicate(true) as Animation
			for i in range(dst_anim.get_track_count() - 1, -1, -1):
				var bone_sub := dst_anim.track_get_path(i).get_concatenated_subnames()
				if bone_sub == "" or skel.find_bone(bone_sub) == -1:
					stripped += 1
					dst_anim.remove_track(i)
					continue
				var t_type := dst_anim.track_get_type(i)
				if t_type == Animation.TYPE_POSITION_3D:
					if bone_sub == "pelvis":
						if absf(pelvis_ratio - 1.0) > 0.005:
							for k in dst_anim.track_get_key_count(i):
								var p: Vector3 = dst_anim.track_get_key_value(i, k) as Vector3
								dst_anim.track_set_key_value(i, k, p * pelvis_ratio)
					else:
						# Strip root motion on 'root' and keep native bone lengths on all child bones
						stripped += 1
						dst_anim.remove_track(i)
						continue
				elif t_type == Animation.TYPE_ROTATION_3D and src_local_rest.has(bone_sub) and src_global_rest.has(bone_sub):
					var q_src_rest := (src_local_rest[bone_sub] as Transform3D).basis.get_rotation_quaternion()
					var q_src_g := (src_global_rest[bone_sub] as Transform3D).basis.get_rotation_quaternion()
					var q_dst_g := dst_global_q[bone_sub] as Quaternion
					var q_align := q_src_g.inverse() * q_dst_g
					if not q_align.is_equal_approx(Quaternion.IDENTITY):
						var q_dst_rest := dst_local_q[bone_sub] as Quaternion
						var q_align_inv := q_align.inverse()
						var q_src_rest_inv := q_src_rest.inverse()
						for k in dst_anim.track_get_key_count(i):
							var q_src_anim := dst_anim.track_get_key_value(i, k) as Quaternion
							var q_delta := q_src_rest_inv * q_src_anim
							var q_dst_anim := (q_dst_rest * (q_align_inv * q_delta * q_align)).normalized()
							dst_anim.track_set_key_value(i, k, q_dst_anim)
				dst_anim.track_set_path(i, NodePath(rel_skel_path + ":" + bone_sub))
				remapped += 1
			out_lib.add_animation(clip_name, dst_anim)

		for alias_v in UAL_ALIASES.keys():
			var alias_name := String(alias_v)
			if out_lib.has_animation(alias_name):
				continue
			var cand_v: Variant = UAL_ALIASES[alias_name]
			var cands: Array = cand_v if cand_v is Array else [String(cand_v)]
			var picked_src := ""
			for c_v in cands:
				var c_str := String(c_v)
				if out_lib.has_animation(c_str):
					picked_src = c_str
					break
			if picked_src != "":
				out_lib.add_animation(alias_name, out_lib.get_animation(picked_src).duplicate(true))

		var out_path := OUT_DIR + char_name + ".res"
		var err := ResourceSaver.save(out_lib, out_path)
		if err != OK:
			push_error("Failed to save %s (err=%d)" % [out_path, err])
			ok = false
		else:
			var vlib := ResourceLoader.load(out_path) as AnimationLibrary
			var vcnt := vlib.get_animation_list().size() if vlib != null else -1
			print("  -> [UAL] Saved %s (%d anims incl. aliases, remapped=%d, stripped=%d)" % [
				out_path, vcnt, remapped, stripped
			])
			const REQ_CLIPS := [
				"Idle_A", "Walking_A", "Running_A",
				"Melee_1H_Attack_Slice_Horizontal", "Melee_1H_Attack_Slice_Diagonal",
				"Melee_2H_Attack_Chop", "Dodge_Roll", "Hit_A", "Death_A",
				"Skeletons_Idle", "Sword_Regular_A", "Sword_Heavy_Combo", "Consume"
			]
			for req_c in REQ_CLIPS:
				if vlib == null or not vlib.has_animation(req_c):
					push_error("Saved UAL library %s missing required clip '%s'! Available: %s" % [
						out_path, req_c, str(vlib.get_animation_list() if vlib != null else [])
					])
					ok = false
		char_root.free()
	return ok


func _find_first_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node
	for child in node.get_children():
		var found := _find_first_skeleton(child)
		if found != null:
			return found
	return null


func _find_first_anim_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node
	for child in node.get_children():
		var found := _find_first_anim_player(child)
		if found != null:
			return found
	return null


func _get_bone_names(skel: Skeleton3D) -> PackedStringArray:
	var names := PackedStringArray()
	for i in skel.get_bone_count():
		names.append(skel.get_bone_name(i))
	return names


func _diff_bones(a: PackedStringArray, b: PackedStringArray) -> PackedStringArray:
	var missing := PackedStringArray()
	for item in a:
		if not b.has(item):
			missing.append(item)
	return missing
