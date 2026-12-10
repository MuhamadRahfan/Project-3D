class_name SurvivalEnemy
extends CharacterBody3D

signal defeated(enemy: SurvivalEnemy, drop_pos: Vector3)
signal boss_hp_changed(boss_name: String, cur_hp: float, max_hp: float, phase: int, visible_bar: bool)
signal boss_summon_requested(origin: Vector3)

const GRAVITY := 22.0

enum State { INACTIVE, AWAKENING, ACTIVE, WINDUP, DYING, ATTACK_SWING }

const ARCHETYPES: Dictionary = {
	"goblin": {
		"name": "Grove Goblin",
		"model": "res://assets/enemies/fantasy-goblin.glb",
		"anim": "res://assets/anim_generated/Goblin.res",
		"weapon": "res://assets/weapons/pbr/wooden_handle_saber/wooden_handle_saber_1k.gltf",
		"shield": "res://assets/weapons/pbr/skeleton_gear/Skeleton_Shield_Small_A.gltf",
		"shield_scale": 0.68,
		"hp": 58.0,
		"speed": 4.4,
		"damage": 13.0,
		"exp": 38,
		"gold": 15,
		"scale": 0.78,
		"reach": 2.15,
		"windup": 0.34,
		"is_boss": false,
	},
	"goblin_raider": {
		"name": "Goblin Marauder",
		"model": "res://assets/monsters/ultimate/Orc.gltf",
		"anim": "",
		"weapon": "",
		"hp": 94.0,
		"speed": 4.7,
		"damage": 19.0,
		"exp": 64,
		"gold": 25,
		"scale": 0.68,
		"reach": 2.45,
		"windup": 0.42,
		"is_boss": false,
	},
	"minion": {
		"name": "Risen Skeleton",
		"model": "res://assets/enemies/Skeleton_Minion.glb",
		"anim": "res://assets/anim_generated/Skeleton_Minion.res",
		"weapon": "res://assets/weapons/pbr/skeleton_gear/Skeleton_Blade.gltf",
		"shield": "res://assets/weapons/pbr/skeleton_gear/Skeleton_Shield_Small_A.gltf",
		"shield_scale": 0.70,
		"hp": 52.0,
		"speed": 3.8,
		"damage": 11.0,
		"exp": 32,
		"gold": 12,
		"scale": 1.0,
		"reach": 2.15,
		"windup": 0.28,
		"is_boss": false,
	},
	"warrior": {
		"name": "Bone Vanguard",
		"model": "res://assets/enemies/Skeleton_Warrior.glb",
		"anim": "res://assets/anim_generated/Skeleton_Warrior.res",
		"weapon": "res://assets/weapons/pbr/medieval-longsword.glb",
		"shield": "res://assets/weapons/pbr/skeleton_gear/Skeleton_Shield_Large_A.gltf",
		"shield_scale": 0.80,
		"armor_style": "knight",
		"hp": 96.0,
		"speed": 3.2,
		"damage": 18.0,
		"exp": 58,
		"gold": 22,
		"scale": 1.14,
		"reach": 2.55,
		"windup": 0.48,
		"is_boss": false,
	},
	"dark_knight": {
		"name": "Abyssal Dark Knight",
		"model": "res://assets/enemies/Skeleton_Warrior.glb",
		"anim": "res://assets/anim_generated/Skeleton_Warrior.res",
		"weapon": "res://assets/weapons/pbr/cursed-claymore.glb",
		"shield": "res://assets/weapons/pbr/fallen-black-knight-shield.glb",
		"shield_scale": 0.72,
		"armor_style": "dark_knight",
		"hp": 155.0,
		"speed": 3.6,
		"damage": 24.0,
		"exp": 110,
		"gold": 48,
		"scale": 1.24,
		"reach": 2.85,
		"windup": 0.46,
		"is_boss": false,
	},
	"ancient_guardian": {
		"name": "Ancient Guardian",
		"model": "res://assets/enemies/Skeleton_Warrior.glb",
		"anim": "res://assets/anim_generated/Skeleton_Warrior.res",
		"weapon": "res://assets/weapons/pbr/dark-knight-halberd.glb",
		"shield": "res://assets/weapons/pbr/knight-shield.glb",
		"shield_scale": 0.74,
		"armor_style": "ancient_guardian",
		"hp": 165.0,
		"speed": 3.3,
		"damage": 25.0,
		"exp": 120,
		"gold": 52,
		"scale": 1.28,
		"reach": 3.00,
		"windup": 0.50,
		"is_boss": false,
	},
	"rogue": {
		"name": "Crypt Stalker",
		"model": "res://assets/enemies/Skeleton_Rogue.glb",
		"anim": "res://assets/anim_generated/Skeleton_Rogue.res",
		"weapon": "res://assets/weapons/pbr/ornate_medieval_dagger/ornate_medieval_dagger_1k.gltf",
		"hp": 68.0,
		"speed": 5.0,
		"damage": 15.0,
		"exp": 46,
		"gold": 18,
		"scale": 0.98,
		"reach": 2.10,
		"windup": 0.26,
		"is_boss": false,
	},
	"mage": {
		"name": "Blight Acolyte",
		"model": "res://assets/enemies/Skeleton_Mage.glb",
		"anim": "res://assets/anim_generated/Skeleton_Mage.res",
		"weapon": "res://assets/weapons/wand_A.gltf",
		"hp": 64.0,
		"speed": 2.9,
		"damage": 16.0,
		"exp": 52,
		"gold": 20,
		"scale": 1.02,
		"reach": 7.5,
		"windup": 0.52,
		"is_boss": false,
	},
	"imp_fiend": {
		"name": "Blight Imp",
		"model": "res://assets/monsters/bestiary/Imp.glb",
		"anim": "res://assets/anim_generated/Imp.res",
		"weapon": "res://assets/weapons/dagger_B.gltf",
		"hp": 66.0,
		"speed": 5.2,
		"damage": 15.0,
		"exp": 48,
		"gold": 20,
		"scale": 0.96,
		"reach": 2.25,
		"windup": 0.28,
		"is_boss": false,
	},
	"puglin_brute": {
		"name": "Puglin Ravager",
		"model": "res://assets/monsters/bestiary/Puglin.glb",
		"anim": "res://assets/anim_generated/Puglin.res",
		"weapon": "res://assets/weapons/pbr/ornate_war_hammer/ornate_war_hammer_1k.gltf",
		"hp": 145.0,
		"speed": 3.4,
		"damage": 24.0,
		"exp": 85,
		"gold": 36,
		"scale": 1.62,
		"reach": 2.75,
		"windup": 0.50,
		"is_boss": false,
	},
	"abyssal_demon": {
		"name": "Abyssal Demon",
		"model": "res://assets/monsters/ultimate/Demon.gltf",
		"anim": "",
		"weapon": "",
		"hp": 175.0,
		"speed": 3.7,
		"damage": 26.0,
		"exp": 115,
		"gold": 50,
		"scale": 0.88,
		"reach": 3.0,
		"windup": 0.52,
		"is_boss": false,
	},
	"hollow_sentinel": {
		"name": "Hollow Sentinel — Crypt Warden",
		"model": "res://assets/monsters/ultimate/BlueDemon.gltf",
		"anim": "",
		"weapon": "",
		"hp": 320.0,
		"speed": 3.5,
		"damage": 24.0,
		"exp": 260,
		"gold": 140,
		"scale": 0.96,
		"reach": 3.2,
		"windup": 0.65,
		"is_boss": true,
	},
	"necromancer_lord": {
		"name": "Necromancer Lord — Sovereign of Eternal Ruin",
		"model": "res://assets/enemies/Skeleton_Mage.glb",
		"anim": "res://assets/anim_generated/Skeleton_Mage.res",
		"weapon": "res://assets/weapons/staff_B.gltf",
		"shield": "res://assets/weapons/pbr/fallen-black-knight-shield.glb",
		"shield_scale": 0.68,
		"shield_offset": Vector3(0.0, -0.25, 0.0),
		"hp": 520.0,
		"speed": 3.3,
		"damage": 28.0,
		"exp": 520,
		"gold": 300,
		"scale": 1.76,
		"reach": 4.2,
		"windup": 0.70,
		"is_boss": true,
	},
}

var active: bool = false
var state: State = State.INACTIVE
var archetype_id: String = "minion"
var display_name: String = "Risen Skeleton"
var enemy_level: int = 1
var is_boss: bool = false
var boss_phase: int = 1
var hp: float = 55.0
var max_hp: float = 55.0
var move_speed: float = 3.7
var attack_damage: float = 12.0
var attack_reach: float = 2.15
var exp_reward: int = 32
var gold_reward: int = 12
var stay_in_arena: bool = false

var _world_ref: Node = null
var _model_root: Node3D = null
var _loaded_model_path: String = ""
var _anim_player: AnimationPlayer = null
var _anim_tree: AnimationTree = null
var _action_anim_node: AnimationNodeAnimation = null
var _col_shape: CollisionShape3D = null
var _telegraph_ring: MeshInstance3D = null
var _telegraph_mat: StandardMaterial3D = null
var _hp_label: Label3D = null

var _model_scale: float = 1.0
var _loco_blend: float = 0.0
var _swing_hit_done: bool = false
var _active_attack_clip: String = "Melee_1H_Attack_Chop"

var _attack_cd: float = 0.0
var _state_timer: float = 0.0
var _windup_duration: float = 0.30
var _is_aoe_windup: bool = false
var _summon_cd: float = 12.0
var _flinch_timer: float = 0.0
var _flash_timer: float = 0.0
var _meshes: Array[MeshInstance3D] = []
var _flash_mat: StandardMaterial3D = null
var _current_anim: String = ""
var _entity_vis_range: float = 56.0
var _label_vis_range: float = 18.0
var _lod_anim_accum: float = 0.0
var _voice_cd: float = 3.5


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1 | 4 | 8
	visible = false
	set_physics_process(false)

	_col_shape = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.45
	cap.height = 1.7
	_col_shape.shape = cap
	_col_shape.position = Vector3(0.0, 0.85, 0.0)
	_col_shape.disabled = true
	add_child(_col_shape)

	_flash_mat = Combat.get_flash_material()

	# Ground attack telegraph warning ring (for heavy & boss AoE attacks)
	_telegraph_ring = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 1.4
	tm.outer_radius = 1.75
	tm.rings = 24
	tm.ring_segments = 6
	_telegraph_ring.mesh = tm
	_telegraph_mat = StandardMaterial3D.new()
	_telegraph_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_telegraph_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_telegraph_mat.albedo_color = Color(0.98, 0.22, 0.18, 0.72)
	_telegraph_ring.material_override = _telegraph_mat
	_telegraph_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_telegraph_ring.position = Vector3(0.0, 0.10, 0.0)
	_telegraph_ring.visible = false
	add_child(_telegraph_ring)

	_hp_label = Label3D.new()
	_hp_label.font_size = 24
	_hp_label.pixel_size = 0.007
	_hp_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_hp_label.modulate = Color(1.0, 0.88, 0.78)
	_hp_label.outline_modulate = Color(0.05, 0.04, 0.04, 0.92)
	_hp_label.outline_size = 7
	_hp_label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hp_label.visibility_range_begin = 0.0
	_hp_label.visibility_range_end = _label_vis_range
	_hp_label.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	_hp_label.position = Vector3(0.0, 2.25, 0.0)
	add_child(_hp_label)


func apply_performance_settings(perf: PerformanceManager) -> void:
	if perf == null:
		return
	_entity_vis_range = perf.get_float("entity_visibility_range", 56.0)
	_label_vis_range = perf.get_float("label_visibility_range", 18.0)
	_apply_mesh_lod_ranges()


func _apply_mesh_lod_ranges() -> void:
	for m in _meshes:
		if m != null:
			m.visibility_range_begin = 0.0
			m.visibility_range_end = _entity_vis_range
			m.visibility_range_end_margin = 6.0
			m.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	if _hp_label != null:
		_hp_label.visibility_range_end = _label_vis_range


func _ensure_model(model_path: String, anim_path: String, weapon_path: String, scale_val: float, cfg: Dictionary = {}) -> void:
	var cache_sig := archetype_id + "|" + model_path
	if _model_root != null and _loaded_model_path == cache_sig:
		_model_root.scale = Vector3.ONE * scale_val
		_model_scale = scale_val
		return
	if _model_root != null:
		_model_root.queue_free()
		_model_root = null
	_meshes.clear()
	_anim_player = null
	_anim_tree = null
	_action_anim_node = null
	_model_scale = scale_val
	_loaded_model_path = cache_sig

	const _CVH := preload("res://systems/character_visual_helper.gd")
	const _WVH := preload("res://systems/weapon_visual_helper.gd")
	_model_root = _CVH._load_scene_instance(model_path)
	if _model_root == null:
		return
	_model_root.scale = Vector3.ONE * scale_val
	add_child(_model_root)

	var skel := _find_skeleton(_model_root)
	if skel != null and anim_path != "" and ResourceLoader.exists(anim_path):
		var astyle := String(cfg.get("armor_style", ""))
		if astyle != "":
			_CVH.apply_elite_enemy_armor(_model_root, skel, astyle)
		_anim_player = AnimationPlayer.new()
		_anim_player.name = "SurvEnemyAnim"
		_model_root.add_child(_anim_player)
		_anim_player.root_node = NodePath("..")
		var lib := load(anim_path) as AnimationLibrary
		if lib != null:
			_anim_player.add_animation_library("", lib.duplicate(false))
			_CVH.apply_loop_modes(_anim_player)
			_build_enemy_animation_tree()
		if weapon_path != "" and (ResourceLoader.exists(weapon_path) or FileAccess.file_exists(ProjectSettings.globalize_path(weapon_path))):
			var hand := _CVH.create_hand_attachment(skel, true)
			var wnode := _WVH.build_weapon_node(weapon_path, "", 3 if (is_boss or astyle != "") else 0, false, false)
			if hand != null and wnode != null:
				hand.add_child(wnode)
		var shield_path := String(cfg.get("shield", ""))
		if shield_path != "" and (ResourceLoader.exists(shield_path) or FileAccess.file_exists(ProjectSettings.globalize_path(shield_path))):
			var sh_attach := _CVH.create_shield_attachment(skel)
			var snode := _WVH.build_shield_node(
				shield_path,
				float(cfg.get("shield_scale", 0.72)),
				cfg.get("shield_offset", Vector3.ZERO) as Vector3,
				cfg.get("shield_rot", Vector3.ZERO) as Vector3,
				Color.WHITE
			)
			if sh_attach != null and snode != null:
				sh_attach.add_child(snode)
	elif anim_path == "":
		_setup_embedded_animations()

	_collect_meshes(_model_root, _meshes)
	_apply_mesh_lod_ranges()


func _setup_embedded_animations() -> void:
	var embedded := _find_anim_player(_model_root)
	if embedded == null:
		return
	_anim_player = embedded
	var lib: AnimationLibrary = _anim_player.get_animation_library("") if _anim_player.has_animation_library("") else null
	if lib == null:
		var libs := _anim_player.get_animation_library_list()
		if libs.is_empty():
			return
		lib = _anim_player.get_animation_library(libs[0])
	if lib == null:
		return

	var alias_map: Dictionary = {
		"Idle_A": ["Idle", "Stand"],
		"Walking_A": ["Walk", "Idle"],
		"Running_A": ["Run", "Walk"],
		"Hit_A": ["HitReact", "Hit"],
		"Death_A": ["Death", "Die"],
		"Melee_1H_Attack_Chop": ["Weapon", "Punch", "Attack"],
		"Melee_2H_Attack_Chop": ["Weapon", "Punch", "Attack"],
		"Melee_2H_Attack_Spin": ["Punch", "Weapon", "Attack"],
	}
	for target_clip in alias_map.keys():
		if _anim_player.has_animation(String(target_clip)):
			continue
		for src_name in alias_map[target_clip]:
			if _anim_player.has_animation(String(src_name)):
				var src_anim := _anim_player.get_animation(String(src_name))
				if src_anim != null:
					lib.add_animation(String(target_clip), src_anim.duplicate(false))
					break

	for cname in lib.get_animation_list():
		var anim := lib.get_animation(cname)
		if anim == null:
			continue
		var s := String(cname).to_lower()
		if s.begins_with("idle") or s.begins_with("walk") or s.begins_with("run"):
			anim.loop_mode = Animation.LOOP_LINEAR
		else:
			anim.loop_mode = Animation.LOOP_NONE

	_build_enemy_animation_tree()


func _find_anim_player(node: Node) -> AnimationPlayer:
	if node == null:
		return null
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for c in node.get_children():
		var r := _find_anim_player(c)
		if r != null:
			return r
	return null


func _build_enemy_animation_tree() -> void:
	if _anim_player == null or _model_root == null:
		return
	var bt := AnimationNodeBlendTree.new()

	var bs1d := AnimationNodeBlendSpace1D.new()
	bs1d.min_space = 0.0
	bs1d.max_space = 1.0
	bs1d.blend_mode = AnimationNodeBlendSpace1D.BLEND_MODE_INTERPOLATED

	var idle_clip := "Skeletons_Idle" if _anim_player.has_animation("Skeletons_Idle") else "Idle_A"
	var walk_clip := "Skeletons_Walking" if _anim_player.has_animation("Skeletons_Walking") else "Walking_A"
	var run_clip := "Running_A" if _anim_player.has_animation("Running_A") else walk_clip

	for pt_pair in [[idle_clip, 0.0], [walk_clip, 0.5], [run_clip, 1.0]]:
		var cname: String = String(pt_pair[0])
		var pos_x: float = float(pt_pair[1])
		if _anim_player.has_animation(cname):
			var an := AnimationNodeAnimation.new()
			an.animation = cname
			bs1d.add_blend_point(an, pos_x)

	_action_anim_node = AnimationNodeAnimation.new()
	_action_anim_node.animation = "Melee_1H_Attack_Chop" if _anim_player.has_animation("Melee_1H_Attack_Chop") else idle_clip

	var act_scale := AnimationNodeTimeScale.new()
	var oneshot := AnimationNodeOneShot.new()
	oneshot.fadein_time = 0.08
	oneshot.fadeout_time = 0.14

	bt.add_node("Locomotion", bs1d)
	bt.add_node("ActionAnim", _action_anim_node)
	bt.add_node("ActionTimeScale", act_scale)
	bt.add_node("ActionOneShot", oneshot)

	bt.connect_node("ActionTimeScale", 0, "ActionAnim")
	bt.connect_node("ActionOneShot", 0, "Locomotion")
	bt.connect_node("ActionOneShot", 1, "ActionTimeScale")
	bt.connect_node("output", 0, "ActionOneShot")

	_anim_tree = AnimationTree.new()
	_anim_tree.name = "SurvEnemyAnimTree"
	_model_root.add_child(_anim_tree)
	_anim_tree.anim_player = _anim_tree.get_path_to(_anim_player)
	_anim_tree.tree_root = bt
	_anim_tree.active = true


func spawn_at(world_node: Node, pos: Vector3) -> void:
	spawn_archetype(world_node, pos, "minion", 1, false)


func spawn_archetype(world_node: Node, pos: Vector3, p_archetype: String = "minion", p_level: int = 1, p_stay_in_arena: bool = false) -> void:
	_world_ref = world_node
	archetype_id = p_archetype if ARCHETYPES.has(p_archetype) else "minion"
	enemy_level = maxi(1, p_level)
	stay_in_arena = p_stay_in_arena

	var cfg: Dictionary = ARCHETYPES[archetype_id] as Dictionary
	display_name = String(cfg["name"])
	is_boss = bool(cfg["is_boss"])
	boss_phase = 1
	var lvl_mult := 1.0 + float(enemy_level - 1) * 0.22
	max_hp = float(cfg["hp"]) * lvl_mult
	hp = max_hp
	move_speed = float(cfg["speed"])
	attack_damage = float(cfg["damage"]) * (1.0 + float(enemy_level - 1) * 0.16)
	attack_reach = float(cfg["reach"])
	_windup_duration = float(cfg["windup"])
	exp_reward = roundi(float(cfg["exp"]) * (1.0 + float(enemy_level - 1) * 0.20))
	gold_reward = roundi(float(cfg["gold"]) * (1.0 + float(enemy_level - 1) * 0.18))
	var sc: float = float(cfg["scale"])

	_ensure_model(String(cfg["model"]), String(cfg["anim"]), String(cfg["weapon"]), sc, cfg)
	if _hp_label != null:
		_hp_label.position.y = 2.15 * sc + 0.25
		_refresh_overhead_label()
	if _telegraph_ring != null:
		_telegraph_ring.visible = false
		_telegraph_ring.scale = Vector3.ONE * (2.1 if is_boss else 1.0)

	_attack_cd = 0.9
	_summon_cd = 10.0
	_flinch_timer = 0.0
	_flash_timer = 0.0
	_loco_blend = 0.0
	_swing_hit_done = false
	_is_aoe_windup = false
	if is_inside_tree():
		global_position = pos
	else:
		position = pos
	velocity = Vector3.ZERO
	active = true
	state = State.AWAKENING
	_state_timer = 0.85
	visible = true
	if _col_shape != null:
		_col_shape.disabled = false
	set_physics_process(true)
	_clear_flash()
	_play_anim("Skeletons_Awaken_Floor", true, 1.8)

	if is_boss:
		boss_hp_changed.emit(display_name, hp, max_hp, boss_phase, true)


func deactivate() -> void:
	if is_boss and active:
		boss_hp_changed.emit(display_name, 0.0, max_hp, boss_phase, false)
	active = false
	state = State.INACTIVE
	visible = false
	if _telegraph_ring != null:
		_telegraph_ring.visible = false
	if _col_shape != null:
		_col_shape.set_deferred("disabled", true)
	set_physics_process(false)


func get_lock_on_point() -> Vector3:
	var base := global_position if is_inside_tree() else position
	var lock_h := maxf(1.08 * _model_scale, 1.35) if _loaded_model_path.contains("monsters/ultimate/") else (1.08 * _model_scale)
	return base + Vector3(0.0, lock_h, 0.0)


func take_damage(amount: float, push_vel: Vector3) -> void:
	if not active or state == State.DYING:
		return
	hp = maxf(0.0, hp - amount)
	var kb_mult := 0.25 if is_boss else 1.0
	velocity.x += push_vel.x * kb_mult
	velocity.z += push_vel.z * kb_mult
	_flash_timer = 0.12
	if not is_boss or (state != State.WINDUP and state != State.ATTACK_SWING):
		_flinch_timer = 0.10 if is_boss else 0.22
	for m in _meshes:
		m.material_override = _flash_mat
	_play_sfx("sword_impact", -4.5, 0.11)
	if _is_armored_type():
		_play_sfx("hit_armor", -3.0, 0.10)
	else:
		_play_sfx("hit_flesh", -3.5, 0.10)
		if _is_goblin_type() and hp > 0.0 and randf() < 0.45:
			_play_sfx("goblin_voice", -6.0, 0.12)
	_refresh_overhead_label()

	# Boss Phase 2 transition at 50% HP!
	if is_boss and boss_phase == 1 and hp > 0.0 and hp <= max_hp * 0.50:
		boss_phase = 2
		move_speed *= 1.18
		attack_damage *= 1.18
		_play_sfx("boss_phase", -1.5, 0.05)
		if _world_ref != null and _world_ref.has_method("on_boss_phase_two"):
			_world_ref.call("on_boss_phase_two", self)
		if archetype_id == "necromancer_lord":
			boss_summon_requested.emit(global_position if is_inside_tree() else position)

	if is_boss:
		boss_hp_changed.emit(display_name, hp, max_hp, boss_phase, hp > 0.0)

	if hp <= 0.0:
		if is_boss:
			_play_sfx("boss_die", -1.0, 0.05)
		elif _is_goblin_type():
			_play_sfx("goblin_die", -3.5, 0.08)
		else:
			_play_sfx("monster_die", -3.5, 0.08)
		state = State.DYING
		_state_timer = 1.25
		if _telegraph_ring != null:
			_telegraph_ring.visible = false
		if _col_shape != null:
			_col_shape.set_deferred("disabled", true)
		_play_anim("Skeletons_Death" if _anim_player != null and _anim_player.has_animation("Skeletons_Death") else "Death_A", true, 1.15)
		defeated.emit(self, global_position if is_inside_tree() else position)
	elif not is_boss and state != State.WINDUP and state != State.ATTACK_SWING:
		_play_anim("Hit_A", true, 1.3)


func _is_goblin_type() -> bool:
	return archetype_id in ["goblin", "goblin_raider", "puglin_brute"]


func _is_armored_type() -> bool:
	return archetype_id in ["warrior", "dark_knight", "ancient_guardian", "hollow_sentinel", "necromancer_lord", "puglin_brute", "abyssal_demon"]


func _play_sfx(sfx_name: String, vol_db: float = -4.0, pitch_var: float = 0.10) -> void:
	if not is_inside_tree():
		return
	var am := get_node_or_null("/root/AudioManager")
	if am == null:
		return
	if am.has_method("play_sfx_3d"):
		am.call("play_sfx_3d", sfx_name, global_position + Vector3(0.0, 1.1, 0.0), vol_db, pitch_var, 48.0 if is_boss else 34.0)
	elif am.has_method("play_sfx"):
		am.call("play_sfx", sfx_name, vol_db, pitch_var)


func _refresh_overhead_label() -> void:
	if _hp_label == null:
		return
	if is_boss:
		_hp_label.text = "★ Lv.%d %s (Phase %d)" % [enemy_level, display_name.split(" — ")[0], boss_phase]
	else:
		_hp_label.text = "Lv.%d %s  [%d/%d]" % [enemy_level, display_name, roundi(hp), roundi(max_hp)]


func _physics_process(delta: float) -> void:
	if not active or _world_ref == null:
		return

	if _flash_timer > 0.0:
		_flash_timer -= delta
		if _flash_timer <= 0.0:
			_clear_flash()

	if state == State.AWAKENING:
		_state_timer -= delta
		if _state_timer <= 0.0:
			state = State.ACTIVE
		return

	if state == State.DYING:
		_state_timer -= delta
		if _state_timer <= 0.0:
			deactivate()
		return

	var player: Node3D = _world_ref.player
	if player == null:
		return

	var to_p := player.global_position - global_position
	var flat_dist := Vector2(to_p.x, to_p.z).length()

	if not stay_in_arena and flat_dist > 58.0:
		deactivate()
		return

	_attack_cd = maxf(0.0, _attack_cd - delta)
	_flinch_timer = maxf(0.0, _flinch_timer - delta)
	if state == State.ACTIVE and flat_dist <= 22.0:
		_voice_cd -= delta
		if _voice_cd <= 0.0:
			_voice_cd = randf_range(5.2, 9.8)
			if is_boss:
				_play_sfx("monster_growl", -5.0, 0.09)
			elif _is_goblin_type():
				_play_sfx("goblin_voice", -8.0, 0.12)
			else:
				_play_sfx("monster_growl", -9.0, 0.10)

	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	else:
		velocity.y = -0.2

	# Telegraphed Soulslike windup state (weapon raises during telegraph ring)
	if state == State.WINDUP:
		velocity.x = lerpf(velocity.x, 0.0, minf(1.0, delta * 10.0))
		velocity.z = lerpf(velocity.z, 0.0, minf(1.0, delta * 10.0))
		var aim_dir := Vector3(to_p.x, 0.0, to_p.z).normalized()
		if aim_dir.length_squared() > 0.01:
			rotation.y = lerp_angle(rotation.y, atan2(aim_dir.x, aim_dir.z), minf(1.0, delta * 7.0))
		move_and_slide()
		_state_timer -= delta
		if _telegraph_ring != null:
			_telegraph_ring.visible = true
			var pulse := 1.0 + sin(_state_timer * 18.0) * 0.08
			var base_sc := (2.4 if _is_aoe_windup else 1.0) if is_boss else 0.62
			_telegraph_ring.scale = Vector3.ONE * base_sc * pulse
		if _state_timer <= 0.0:
			state = State.ATTACK_SWING
			_state_timer = 0.26
			_swing_hit_done = false
			if _telegraph_ring != null:
				_telegraph_ring.visible = false
			if _anim_tree != null and _anim_tree.active:
				_anim_tree.set("parameters/ActionTimeScale/scale", 1.55)
		return

	# Active strike swing window: hitbox triggers mid-swing when blade crosses target
	if state == State.ATTACK_SWING:
		velocity.x = lerpf(velocity.x, 0.0, minf(1.0, delta * 10.0))
		velocity.z = lerpf(velocity.z, 0.0, minf(1.0, delta * 10.0))
		move_and_slide()
		_state_timer -= delta
		if not _swing_hit_done and _state_timer <= 0.16:
			_swing_hit_done = true
			var hit_range := (4.8 if _is_aoe_windup else attack_reach + 0.55)
			var dmg := attack_damage * (1.35 if _is_aoe_windup else 1.0)
			if flat_dist <= hit_range and absf(to_p.y) < 2.8:
				if player.has_method("take_damage"):
					player.take_damage(dmg)
			if _is_aoe_windup and _world_ref.has_method("spawn_combat_vfx"):
				_world_ref.call("spawn_combat_vfx", global_position, true)
		if _state_timer <= 0.0:
			state = State.ACTIVE
			_attack_cd = (1.55 if boss_phase == 2 else 1.95) if is_boss else 1.35
		return

	# Boss Phase 2 periodic minion summon
	if is_boss and boss_phase == 2 and archetype_id == "necromancer_lord":
		_summon_cd -= delta
		if _summon_cd <= 0.0:
			_summon_cd = 16.0
			boss_summon_requested.emit(global_position)

	var chase_dist := 34.0 if (is_boss or stay_in_arena) else 24.0
	var stop_dist := maxf(1.7, attack_reach * 0.85)
	if _flinch_timer <= 0.0 and flat_dist < chase_dist and flat_dist > stop_dist:
		var dir := Vector3(to_p.x, 0.0, to_p.z).normalized()
		rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), minf(1.0, delta * 8.0))
		var spd := move_speed * (1.25 if flat_dist > 8.0 else 1.0)
		velocity.x = lerpf(velocity.x, dir.x * spd, minf(1.0, delta * 6.0))
		velocity.z = lerpf(velocity.z, dir.z * spd, minf(1.0, delta * 6.0))
	else:
		velocity.x = lerpf(velocity.x, 0.0, minf(1.0, delta * 8.0))
		velocity.z = lerpf(velocity.z, 0.0, minf(1.0, delta * 8.0))

	move_and_slide()
	var far_anim_cull := (flat_dist > minf(_entity_vis_range, 44.0)) and not is_boss
	if _anim_tree != null:
		if far_anim_cull and _anim_tree.active:
			_anim_tree.active = false
		elif not far_anim_cull and not _anim_tree.active:
			_anim_tree.active = true

	var planar_spd := Vector2(velocity.x, velocity.z).length()
	var target_loco := clampf(planar_spd / maxf(1.0, move_speed), 0.0, 1.0)
	_loco_blend = lerpf(_loco_blend, target_loco, minf(1.0, delta * 10.0))
	if not far_anim_cull:
		if _anim_tree != null and _anim_tree.active:
			_lod_anim_accum += delta
			if flat_dist <= 24.0 or _lod_anim_accum >= 0.06:
				_lod_anim_accum = 0.0
				_anim_tree.set("parameters/Locomotion/blend_position", _loco_blend)
		elif _flinch_timer <= 0.0:
			if planar_spd > move_speed * 0.75:
				_play_anim("Running_A")
			elif planar_spd > 0.35:
				_play_anim("Skeletons_Walking")
			else:
				_play_anim("Skeletons_Idle")

	if _flinch_timer <= 0.0 and flat_dist <= attack_reach + 0.25 and absf(to_p.y) < 2.4 and _attack_cd <= 0.0:
		var dir := Vector3(to_p.x, 0.0, to_p.z).normalized()
		if dir.length_squared() > 0.01:
			rotation.y = atan2(dir.x, dir.z)
		state = State.WINDUP
		_is_aoe_windup = is_boss and (boss_phase == 2 or randf() < 0.45)
		_state_timer = _windup_duration * ((0.85 if boss_phase == 2 else 1.0) if is_boss else 1.0)
		_active_attack_clip = _pick_attack_clip()
		var windup_speed := clampf(0.40 / maxf(0.18, _state_timer), 0.65, 1.35)
		_play_anim(_active_attack_clip, true, windup_speed)
		if is_boss:
			_play_sfx("boss_attack", -1.5, 0.07)
		elif _is_goblin_type():
			_play_sfx("goblin_attack", -4.0, 0.10)
		else:
			_play_sfx("monster_attack", -4.5, 0.10)
		if _telegraph_mat != null:
			if _is_aoe_windup:
				_telegraph_mat.albedo_color = Color(0.76, 0.22, 0.98, 0.78)
			elif is_boss or archetype_id in ["warrior", "dark_knight", "ancient_guardian", "goblin_raider", "puglin_brute", "abyssal_demon"]:
				_telegraph_mat.albedo_color = Color(0.98, 0.28, 0.18, 0.74)
			else:
				_telegraph_mat.albedo_color = Color(0.98, 0.56, 0.18, 0.56)


func _pick_attack_clip() -> String:
	var candidates: Array[String] = []
	match archetype_id:
		"imp_fiend":
			candidates = ["Punch_Cross", "Punch_Jab", "Sword_Attack"]
		"puglin_brute":
			candidates = ["Sword_Attack", "Punch_Cross"]
		"goblin":
			candidates = ["Melee_Dualwield_Attack_Slice", "Melee_1H_Attack_Slice_Horizontal", "Melee_1H_Attack_Chop"]
		"goblin_raider":
			candidates = ["Weapon", "Punch", "Melee_1H_Attack_Chop"]
		"abyssal_demon":
			candidates = ["Weapon", "Punch", "Melee_2H_Attack_Chop"]
		"hollow_sentinel":
			candidates = ["Punch", "Weapon", "Melee_2H_Attack_Spin" if _is_aoe_windup else "Melee_2H_Attack_Chop"]
		"warrior", "dark_knight", "ancient_guardian":
			candidates = ["Melee_2H_Attack_Spin" if _is_aoe_windup else "Melee_2H_Attack_Chop", "Melee_1H_Attack_Chop"]
		"mage", "necromancer_lord":
			candidates = ["Ranged_Magic_Spellcasting" if _is_aoe_windup else "Ranged_Magic_Shoot", "Melee_1H_Attack_Chop"]
		_:
			candidates = ["Melee_1H_Attack_Slice_Diagonal", "Melee_1H_Attack_Chop"]
	if _anim_player != null:
		for c in candidates:
			if _anim_player.has_animation(c):
				return c
	return "Melee_1H_Attack_Chop"


func _clear_flash() -> void:
	for m in _meshes:
		m.material_override = null


func _play_anim(anim_name: String, force: bool = false, speed_scale: float = 1.0) -> void:
	if _anim_player == null or not _anim_player.has_animation(anim_name):
		return
	if _anim_tree != null and _anim_tree.active and _action_anim_node != null:
		if anim_name in ["Skeletons_Idle", "Skeletons_Walking", "Running_A", "Idle_A", "Walking_A"]:
			return
		_current_anim = anim_name
		_action_anim_node.animation = anim_name
		_anim_tree.set("parameters/ActionTimeScale/scale", speed_scale)
		_anim_tree.set("parameters/ActionOneShot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
		return
	if not force and _current_anim == anim_name and _anim_player.is_playing():
		return
	_current_anim = anim_name
	_anim_player.play(anim_name, 0.12, speed_scale)


func _collect_meshes(node: Node, out: Array[MeshInstance3D]) -> void:
	if node == null:
		return
	if node is MeshInstance3D:
		out.append(node)
	for c in node.get_children():
		_collect_meshes(c, out)


func _find_skeleton(node: Node) -> Skeleton3D:
	if node == null:
		return null
	if node is Skeleton3D:
		return node
	for c in node.get_children():
		var f := _find_skeleton(c)
		if f != null:
			return f
	return null
