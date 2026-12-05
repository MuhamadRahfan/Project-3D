class_name SurvivalEnemy
extends CharacterBody3D

signal defeated(enemy: SurvivalEnemy, drop_pos: Vector3)
signal boss_hp_changed(boss_name: String, cur_hp: float, max_hp: float, phase: int, visible_bar: bool)
signal boss_summon_requested(origin: Vector3)

const GRAVITY := 22.0

enum State { INACTIVE, AWAKENING, ACTIVE, WINDUP, DYING }

const ARCHETYPES: Dictionary = {
	"goblin": {
		"name": "Grove Goblin",
		"model": "res://assets/enemies/fantasy-goblin.glb",
		"anim": "",
		"weapon": "res://assets/weapons/dagger_A.gltf",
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
		"model": "res://assets/enemies/fantasy-goblin.glb",
		"anim": "",
		"weapon": "res://assets/weapons/axe_A.gltf",
		"hp": 94.0,
		"speed": 4.7,
		"damage": 19.0,
		"exp": 64,
		"gold": 25,
		"scale": 0.94,
		"reach": 2.45,
		"windup": 0.42,
		"is_boss": false,
	},
	"minion": {
		"name": "Risen Skeleton",
		"model": "res://assets/enemies/Skeleton_Minion.glb",
		"anim": "res://assets/anim_generated/Skeleton_Minion.res",
		"weapon": "res://assets/weapons/dagger_A.gltf",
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
		"weapon": "res://assets/weapons/axe_A.gltf",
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
	"rogue": {
		"name": "Crypt Stalker",
		"model": "res://assets/enemies/Skeleton_Rogue.glb",
		"anim": "res://assets/anim_generated/Skeleton_Rogue.res",
		"weapon": "res://assets/weapons/dagger_B.gltf",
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
	"hollow_sentinel": {
		"name": "Hollow Sentinel — Crypt Warden",
		"model": "res://assets/enemies/Skeleton_Warrior.glb",
		"anim": "res://assets/anim_generated/Skeleton_Warrior.res",
		"weapon": "res://assets/weapons/hammer_B.gltf",
		"hp": 320.0,
		"speed": 3.5,
		"damage": 24.0,
		"exp": 260,
		"gold": 140,
		"scale": 1.52,
		"reach": 3.2,
		"windup": 0.65,
		"is_boss": true,
	},
	"necromancer_lord": {
		"name": "Necromancer Lord — Sovereign of Bonefall",
		"model": "res://assets/enemies/Skeleton_Mage.glb",
		"anim": "res://assets/anim_generated/Skeleton_Mage.res",
		"weapon": "res://assets/weapons/staff_B.gltf",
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
var _col_shape: CollisionShape3D = null
var _telegraph_ring: MeshInstance3D = null
var _telegraph_mat: StandardMaterial3D = null
var _hp_label: Label3D = null

var _is_static_mesh: bool = false
var _static_base_y: float = 0.0
var _static_scale: float = 1.0
var _hand_r_anchor: Node3D = null
var _proc_phase: float = 0.0
var _proc_attack_timer: float = 0.0
var _proc_hit_timer: float = 0.0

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
	_hp_label.position = Vector3(0.0, 2.25, 0.0)
	add_child(_hp_label)


func _ensure_model(model_path: String, anim_path: String, weapon_path: String, scale_val: float) -> void:
	if _model_root != null and _loaded_model_path == model_path:
		_model_root.scale = Vector3.ONE * scale_val
		_static_scale = scale_val
		if _is_static_mesh:
			var aabb := _compute_local_aabb(_model_root)
			_static_base_y = maxf(0.0, -aabb.position.y) * scale_val
			_model_root.position = Vector3(0.0, _static_base_y, 0.0)
			_model_root.rotation = Vector3.ZERO
		return
	if _model_root != null:
		_model_root.queue_free()
		_model_root = null
	_meshes.clear()
	_anim_player = null
	_hand_r_anchor = null
	_is_static_mesh = false
	_static_base_y = 0.0
	_static_scale = scale_val
	_loaded_model_path = model_path

	if not ResourceLoader.exists(model_path):
		return
	var packed := load(model_path) as PackedScene
	if packed == null:
		return
	_model_root = packed.instantiate() as Node3D
	_model_root.scale = Vector3.ONE * scale_val
	add_child(_model_root)

	var skel := _find_skeleton(_model_root)
	if skel != null and anim_path != "" and ResourceLoader.exists(anim_path):
		_anim_player = AnimationPlayer.new()
		_anim_player.name = "SurvEnemyAnim"
		_model_root.add_child(_anim_player)
		_anim_player.root_node = NodePath("..")
		var lib := load(anim_path) as AnimationLibrary
		if lib != null:
			_anim_player.add_animation_library("", lib.duplicate(false))
			for an: StringName in _anim_player.get_animation_list():
				var s := String(an)
				var a := _anim_player.get_animation(an)
				if a != null:
					a.loop_mode = Animation.LOOP_LINEAR if s in ["Skeletons_Idle", "Skeletons_Walking", "Running_A"] else Animation.LOOP_NONE
		if weapon_path != "" and ResourceLoader.exists(weapon_path):
			var hand := BoneAttachment3D.new()
			hand.bone_name = "handslot.r"
			skel.add_child(hand)
			var wsc := load(weapon_path) as PackedScene
			if wsc != null:
				hand.add_child(wsc.instantiate())
	else:
		_is_static_mesh = true
		var aabb := _compute_local_aabb(_model_root)
		_static_base_y = maxf(0.0, -aabb.position.y) * scale_val
		_model_root.position = Vector3(0.0, _static_base_y, 0.0)
		if weapon_path != "" and ResourceLoader.exists(weapon_path):
			_hand_r_anchor = Node3D.new()
			_hand_r_anchor.name = "HandRAnchor"
			_hand_r_anchor.position = Vector3(-0.34, aabb.position.y + aabb.size.y * 0.44, 0.24)
			_hand_r_anchor.rotation_degrees = Vector3(18.0, 0.0, -12.0)
			_model_root.add_child(_hand_r_anchor)
			var wsc := load(weapon_path) as PackedScene
			if wsc != null:
				_hand_r_anchor.add_child(wsc.instantiate())

	_collect_meshes(_model_root, _meshes)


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

	_ensure_model(String(cfg["model"]), String(cfg["anim"]), String(cfg["weapon"]), sc)
	if _hp_label != null:
		_hp_label.position.y = (1.95 if _is_static_mesh else 2.15) * sc + 0.25
		_refresh_overhead_label()
	if _telegraph_ring != null:
		_telegraph_ring.visible = false
		_telegraph_ring.scale = Vector3.ONE * (2.1 if is_boss else 1.0)

	_attack_cd = 0.9
	_summon_cd = 10.0
	_flinch_timer = 0.0
	_flash_timer = 0.0
	_proc_attack_timer = 0.0
	_proc_hit_timer = 0.0
	_proc_phase = randf() * TAU
	_is_aoe_windup = false
	if is_inside_tree():
		global_position = pos
	else:
		position = pos
	velocity = Vector3.ZERO
	active = true
	state = State.AWAKENING
	_state_timer = 0.55 if _is_static_mesh else 0.80
	visible = true
	if _col_shape != null:
		_col_shape.disabled = false
	set_physics_process(true)
	_clear_flash()
	_play_anim("Skeletons_Awaken_Floor", true)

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
	return base + Vector3(0.0, 1.08 * _static_scale, 0.0)


func take_damage(amount: float, push_vel: Vector3) -> void:
	if not active or state == State.DYING:
		return
	hp = maxf(0.0, hp - amount)
	var kb_mult := 0.25 if is_boss else 1.0
	velocity.x += push_vel.x * kb_mult
	velocity.z += push_vel.z * kb_mult
	_flash_timer = 0.12
	if not is_boss or state != State.WINDUP:
		_flinch_timer = 0.10 if is_boss else 0.22
		_proc_hit_timer = 0.20
	for m in _meshes:
		m.material_override = _flash_mat
	_play_sfx("hit", -5.0, 0.12)
	_refresh_overhead_label()

	# Boss Phase 2 transition at 50% HP!
	if is_boss and boss_phase == 1 and hp > 0.0 and hp <= max_hp * 0.50:
		boss_phase = 2
		move_speed *= 1.18
		attack_damage *= 1.18
		if _world_ref != null and _world_ref.has_method("on_boss_phase_two"):
			_world_ref.call("on_boss_phase_two", self)
		if archetype_id == "necromancer_lord":
			boss_summon_requested.emit(global_position if is_inside_tree() else position)

	if is_boss:
		boss_hp_changed.emit(display_name, hp, max_hp, boss_phase, hp > 0.0)

	if hp <= 0.0:
		_play_sfx("enemy_die", -4.0, 0.10)
		state = State.DYING
		_state_timer = 0.90
		if _telegraph_ring != null:
			_telegraph_ring.visible = false
		if _col_shape != null:
			_col_shape.set_deferred("disabled", true)
		_play_anim("Skeletons_Death", true)
		defeated.emit(self, global_position if is_inside_tree() else position)
	elif not is_boss:
		_play_anim("Hit_A", true)


func _play_sfx(sfx_name: String, vol_db: float = -4.0, pitch_var: float = 0.10) -> void:
	if not is_inside_tree():
		return
	var am := get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("play_sfx"):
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

	_proc_phase += delta
	_proc_attack_timer = maxf(0.0, _proc_attack_timer - delta)
	_proc_hit_timer = maxf(0.0, _proc_hit_timer - delta)

	if _flash_timer > 0.0:
		_flash_timer -= delta
		if _flash_timer <= 0.0:
			_clear_flash()

	if state == State.AWAKENING:
		_state_timer -= delta
		if _is_static_mesh:
			_update_static_pose(delta, false, false, true)
		if _state_timer <= 0.0:
			state = State.ACTIVE
		return

	if state == State.DYING:
		_state_timer -= delta
		if _is_static_mesh:
			_update_static_pose(delta, false, false, false)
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

	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	else:
		velocity.y = -0.2

	# Telegraphed Soulslike windup state (ALL enemies & bosses telegraph before strike!)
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
		if _is_static_mesh:
			_update_static_pose(delta, false, true, false)
		if _state_timer <= 0.0:
			state = State.ACTIVE
			if _telegraph_ring != null:
				_telegraph_ring.visible = false
			var hit_range := (4.8 if _is_aoe_windup else attack_reach + 0.55)
			var dmg := attack_damage * (1.35 if _is_aoe_windup else 1.0)
			if flat_dist <= hit_range and absf(to_p.y) < 2.8:
				if player.has_method("take_damage"):
					player.take_damage(dmg)
			_proc_attack_timer = 0.28
			_play_anim("Melee_1H_Attack_Chop", true)
			if _is_aoe_windup and _world_ref.has_method("spawn_combat_vfx"):
				_world_ref.call("spawn_combat_vfx", global_position, true)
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
	var is_chasing := false
	if _flinch_timer <= 0.0 and flat_dist < chase_dist and flat_dist > stop_dist:
		is_chasing = true
		var dir := Vector3(to_p.x, 0.0, to_p.z).normalized()
		rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), minf(1.0, delta * 8.0))
		var spd := move_speed * (1.25 if flat_dist > 8.0 else 1.0)
		velocity.x = lerpf(velocity.x, dir.x * spd, minf(1.0, delta * 6.0))
		velocity.z = lerpf(velocity.z, dir.z * spd, minf(1.0, delta * 6.0))
		_play_anim("Running_A" if flat_dist > 7.5 else "Skeletons_Walking")
	else:
		velocity.x = lerpf(velocity.x, 0.0, minf(1.0, delta * 8.0))
		velocity.z = lerpf(velocity.z, 0.0, minf(1.0, delta * 8.0))
		if _flinch_timer <= 0.0:
			_play_anim("Skeletons_Idle")

	move_and_slide()
	if _is_static_mesh:
		_update_static_pose(delta, is_chasing, false, false)

	if _flinch_timer <= 0.0 and flat_dist <= attack_reach + 0.25 and absf(to_p.y) < 2.4 and _attack_cd <= 0.0:
		var dir := Vector3(to_p.x, 0.0, to_p.z).normalized()
		if dir.length_squared() > 0.01:
			rotation.y = atan2(dir.x, dir.z)
		state = State.WINDUP
		_is_aoe_windup = is_boss and (boss_phase == 2 or randf() < 0.45)
		_state_timer = _windup_duration * ((0.85 if boss_phase == 2 else 1.0) if is_boss else 1.0)
		if _telegraph_mat != null:
			if _is_aoe_windup:
				_telegraph_mat.albedo_color = Color(0.76, 0.22, 0.98, 0.78)
			elif is_boss or archetype_id == "warrior" or archetype_id == "goblin_raider":
				_telegraph_mat.albedo_color = Color(0.98, 0.28, 0.18, 0.74)
			else:
				_telegraph_mat.albedo_color = Color(0.98, 0.56, 0.18, 0.56)


func _update_static_pose(delta: float, is_chasing: bool, is_windup: bool, is_awakening: bool) -> void:
	if _model_root == null:
		return
	var t_pos := Vector3(0.0, _static_base_y, 0.0)
	var t_rot := Vector3.ZERO
	var t_scale := Vector3.ONE * _static_scale

	if state == State.DYING:
		var fall_t := clampf(1.0 - _state_timer / 0.90, 0.0, 1.0)
		t_rot.x = lerpf(0.0, 1.48, fall_t)
		t_pos.y = _static_base_y * (1.0 - 0.65 * fall_t)
	elif is_awakening:
		var rise_t := clampf(1.0 - _state_timer / 0.55, 0.0, 1.0)
		t_pos.y = _static_base_y - (1.0 - rise_t) * 0.75
		t_scale = Vector3.ONE * (_static_scale * lerpf(0.55, 1.0, rise_t))
	elif _proc_hit_timer > 0.0:
		var hit_t := _proc_hit_timer / 0.20
		t_rot.x = -0.32 * hit_t
		t_pos.z = -0.14 * hit_t
	elif _proc_attack_timer > 0.0:
		var atk_arc := sin((1.0 - _proc_attack_timer / 0.28) * PI)
		t_pos.z = 0.34 * atk_arc
		t_pos.y = _static_base_y + 0.08 * atk_arc
		t_rot.x = 0.38 * atk_arc
		if _hand_r_anchor != null:
			_hand_r_anchor.rotation_degrees = Vector3(18.0 + 95.0 * atk_arc, -25.0 * atk_arc, -12.0)
	elif is_windup:
		t_pos.y = _static_base_y - 0.09
		t_pos.z = -0.12
		t_rot.x = -0.24
		if _hand_r_anchor != null:
			_hand_r_anchor.rotation_degrees = Vector3(-55.0, 10.0, -28.0)
	elif is_chasing:
		var stride := _proc_phase * 11.5
		t_pos.y = _static_base_y + absf(sin(stride)) * 0.09
		t_rot.x = 0.16
		t_rot.z = sin(stride) * 0.09
		if _hand_r_anchor != null:
			_hand_r_anchor.rotation_degrees = Vector3(18.0 + sin(stride) * 18.0, 0.0, -12.0)
	else:
		var idle_t := _proc_phase * 2.8
		t_pos.y = _static_base_y + sin(idle_t) * 0.025
		t_rot.z = cos(idle_t * 0.5) * 0.025
		if _hand_r_anchor != null:
			_hand_r_anchor.rotation_degrees = Vector3(18.0, 0.0, -12.0)

	var blend := minf(1.0, delta * 14.0)
	_model_root.position = _model_root.position.lerp(t_pos, blend)
	_model_root.rotation = _model_root.rotation.lerp(t_rot, blend)
	_model_root.scale = _model_root.scale.lerp(t_scale, blend)


func _clear_flash() -> void:
	for m in _meshes:
		m.material_override = null


func _play_anim(anim_name: String, force: bool = false) -> void:
	if _anim_player == null or not _anim_player.has_animation(anim_name):
		return
	if not force and _current_anim == anim_name and _anim_player.is_playing():
		return
	_current_anim = anim_name
	_anim_player.play(anim_name, 0.12)


func _collect_meshes(node: Node, out: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		out.append(node)
	for c in node.get_children():
		_collect_meshes(c, out)


func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node
	for c in node.get_children():
		var f := _find_skeleton(c)
		if f != null:
			return f
	return null


func _compute_local_aabb(node: Node) -> AABB:
	var combined := AABB()
	var has_box := false
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if mi.mesh != null:
				var b := mi.mesh.get_aabb()
				if not has_box:
					combined = b
					has_box = true
				else:
					combined = combined.merge(b)
		for ch in cur.get_children():
			stack.append(ch)
	return combined if has_box else AABB(Vector3(-0.4, -0.95, -0.4), Vector3(0.8, 1.9, 0.8))
