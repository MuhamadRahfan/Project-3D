class_name Enemy
extends CharacterBody3D

signal killed(enemy: Enemy, score_value: int, xp_value: int, gold_value: int, was_boss: bool, was_guardian: bool, camp_id: String)

enum State { INACTIVE, SPAWNING, PATROL, ACTIVE, TELEGRAPH, RESURRECTING, DYING }

var enemy_type: String = "minion"
var display_name: String = "Skeleton"
var camp_id: String = ""
var is_elite: bool = false
var is_guardian: bool = false
var is_boss: bool = false
var state: State = State.INACTIVE

var max_hp: float = 38.0
var hp: float = 38.0
var move_speed: float = 3.5
var damage: float = 8.0
var attack_range: float = 1.75
var attack_cd: float = 1.25
var score_value: int = 15
var xp_value: int = 18
var gold_value: int = 8
var hit_radius: float = 0.72
var telegraph_duration: float = 0.0

var home_pos: Vector3 = Vector3.ZERO
var aggro_radius: float = 14.0
var leash_radius: float = 26.0

var _has_resurrected: bool = false
var _state_timer: float = 0.0
var _attack_timer: float = 0.0
var _summon_timer: float = 5.0
var _flash_timer: float = 0.0
var _patrol_timer: float = 0.0
var _patrol_target: Vector3 = Vector3.ZERO
var _knockback_vel: Vector3 = Vector3.ZERO
var _flank_sign: float = 1.0
var _current_anim: String = ""
var _boss_bar_shown: bool = false

var _arena_ref: Node = null
var _col_shape: CollisionShape3D = null
var _telegraph_ring: MeshInstance3D = null
var _telegraph_mat: StandardMaterial3D = null
var _elite_ring: MeshInstance3D = null
var _elite_mat: StandardMaterial3D = null
var _hp_bar_root: Node3D = null
var _hp_bar_fill: MeshInstance3D = null
var _hp_fill_mat: StandardMaterial3D = null
var _name_label: Label3D = null
var _flash_mat: StandardMaterial3D = null
var _rig_slots: Dictionary = {}
var _active_slot: Dictionary = {}


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1 | 2 | 4
	visible = false
	set_physics_process(false)

	_col_shape = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.48
	cap.height = 1.7
	_col_shape.shape = cap
	_col_shape.position = Vector3(0.0, 0.85, 0.0)
	_col_shape.disabled = true
	add_child(_col_shape)

	_flash_mat = Combat.get_flash_material()
	_build_rings()
	_build_hp_bar()


func _build_rings() -> void:
	_telegraph_ring = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.0
	cyl.bottom_radius = 1.0
	cyl.height = 0.03
	cyl.radial_segments = 18
	_telegraph_ring.mesh = cyl
	_telegraph_ring.position = Vector3(0.0, 0.04, 0.0)
	_telegraph_mat = StandardMaterial3D.new()
	_telegraph_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_telegraph_mat.albedo_color = Color(1.0, 0.18, 0.15, 0.45)
	_telegraph_mat.emission_enabled = true
	_telegraph_mat.emission = Color(1.0, 0.15, 0.10)
	_telegraph_mat.emission_energy_multiplier = 1.5
	_telegraph_ring.material_override = _telegraph_mat
	_telegraph_ring.visible = false
	add_child(_telegraph_ring)

	_elite_ring = MeshInstance3D.new()
	var ecyl := CylinderMesh.new()
	ecyl.top_radius = 0.88
	ecyl.bottom_radius = 0.88
	ecyl.height = 0.03
	ecyl.radial_segments = 16
	_elite_ring.mesh = ecyl
	_elite_ring.position = Vector3(0.0, 0.03, 0.0)
	_elite_mat = StandardMaterial3D.new()
	_elite_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_elite_mat.albedo_color = Color(0.85, 0.28, 1.0, 0.45)
	_elite_mat.emission_enabled = true
	_elite_mat.emission = Color(0.82, 0.25, 1.0)
	_elite_mat.emission_energy_multiplier = 1.4
	_elite_ring.material_override = _elite_mat
	_elite_ring.visible = false
	add_child(_elite_ring)


func _build_hp_bar() -> void:
	_hp_bar_root = Node3D.new()
	_hp_bar_root.position = Vector3(0.0, 2.35, 0.0)
	_hp_bar_root.visible = false
	add_child(_hp_bar_root)

	var bg_mi := MeshInstance3D.new()
	var bg_box := BoxMesh.new()
	bg_box.size = Vector3(1.24, 0.15, 0.04)
	bg_mi.mesh = bg_box
	var bg_mat := StandardMaterial3D.new()
	bg_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bg_mat.albedo_color = Color(0.08, 0.08, 0.10, 0.90)
	bg_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bg_mi.material_override = bg_mat
	_hp_bar_root.add_child(bg_mi)

	_hp_bar_fill = MeshInstance3D.new()
	var fill_box := BoxMesh.new()
	fill_box.size = Vector3(1.16, 0.10, 0.05)
	_hp_bar_fill.mesh = fill_box
	_hp_bar_fill.position = Vector3(0.0, 0.0, 0.01)
	_hp_fill_mat = StandardMaterial3D.new()
	_hp_fill_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_hp_fill_mat.albedo_color = Color(0.95, 0.26, 0.24)
	_hp_bar_fill.material_override = _hp_fill_mat
	_hp_bar_root.add_child(_hp_bar_fill)

	_name_label = Label3D.new()
	_name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_name_label.font_size = 34
	_name_label.outline_size = 9
	_name_label.pixel_size = 0.010
	_name_label.position = Vector3(0.0, 0.34, 0.0)
	_name_label.visible = false
	_hp_bar_root.add_child(_name_label)


func _ensure_rig_slot(e_type: String) -> Dictionary:
	var cfg: Dictionary = GameConfig.ENEMIES[e_type]
	var slot_key: String = e_type
	if _rig_slots.has(slot_key):
		return _rig_slots[slot_key] as Dictionary

	var model_path: String = String(cfg["model_path"])
	var anim_path: String = String(cfg["anim_path"])
	var weapon_path: String = String(cfg.get("weapon_r", ""))

	var packed := load(model_path) as PackedScene
	var root := packed.instantiate() as Node3D
	root.visible = false
	add_child(root)

	var anim_player := AnimationPlayer.new()
	anim_player.name = "EnemyAnimPlayer"
	root.add_child(anim_player)
	anim_player.root_node = NodePath("..")
	var lib := load(anim_path) as AnimationLibrary
	if lib != null:
		anim_player.add_animation_library("", lib.duplicate(true))
		_configure_loops(anim_player)

	var skel := _find_skeleton(root)
	if skel != null and weapon_path != "":
		var attach := BoneAttachment3D.new()
		attach.bone_name = "handslot.r"
		skel.add_child(attach)
		var wp := load(weapon_path) as PackedScene
		if wp != null:
			attach.add_child(wp.instantiate())

	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(root, meshes)

	var slot := {
		"root": root,
		"anim": anim_player,
		"meshes": meshes,
	}
	_rig_slots[slot_key] = slot
	return slot


func _configure_loops(ap: AnimationPlayer) -> void:
	for anim_name: StringName in ap.get_animation_list():
		var s := String(anim_name)
		var anim := ap.get_animation(anim_name)
		if anim == null:
			continue
		if s in ["Idle_A", "Skeletons_Idle", "Skeletons_Walking", "Running_A"]:
			anim.loop_mode = Animation.LOOP_LINEAR
		else:
			anim.loop_mode = Animation.LOOP_NONE


func spawn(
	arena: Node,
	pos: Vector3,
	p_type: String,
	hp_mult: float,
	spd_mult: float,
	elite: bool = false,
	p_camp_id: String = "",
	p_aggro_r: float = 14.0,
	p_leash_r: float = 26.0,
	start_aggroed: bool = false
) -> void:
	_arena_ref = arena
	enemy_type = p_type
	camp_id = p_camp_id
	home_pos = Vector3(pos.x, 0.0, pos.z)
	aggro_radius = p_aggro_r
	leash_radius = p_leash_r

	var cfg: Dictionary = GameConfig.ENEMIES[p_type]
	display_name = String(cfg.get("display_name", "Skeleton"))
	is_boss = bool(cfg.get("is_boss", false))
	is_guardian = bool(cfg.get("is_guardian", false))
	is_elite = elite and not is_boss and not is_guardian
	_has_resurrected = false
	_boss_bar_shown = false

	var base_scale: float = float(cfg.get("scale", 1.0))
	if is_elite:
		base_scale *= 1.18

	max_hp = float(cfg["max_hp"]) * hp_mult * (1.7 if is_elite else 1.0)
	hp = max_hp
	move_speed = float(cfg["move_speed"]) * spd_mult * (1.08 if is_elite else 1.0)
	damage = float(cfg["damage"]) * (1.0 + (hp_mult - 1.0) * 0.45) * (1.25 if is_elite else 1.0)
	attack_range = float(cfg["attack_range"]) * (1.1 if is_elite else 1.0)
	attack_cd = float(cfg["attack_cd"])
	score_value = int(cfg["score"]) * (2 if is_elite else 1)
	xp_value = int(cfg.get("xp", 18)) * (2 if is_elite else 1)
	gold_value = int(cfg.get("gold", 8)) * (2 if is_elite else 1)
	telegraph_duration = float(cfg.get("telegraph_time", 0.0))
	hit_radius = 0.72 * base_scale
	_flank_sign = -1.0 if randf() < 0.5 else 1.0
	_attack_timer = randf_range(0.15, 0.45)
	_summon_timer = 5.0
	_patrol_timer = randf_range(0.5, 2.5)
	_patrol_target = home_pos
	_knockback_vel = Vector3.ZERO
	_flash_timer = 0.0
	_current_anim = ""

	for slot_v in _rig_slots.values():
		var r: Node3D = (slot_v as Dictionary)["root"]
		r.visible = false

	_active_slot = _ensure_rig_slot(p_type)
	var active_root: Node3D = _active_slot["root"]
	active_root.scale = Vector3.ONE * base_scale
	active_root.visible = true
	_clear_flash()

	global_position = home_pos
	rotation.y = randf() * TAU

	_telegraph_ring.visible = false
	_elite_ring.visible = is_elite or is_boss or is_guardian
	if is_boss:
		_elite_ring.scale = Vector3(1.85, 1.0, 1.85)
		_elite_mat.albedo_color = Color(0.95, 0.18, 0.35, 0.55)
		_elite_mat.emission = Color(0.95, 0.15, 0.30)
	elif is_guardian:
		_elite_ring.scale = Vector3(1.48, 1.0, 1.48)
		_elite_mat.albedo_color = Color(1.0, 0.68, 0.18, 0.55)
		_elite_mat.emission = Color(1.0, 0.62, 0.14)
	elif is_elite:
		_elite_ring.scale = Vector3(1.15, 1.0, 1.15)
		_elite_mat.albedo_color = Color(0.85, 0.28, 1.0, 0.45)
		_elite_mat.emission = Color(0.82, 0.25, 1.0)

	# Configure 3D floating HP bar
	_hp_bar_root.position = Vector3(0.0, 2.25 * base_scale + 0.25, 0.0)
	var bar_scale := 1.45 if is_guardian else (1.2 if is_elite else 1.0)
	_hp_bar_root.scale = Vector3.ONE * bar_scale
	_hp_fill_mat.albedo_color = Color(1.0, 0.68, 0.18) if is_guardian else (Color(0.86, 0.32, 1.0) if is_elite else Color(0.96, 0.26, 0.24))
	_name_label.visible = is_guardian
	if is_guardian:
		_name_label.text = display_name.to_upper()
		_name_label.modulate = Color(1.0, 0.86, 0.38)
	_update_hp_bar_visual()

	visible = true
	set_physics_process(true)
	if start_aggroed:
		state = State.SPAWNING
		_state_timer = 0.75
		_col_shape.set_deferred("disabled", true)
		_play_anim("Skeletons_Awaken_Floor", true)
	else:
		state = State.PATROL
		_col_shape.set_deferred("disabled", false)
		_play_anim("Skeletons_Idle", true)


func alert_aggro() -> void:
	if state == State.PATROL:
		state = State.ACTIVE
		if is_boss and not _boss_bar_shown and _arena_ref != null:
			_boss_bar_shown = true
			_arena_ref.notify_boss_hp(hp, max_hp, true)


func deactivate() -> void:
	if is_boss and _boss_bar_shown and _arena_ref != null:
		_boss_bar_shown = false
		_arena_ref.notify_boss_hp(0.0, max_hp, false)
	state = State.INACTIVE
	visible = false
	set_physics_process(false)
	_col_shape.set_deferred("disabled", true)
	_telegraph_ring.visible = false
	_elite_ring.visible = false
	_hp_bar_root.visible = false


func is_targetable() -> bool:
	return state == State.PATROL or state == State.ACTIVE or state == State.TELEGRAPH


func _physics_process(delta: float) -> void:
	if state == State.INACTIVE or _arena_ref == null:
		return

	if _hp_bar_root.visible and _arena_ref.camera != null:
		_hp_bar_root.global_basis = _arena_ref.camera.global_basis

	if _flash_timer > 0.0:
		_flash_timer -= delta
		if _flash_timer <= 0.0:
			_clear_flash()

	match state:
		State.SPAWNING:
			_state_timer -= delta
			if _state_timer <= 0.0:
				state = State.ACTIVE
				_col_shape.disabled = false
		State.PATROL:
			_process_patrol(delta)
		State.RESURRECTING:
			_state_timer -= delta
			if _state_timer <= 0.0:
				state = State.ACTIVE
				_col_shape.disabled = false
		State.DYING:
			_state_timer -= delta
			if _state_timer <= 0.0:
				deactivate()
		State.TELEGRAPH:
			_process_telegraph(delta)
		State.ACTIVE:
			_process_active(delta)


func _process_patrol(delta: float) -> void:
	var player: Node3D = _arena_ref.player
	if player != null and player.is_alive():
		var dist_p := global_position.distance_to(player.global_position)
		if dist_p <= aggro_radius:
			alert_aggro()
			if camp_id != "":
				_arena_ref.alert_camp(camp_id)
			return

	if hp < max_hp:
		hp = minf(max_hp, hp + max_hp * 0.08 * delta)
		_update_hp_bar_visual()

	_patrol_timer -= delta
	if _patrol_timer <= 0.0:
		_patrol_timer = randf_range(2.2, 4.5)
		var ang := randf() * TAU
		var rad := randf_range(1.2, 4.2)
		_patrol_target = home_pos + Vector3(cos(ang) * rad, 0.0, sin(ang) * rad)

	var to_t := _patrol_target - global_position
	to_t.y = 0.0
	if to_t.length() > 0.55:
		var dir := to_t.normalized()
		rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), minf(1.0, delta * 5.0))
		velocity = dir * (move_speed * 0.42)
		move_and_slide()
		_clamp_inside_world()
		_play_anim("Skeletons_Walking")
	else:
		velocity = Vector3.ZERO
		_play_anim("Skeletons_Idle")


func _process_active(delta: float) -> void:
	var player: Node3D = _arena_ref.player
	if player == null or not player.is_alive():
		state = State.PATROL
		if is_boss and _boss_bar_shown:
			_boss_bar_shown = false
			_arena_ref.notify_boss_hp(0.0, max_hp, false)
		_play_anim("Skeletons_Idle")
		return

	var dist_home := global_position.distance_to(home_pos)
	var dist_player := global_position.distance_to(player.global_position)
	if dist_home > leash_radius and dist_player > aggro_radius * 0.9:
		state = State.PATROL
		_patrol_target = home_pos
		if is_boss and _boss_bar_shown:
			_boss_bar_shown = false
			_arena_ref.notify_boss_hp(0.0, max_hp, false)
		return

	_attack_timer = maxf(0.0, _attack_timer - delta)

	if is_boss:
		if not _boss_bar_shown:
			_boss_bar_shown = true
			_arena_ref.notify_boss_hp(hp, max_hp, true)
		_summon_timer -= delta
		if _summon_timer <= 0.0:
			_summon_timer = 7.5
			_play_anim("Ranged_Magic_Summon", true)
			_arena_ref.boss_summon_minions(global_position)
			_attack_timer = 1.0
			return

	var to_player := player.global_position - global_position
	to_player.y = 0.0
	var dist := to_player.length()
	var dir := to_player.normalized() if dist > 0.001 else Vector3.FORWARD

	var target_yaw := atan2(dir.x, dir.z)
	rotation.y = lerp_angle(rotation.y, target_yaw, minf(1.0, delta * 9.0))

	var is_caster := (enemy_type == "mage" or enemy_type == "guardian_spore" or is_boss)
	var is_flanker := (enemy_type == "rogue" or enemy_type == "guardian_pine")
	var desired_move := Vector3.ZERO
	if is_caster:
		if dist > attack_range * 0.85:
			desired_move = dir * move_speed
		elif dist < 4.5:
			desired_move = -dir * (move_speed * 0.65)
	elif is_flanker:
		if dist > attack_range * 0.9:
			var side := Vector3(-dir.z, 0.0, dir.x) * _flank_sign
			var flank_dir := (dir + side * (0.55 if dist > 3.2 else 0.1)).normalized()
			desired_move = flank_dir * move_speed
	else:
		if dist > attack_range * 0.85:
			desired_move = dir * move_speed

	if _knockback_vel.length_squared() > 0.05:
		_knockback_vel = _knockback_vel.move_toward(Vector3.ZERO, 22.0 * delta)
	else:
		_knockback_vel = Vector3.ZERO

	velocity = desired_move + _knockback_vel
	move_and_slide()
	_clamp_inside_world()

	if desired_move.length_squared() > 0.15:
		_play_anim("Running_A" if is_flanker else "Skeletons_Walking")
	else:
		_play_anim("Skeletons_Idle")

	if dist <= attack_range and _attack_timer <= 0.0:
		_start_attack(dir)


func _start_attack(dir: Vector3) -> void:
	if telegraph_duration > 0.0:
		state = State.TELEGRAPH
		_state_timer = telegraph_duration
		_telegraph_ring.visible = true
		var r: float = attack_range * (1.2 if is_boss else 0.95)
		_telegraph_ring.scale = Vector3(r, 1.0, r)
		var is_heavy := (enemy_type == "warrior" or enemy_type == "guardian_blossom")
		_play_anim("Skeletons_Taunt" if is_heavy else "Ranged_Magic_Raise", true)
	else:
		_perform_attack(dir)


func _process_telegraph(delta: float) -> void:
	_state_timer -= delta
	var progress: float = 1.0 - clampf(_state_timer / maxf(telegraph_duration, 0.01), 0.0, 1.0)
	_telegraph_mat.albedo_color.a = 0.25 + progress * 0.55
	if _state_timer <= 0.0:
		_telegraph_ring.visible = false
		state = State.ACTIVE
		var player: Node3D = _arena_ref.player
		if player != null and player.is_alive():
			var to_p := (player.global_position - global_position)
			to_p.y = 0.0
			_perform_attack(to_p.normalized())


func _perform_attack(dir: Vector3) -> void:
	_attack_timer = attack_cd
	var player: Node3D = _arena_ref.player
	if player == null or not player.is_alive():
		return

	if is_boss:
		_play_anim("Ranged_Magic_Spellcasting", true)
		for angle_deg in [-22.0, 0.0, 22.0]:
			var shot_dir := dir.rotated(Vector3.UP, deg_to_rad(angle_deg))
			_arena_ref.spawn_projectile(
				global_position + shot_dir * 0.9,
				shot_dir,
				Projectile.Kind.ENEMY_BOLT,
				false,
				11.5,
				damage
			)
	elif enemy_type == "guardian_spore":
		_play_anim("Ranged_Magic_Spellcasting", true)
		for angle_deg in [-12.0, 12.0]:
			var shot_dir := dir.rotated(Vector3.UP, deg_to_rad(angle_deg))
			_arena_ref.spawn_projectile(
				global_position + shot_dir * 0.85,
				shot_dir,
				Projectile.Kind.ENEMY_BOLT,
				false,
				11.2,
				damage
			)
	elif enemy_type == "mage":
		_play_anim("Ranged_Magic_Shoot", true)
		_arena_ref.spawn_projectile(
			global_position + dir * 0.8,
			dir,
			Projectile.Kind.ENEMY_BOLT,
			false,
			10.5,
			damage
		)
	else:
		var is_flanker := (enemy_type == "rogue" or enemy_type == "guardian_pine")
		if is_flanker:
			_play_anim("Melee_Dualwield_Attack_Slice", true)
		else:
			_play_anim("Melee_1H_Attack_Chop", true)
		if enemy_type == "guardian_blossom":
			_arena_ref.spawn_burst_ring(global_position + dir * 1.1, 2.8, Color(1.0, 0.65, 0.20, 0.65))
		var to_p := player.global_position - global_position
		to_p.y = 0.0
		if to_p.length() <= attack_range + 0.7:
			player.take_damage(damage, to_p.normalized() * 4.5)
		if is_flanker:
			_knockback_vel = -dir * 6.5
			_play_anim("Dodge_Backward", true)


func take_damage(data: Combat.DamageData) -> void:
	if not is_targetable():
		return

	if state == State.PATROL:
		alert_aggro()
		if camp_id != "" and _arena_ref != null:
			_arena_ref.alert_camp(camp_id)

	hp -= data.amount
	_flash_timer = 0.09
	_apply_flash()
	_knockback_vel += data.knockback * (0.30 if (is_boss or is_guardian) else 1.0)
	AudioManager.play_sfx("hit", -6.0, 0.12)

	var dmg_col := Color(1.0, 0.84, 0.18) if data.is_crit else Color(1.0, 0.96, 0.92)
	_arena_ref.spawn_damage_number(global_position, data.amount, dmg_col, data.is_crit)

	if data.source != null and data.lifesteal_ratio > 0.0 and data.source.has_method("heal"):
		data.source.heal(data.amount * data.lifesteal_ratio)

	if is_boss:
		_boss_bar_shown = true
		_arena_ref.notify_boss_hp(maxf(0.0, hp), max_hp, true)
	_update_hp_bar_visual()

	if hp <= 0.0:
		if is_elite and not _has_resurrected:
			_has_resurrected = true
			state = State.RESURRECTING
			_state_timer = 1.05
			hp = max_hp * 0.60
			_update_hp_bar_visual()
			_telegraph_ring.visible = false
			_col_shape.set_deferred("disabled", true)
			_play_anim("Skeletons_Death_Resurrect", true)
			AudioManager.play_sfx("spawn", -4.0, 0.08)
		else:
			_die()


func _update_hp_bar_visual() -> void:
	if is_boss:
		_hp_bar_root.visible = false
		return
	var ratio := clampf(hp / maxf(max_hp, 1.0), 0.0, 1.0)
	_hp_bar_root.visible = (is_guardian or (hp > 0.0 and hp < max_hp))
	_hp_bar_fill.scale.x = maxf(0.01, ratio)
	_hp_bar_fill.position.x = -0.58 * (1.0 - ratio)


func _die() -> void:
	state = State.DYING
	_state_timer = 0.90
	_telegraph_ring.visible = false
	_elite_ring.visible = false
	_hp_bar_root.visible = false
	_col_shape.set_deferred("disabled", true)
	_play_anim("Skeletons_Death", true)
	AudioManager.play_sfx("enemy_die", -5.0, 0.1)
	if is_boss:
		_boss_bar_shown = false
		_arena_ref.notify_boss_hp(0.0, max_hp, false)
	killed.emit(self, score_value, xp_value, gold_value, is_boss, is_guardian, camp_id)


func _clamp_inside_world() -> void:
	var r := Vector2(global_position.x, global_position.z).length()
	var limit: float = GameConfig.WORLD_RADIUS - 1.2
	if r > limit:
		var n := Vector2(global_position.x, global_position.z).normalized() * limit
		global_position.x = n.x
		global_position.z = n.y


func _play_anim(anim_name: String, force: bool = false) -> void:
	if _active_slot.is_empty():
		return
	var ap: AnimationPlayer = _active_slot["anim"]
	if not ap.has_animation(anim_name):
		return
	if not force and _current_anim == anim_name and ap.is_playing():
		return
	_current_anim = anim_name
	ap.play(anim_name, 0.12)


func _apply_flash() -> void:
	if _active_slot.is_empty():
		return
	for m: MeshInstance3D in _active_slot["meshes"]:
		m.material_override = _flash_mat


func _clear_flash() -> void:
	if _active_slot.is_empty():
		return
	for m: MeshInstance3D in _active_slot["meshes"]:
		m.material_override = null


func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node
	for c in node.get_children():
		var f := _find_skeleton(c)
		if f != null:
			return f
	return null


func _collect_meshes(node: Node, out: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		out.append(node)
	for c in node.get_children():
		_collect_meshes(c, out)
