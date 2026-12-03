class_name PlayerController
extends CharacterBody3D

signal stats_changed(hp: float, max_hp: float, stamina: float, max_stamina: float, hunger: float)
signal inventory_changed(wood: int, stone: int, ore: int, berries: int)
signal resource_gained(label: String)
signal loadout_changed(active_name: String, backup_name: String)
signal action_message(msg: String)
signal hit_confirmed(heavy: bool)
signal damaged_flash
signal player_died

const GRAVITY := 22.0
const WALK_SPEED := 6.0
const SPRINT_SPEED := 9.2
const JUMP_VELOCITY := 8.2

var hero_id: String = "Knight"
var max_hp: float = 100.0
var hp: float = 100.0
var max_stamina: float = 100.0
var stamina: float = 100.0
var hunger: float = 100.0

var wood: int = 6
var stone: int = 4
var ore: int = 0
var berries: int = 3

var weapon_slots: Array[String] = ["axe_B", "sword_B"]
var active_slot: int = 0
var weapon_id: String = "axe_B"

var move_input: Vector2 = Vector2.ZERO
var sprint_toggled: bool = false
var is_grounded: bool = false
var is_in_water: bool = false

var camera_manager: CameraManager = null

var _world_ref: Node = null
var _character_root: Node3D = null
var _anim_player: AnimationPlayer = null
var _anim_tree: AnimationTree = null
var _action_anim_node: AnimationNodeAnimation = null
var _hand_r_attach: BoneAttachment3D = null
var _ground_ray: RayCast3D = null
var _col_shape: CollisionShape3D = null

var _attack_cd: float = 0.0
var _action_anim_lock: float = 0.0
var _combo_step: int = 0
var _combo_reset_timer: float = 0.0
var _hurt_iframe: float = 0.0
var _campfire_heal_accum: float = 0.0
var _hunger_tick: float = 0.0
var _step_timer: float = 0.0
var _blend_loco: Vector2 = Vector2.ZERO
var _air_blend: float = 0.0
var _was_grounded: bool = true
var _air_fall_speed: float = 0.0
var _current_anim: String = ""
var _is_dead: bool = false


func _ready() -> void:
	collision_layer = 1
	collision_mask = 2 | 4 | 8
	floor_max_angle = deg_to_rad(52.0)

	_col_shape = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.42
	cap.height = 1.72
	_col_shape.shape = cap
	_col_shape.position = Vector3(0.0, 0.86, 0.0)
	add_child(_col_shape)

	_ground_ray = RayCast3D.new()
	_ground_ray.name = "GroundDetector"
	_ground_ray.position = Vector3(0.0, 0.35, 0.0)
	_ground_ray.target_position = Vector3(0.0, -0.75, 0.0)
	_ground_ray.collision_mask = 4 | 8
	add_child(_ground_ray)

	camera_manager = CameraManager.new()
	camera_manager.name = "CameraManager"
	add_child(camera_manager)


func setup_player(world_node: Node, saved_data: Dictionary) -> void:
	_world_ref = world_node
	_is_dead = false
	_col_shape.disabled = false
	_combo_step = 0
	_combo_reset_timer = 0.0
	_action_anim_lock = 0.0
	_blend_loco = Vector2.ZERO
	_air_blend = 0.0
	_was_grounded = true

	hero_id = String(saved_data.get("hero_id", "Knight"))
	hp = clampf(float(saved_data.get("hp", 100.0)), 10.0, max_hp)
	stamina = clampf(float(saved_data.get("stamina", 100.0)), 0.0, max_stamina)
	hunger = clampf(float(saved_data.get("hunger", 100.0)), 10.0, 100.0)
	wood = int(saved_data.get("wood", 6))
	stone = int(saved_data.get("stone", 4))
	ore = int(saved_data.get("ore", 0))
	berries = int(saved_data.get("berries", 3))

	var w0: String = String(saved_data.get("weapon_id", "axe_B"))
	var w1: String = String(saved_data.get("secondary_weapon_id", "sword_B"))
	weapon_slots.assign([w0, w1])
	active_slot = 0

	var pos := SaveSystem.array_to_vec3(saved_data.get("pos", [0.0, 6.0, 0.0]), Vector3(0.0, 6.0, 0.0))
	global_position = pos
	velocity = Vector3.ZERO

	camera_manager.yaw = float(saved_data.get("yaw", 0.0))
	camera_manager.pitch = float(saved_data.get("pitch", -0.06))
	camera_manager.set_camera_mode_by_name(String(saved_data.get("camera_mode", "FPP")))

	_mount_character_model()
	_equip_active_weapon()
	_emit_all_state()


func _mount_character_model() -> void:
	if _character_root != null:
		_character_root.queue_free()
		_character_root = null
	_hand_r_attach = null
	_anim_tree = null
	_action_anim_node = null

	var cfg: Dictionary = GameConfig.HEROES.get(hero_id, GameConfig.HEROES["Knight"])
	var packed := load(String(cfg["model_path"])) as PackedScene
	if packed == null:
		return
	_character_root = packed.instantiate() as Node3D
	add_child(_character_root)

	_anim_player = AnimationPlayer.new()
	_anim_player.name = "SurvivalAnimPlayer"
	_character_root.add_child(_anim_player)
	_anim_player.root_node = NodePath("..")
	var lib := load(String(cfg["anim_path"])) as AnimationLibrary
	if lib != null:
		_anim_player.add_animation_library("", lib.duplicate(false))
		var looping := [
			"Idle_A", "Idle_B", "Walking_A", "Walking_Backwards",
			"Running_A", "Running_B", "Running_Strafe_Left", "Running_Strafe_Right",
			"Jump_Idle"
		]
		for anim_name: StringName in _anim_player.get_animation_list():
			var s := String(anim_name)
			var anim := _anim_player.get_animation(anim_name)
			if anim != null:
				anim.loop_mode = Animation.LOOP_LINEAR if s in looping else Animation.LOOP_NONE
		_build_animation_tree()

	var skel := _find_skeleton(_character_root)
	if skel != null:
		_hand_r_attach = BoneAttachment3D.new()
		_hand_r_attach.bone_name = "handslot.r"
		skel.add_child(_hand_r_attach)

	camera_manager.bind_character_visual(_character_root)


func _build_animation_tree() -> void:
	if _anim_player == null or _character_root == null:
		return
	var blend_tree := AnimationNodeBlendTree.new()

	# 2D BlendSpace for silky velocity-driven locomotion (Idle -> Walk -> Run/Sprint -> Strafe/Back)
	var bs2d := AnimationNodeBlendSpace2D.new()
	bs2d.min_space = Vector2(-1.2, -1.0)
	bs2d.max_space = Vector2(1.2, 1.2)
	bs2d.blend_mode = AnimationNodeBlendSpace2D.BLEND_MODE_INTERPOLATED

	var pts: Array[Dictionary] = [
		{"anim": "Idle_A", "pos": Vector2(0.0, 0.0)},
		{"anim": "Walking_A", "pos": Vector2(0.0, 0.55)},
		{"anim": "Running_A", "pos": Vector2(0.0, 1.0)},
		{"anim": "Walking_Backwards", "pos": Vector2(0.0, -0.55)},
		{"anim": "Running_Strafe_Left", "pos": Vector2(-0.85, 0.15)},
		{"anim": "Running_Strafe_Right", "pos": Vector2(0.85, 0.15)},
	]
	for pt in pts:
		var aname: String = String(pt["anim"])
		if _anim_player.has_animation(aname):
			var an := AnimationNodeAnimation.new()
			an.animation = aname
			bs2d.add_blend_point(an, pt["pos"] as Vector2)

	var air_anim := AnimationNodeAnimation.new()
	air_anim.animation = "Jump_Idle" if _anim_player.has_animation("Jump_Idle") else "Idle_A"

	var air_blend := AnimationNodeBlend2.new()

	_action_anim_node = AnimationNodeAnimation.new()
	_action_anim_node.animation = "Melee_1H_Attack_Slice_Horizontal" if _anim_player.has_animation("Melee_1H_Attack_Slice_Horizontal") else "Idle_A"

	var oneshot := AnimationNodeOneShot.new()
	oneshot.fadein_time = 0.08
	oneshot.fadeout_time = 0.14

	blend_tree.add_node("Locomotion", bs2d)
	blend_tree.add_node("AirAnim", air_anim)
	blend_tree.add_node("AirBlend", air_blend)
	blend_tree.add_node("ActionAnim", _action_anim_node)
	blend_tree.add_node("ActionOneShot", oneshot)

	blend_tree.connect_node("AirBlend", 0, "Locomotion")
	blend_tree.connect_node("AirBlend", 1, "AirAnim")
	blend_tree.connect_node("ActionOneShot", 0, "AirBlend")
	blend_tree.connect_node("ActionOneShot", 1, "ActionAnim")
	blend_tree.connect_node("output", 0, "ActionOneShot")

	_anim_tree = AnimationTree.new()
	_anim_tree.name = "SurvivalAnimTree"
	_character_root.add_child(_anim_tree)
	_anim_tree.anim_player = _anim_tree.get_path_to(_anim_player)
	_anim_tree.tree_root = blend_tree
	_anim_tree.active = true


func _equip_active_weapon() -> void:
	weapon_id = weapon_slots[active_slot]
	if not GameConfig.WEAPONS.has(weapon_id):
		weapon_id = "axe_B"
		weapon_slots[active_slot] = weapon_id
	var wcfg: Dictionary = GameConfig.WEAPONS[weapon_id]
	var wpath: String = String(wcfg["model_path"])

	if _hand_r_attach != null:
		for ch in _hand_r_attach.get_children():
			ch.queue_free()
		var sc := load(wpath) as PackedScene
		if sc != null:
			_hand_r_attach.add_child(sc.instantiate())

	camera_manager.set_fp_weapon_model(wpath)
	var other_id: String = weapon_slots[1 - active_slot]
	var other_name: String = String((GameConfig.WEAPONS.get(other_id, {}) as Dictionary).get("name", "Tool"))
	loadout_changed.emit(String(wcfg["name"]), other_name)


func swap_weapon() -> void:
	if _is_dead or get_tree().paused:
		return
	active_slot = 1 - active_slot
	_equip_active_weapon()
	AudioManager.play_sfx("click", -3.0, 0.08)


func _physics_process(delta: float) -> void:
	if _is_dead or _world_ref == null:
		return

	_attack_cd = maxf(0.0, _attack_cd - delta)
	_action_anim_lock = maxf(0.0, _action_anim_lock - delta)
	_hurt_iframe = maxf(0.0, _hurt_iframe - delta)
	if _combo_reset_timer > 0.0:
		_combo_reset_timer -= delta
		if _combo_reset_timer <= 0.0:
			_combo_step = 0

	is_grounded = is_on_floor() or (_ground_ray != null and _ground_ray.is_colliding())
	is_in_water = global_position.y < (_world_ref.get_sea_level() - 0.18)

	var input_vec := move_input
	if input_vec.length_squared() < 0.01:
		var ix := 0.0
		var iy := 0.0
		if Input.is_key_pressed(KEY_D) or Input.is_action_pressed("ui_right"):
			ix += 1.0
		if Input.is_key_pressed(KEY_A) or Input.is_action_pressed("ui_left"):
			ix -= 1.0
		if Input.is_key_pressed(KEY_S) or Input.is_action_pressed("ui_down"):
			iy += 1.0
		if Input.is_key_pressed(KEY_W) or Input.is_action_pressed("ui_up"):
			iy -= 1.0
		input_vec = Vector2(ix, iy)
		if input_vec.length() > 1.0:
			input_vec = input_vec.normalized()

	var fwd := camera_manager.get_forward_flat()
	var right := camera_manager.get_right_flat()
	var move_dir := (right * input_vec.x - fwd * input_vec.y)
	if move_dir.length() > 1.0:
		move_dir = move_dir.normalized()

	var wants_sprint := sprint_toggled or Input.is_key_pressed(KEY_SHIFT)
	var is_moving := move_dir.length_squared() > 0.04
	var is_sprinting := is_moving and wants_sprint and stamina > 4.0 and not is_in_water
	var spd := SPRINT_SPEED if is_sprinting else WALK_SPEED
	if is_in_water:
		spd *= 0.62

	if is_sprinting:
		stamina = maxf(0.0, stamina - 18.0 * delta)
	else:
		stamina = minf(max_stamina, stamina + 16.0 * delta)

	velocity.x = move_dir.x * spd
	velocity.z = move_dir.z * spd

	if not is_on_floor():
		velocity.y -= GRAVITY * delta
		_air_fall_speed = maxf(_air_fall_speed, -velocity.y)
	elif velocity.y < 0.0:
		velocity.y = -0.2

	if global_position.y < -16.0:
		var safe_h: float = _world_ref.sample_ground_height(global_position.x, global_position.z)
		global_position.y = safe_h + 1.5
		velocity.y = 0.0

	move_and_slide()

	# Touchdown detection -> Jump_Land animation + spring camera dip + dust/splash VFX + surface landing SFX
	var now_grounded := is_on_floor() or (_ground_ray != null and _ground_ray.is_colliding())
	if now_grounded and not _was_grounded and _air_fall_speed > 3.5:
		camera_manager.trigger_land_dip(clampf(_air_fall_speed * 0.018, 0.08, 0.24))
		if _world_ref.has_method("spawn_step_vfx"):
			_world_ref.spawn_step_vfx(global_position, is_in_water)
		var land_surf: String = _world_ref.get_surface_type(global_position) if _world_ref.has_method("get_surface_type") else ("water" if is_in_water else "grass")
		AudioManager.play_footstep(land_surf, true)
		if _action_anim_lock <= 0.0:
			_action_anim_lock = 0.16
			_play_anim("Jump_Land", true, 0.08)
		_air_fall_speed = 0.0
	_was_grounded = now_grounded

	# Footstep dust / water splash & surface-synced footstep audio while moving on ground
	if is_moving and now_grounded:
		_step_timer -= delta
		if _step_timer <= 0.0:
			_step_timer = 0.28 if is_sprinting else 0.46
			var surf: String = _world_ref.get_surface_type(global_position) if _world_ref.has_method("get_surface_type") else ("water" if is_in_water else "grass")
			AudioManager.play_footstep(surf, is_sprinting)
			if is_sprinting or is_in_water:
				if _world_ref.has_method("spawn_step_vfx"):
					_world_ref.spawn_step_vfx(global_position, is_in_water)
	else:
		_step_timer = 0.12

	# Character facing
	if _character_root != null:
		if camera_manager.mode == CameraManager.CameraMode.THIRD_PERSON:
			if is_moving and _action_anim_lock <= 0.0:
				var target_y := atan2(move_dir.x, move_dir.z)
				_character_root.rotation.y = lerp_angle(_character_root.rotation.y, target_y, minf(1.0, delta * 12.0))
			elif _action_anim_lock > 0.0:
				_character_root.rotation.y = lerp_angle(_character_root.rotation.y, atan2(fwd.x, fwd.z), minf(1.0, delta * 18.0))
		else:
			_character_root.rotation.y = atan2(fwd.x, fwd.z)

	camera_manager.update_rig(delta, is_moving and now_grounded, is_sprinting, input_vec.x)
	_update_locomotion_animation(delta, now_grounded, is_moving, is_sprinting, input_vec)

	# Survival hunger & campfire warmth regen
	_hunger_tick += delta
	if _hunger_tick >= 1.0:
		_hunger_tick = 0.0
		hunger = maxf(0.0, hunger - (0.38 if is_sprinting else 0.16))
		if hunger <= 0.0:
			hp = maxf(1.0, hp - 1.2)
		if _world_ref.is_near_campfire(global_position):
			_campfire_heal_accum += 4.5
			if _campfire_heal_accum >= 4.0 and hp < max_hp:
				hp = minf(max_hp, hp + 4.0)
				_campfire_heal_accum = 0.0
		stats_changed.emit(hp, max_hp, stamina, max_stamina, hunger)


func _update_locomotion_animation(delta: float, grounded: bool, is_moving: bool, is_sprinting: bool, input_vec: Vector2) -> void:
	if _anim_tree != null and _anim_tree.active:
		var target_blend := Vector2.ZERO
		if is_moving:
			if camera_manager.mode == CameraManager.CameraMode.THIRD_PERSON:
				# In TPP the character rotates toward movement direction -> smooth Walk -> Sprint forward blend
				target_blend = Vector2(0.0, 1.0 if is_sprinting else 0.55)
			else:
				# In FPP (or strafe-locked), drive full 2D directional BlendSpace (forward/back/strafe/sprint)
				if is_sprinting:
					target_blend = Vector2(input_vec.x * 0.35, 1.0)
				elif input_vec.y > 0.45 and absf(input_vec.x) < 0.4:
					target_blend = Vector2(0.0, -0.55)
				elif absf(input_vec.x) > 0.65 and absf(input_vec.y) < 0.35:
					target_blend = Vector2(0.85 if input_vec.x > 0.0 else -0.85, 0.15)
				else:
					target_blend = Vector2(input_vec.x * 0.3, 0.55)
		_blend_loco = _blend_loco.lerp(target_blend, minf(1.0, delta * 10.0))
		_anim_tree.set("parameters/Locomotion/blend_position", _blend_loco)
		_air_blend = lerpf(_air_blend, 0.0 if grounded else 1.0, minf(1.0, delta * 12.0))
		_anim_tree.set("parameters/AirBlend/blend_amount", _air_blend)
		return

	# Fallback when AnimationTree is unavailable
	if _action_anim_lock > 0.0:
		return
	if not grounded:
		_play_anim("Jump_Idle", false, 0.14)
		return
	if is_moving:
		if is_sprinting:
			_play_anim("Running_A", false, 0.12)
		elif input_vec.y > 0.45 and absf(input_vec.x) < 0.4:
			_play_anim("Walking_Backwards", false, 0.12)
		elif absf(input_vec.x) > 0.65 and absf(input_vec.y) < 0.35:
			_play_anim("Running_Strafe_Right" if input_vec.x > 0.0 else "Running_Strafe_Left", false, 0.12)
		else:
			_play_anim("Walking_A", false, 0.14)
	else:
		_play_anim("Idle_A", false, 0.20)


func trigger_jump() -> void:
	if _is_dead or get_tree().paused:
		return
	if is_grounded and stamina >= 8.0:
		velocity.y = JUMP_VELOCITY
		stamina = maxf(0.0, stamina - 8.0)
		_action_anim_lock = 0.18
		_play_anim("Jump_Start", true, 0.06)
		AudioManager.play_sfx("dodge", -6.0, 0.10)
		if _world_ref != null and _world_ref.has_method("spawn_step_vfx"):
			_world_ref.spawn_step_vfx(global_position, is_in_water)


# STRICTLY MANUAL ATTACK / HARVEST (3-Hit Manual Combo + Context Tool Animations!)
func trigger_manual_attack() -> void:
	if _is_dead or get_tree().paused or _attack_cd > 0.0 or _world_ref == null:
		return
	if stamina < 6.0:
		action_message.emit("Low Stamina!")
		return

	_combo_step = (_combo_step % 3) + 1
	_combo_reset_timer = 1.65
	var is_heavy := (_combo_step == 3)

	_attack_cd = 0.44 if is_heavy else 0.36
	_action_anim_lock = 0.34 if is_heavy else 0.26
	stamina = maxf(0.0, stamina - (9.0 if is_heavy else 6.5))
	camera_manager.trigger_fp_swing(_combo_step)
	AudioManager.play_sfx("swing", -3.0 if is_heavy else -4.5, 0.12)

	var aim_origin := camera_manager.get_aim_origin()
	var aim_dir := camera_manager.get_aim_direction()
	if _world_ref.has_method("spawn_swing_vfx"):
		_world_ref.spawn_swing_vfx(global_position, aim_dir, is_heavy, _combo_step)

	# 1. Manual Combat Hit Check
	var dmg := 38.0 if is_heavy else 24.0
	var hit_enemy: bool = _world_ref.try_manual_attack_enemies(global_position, aim_dir, 3.8, dmg, is_heavy)
	if hit_enemy:
		var combat_anim := "Melee_1H_Attack_Jump_Chop" if is_heavy else ("Melee_1H_Attack_Slice_Diagonal" if _combo_step == 2 else "Melee_1H_Attack_Slice_Horizontal")
		_play_anim(combat_anim, true, 0.06)
		camera_manager.add_shake(0.42 if is_heavy else 0.22)
		hit_confirmed.emit(is_heavy)
		stats_changed.emit(hp, max_hp, stamina, max_stamina, hunger)
		return

	# 2. Manual Resource Harvesting Check
	var harvest_pos := global_position + camera_manager.get_forward_flat() * 2.4
	if aim_dir.y < -0.25:
		harvest_pos = aim_origin + aim_dir * 3.0
	var harvest_res: Dictionary = _world_ref.try_harvest_world(harvest_pos, 2.7, 2 if is_heavy else 1)
	if not harvest_res.is_empty():
		var res_kind: String = String(harvest_res.get("resource_kind", "wood"))
		_play_anim("Chop" if res_kind == "wood" else "Pickaxe", true, 0.06)
		camera_manager.add_shake(0.32 if bool(harvest_res.get("destroyed", false)) else 0.18)
		hit_confirmed.emit(bool(harvest_res.get("destroyed", false)))
		if bool(harvest_res.get("destroyed", false)):
			var amt: int = int(harvest_res.get("amount", 2))
			add_resource(res_kind, amt)
			action_message.emit("Harvested +%d %s" % [amt, res_kind.capitalize()])
		else:
			action_message.emit("Harvesting %s..." % res_kind.capitalize())
	else:
		var swing_anim := "Melee_1H_Attack_Chop" if is_heavy else ("Melee_1H_Attack_Slice_Diagonal" if _combo_step == 2 else "Melee_1H_Attack_Slice_Horizontal")
		_play_anim(swing_anim, true, 0.08)

	stats_changed.emit(hp, max_hp, stamina, max_stamina, hunger)


func trigger_interact() -> void:
	if _is_dead or get_tree().paused or _world_ref == null:
		return
	var msg: String = _world_ref.try_player_interact(self)
	if msg != "":
		_action_anim_lock = 0.35
		_play_anim("PickUp", true, 0.08)
		camera_manager.trigger_fp_use_item()
		action_message.emit(msg)


func eat_berry() -> void:
	if _is_dead or get_tree().paused:
		return
	if berries <= 0:
		action_message.emit("No Berries! Press USE in forest/grassland to forage.")
		return
	berries -= 1
	hunger = minf(100.0, hunger + 28.0)
	hp = minf(max_hp, hp + 18.0)
	_action_anim_lock = 0.38
	_play_anim("Use_Item", true, 0.08)
	camera_manager.trigger_fp_use_item()
	if _world_ref != null and _world_ref.has_method("spawn_heal_vfx"):
		_world_ref.spawn_heal_vfx(global_position)
	AudioManager.play_sfx("pickup_chime", -4.0, 0.08)
	action_message.emit("Ate Wild Berries (+28 Food, +18 HP)")
	_emit_all_state()


func try_build_structure(kind: String) -> void:
	if _is_dead or get_tree().paused or _world_ref == null:
		return
	var need_wood := 3 if kind == "campfire" else 5
	var need_stone := 2 if kind == "campfire" else 0
	if wood < need_wood or stone < need_stone:
		action_message.emit("Need %d Wood, %d Stone for %s" % [need_wood, need_stone, kind.capitalize()])
		return

	var fwd := camera_manager.get_forward_flat()
	var place_pos := global_position + fwd * 3.2
	place_pos.y = _world_ref.sample_ground_height(place_pos.x, place_pos.z)
	if place_pos.y < _world_ref.get_sea_level() + 0.2:
		action_message.emit("Cannot build underwater!")
		return

	wood -= need_wood
	stone -= need_stone
	_action_anim_lock = 0.40
	_play_anim("Hammer", true, 0.08)
	camera_manager.trigger_fp_swing(3)
	_world_ref.place_built_structure(kind, place_pos, atan2(fwd.x, fwd.z))
	AudioManager.play_sfx("upgrade", -4.0, 0.06)
	action_message.emit("Built %s!" % kind.capitalize())
	_emit_all_state()


func add_resource(res_kind: String, amount: int) -> void:
	match res_kind:
		"wood":
			wood += amount
		"stone":
			stone += amount
		"ore":
			ore += amount
		"berries":
			berries += amount
	inventory_changed.emit(wood, stone, ore, berries)
	if amount > 0:
		resource_gained.emit("+%d %s" % [amount, res_kind.capitalize()])


func take_damage(amount: float) -> void:
	if _is_dead or _hurt_iframe > 0.0:
		return
	_hurt_iframe = 0.55
	hp = maxf(0.0, hp - amount)
	camera_manager.add_shake(0.55)
	damaged_flash.emit()
	_action_anim_lock = 0.22
	_play_anim("Hit_A", true, 0.06)
	AudioManager.play_sfx("hurt", -3.0, 0.08)
	stats_changed.emit(hp, max_hp, stamina, max_stamina, hunger)
	if hp <= 0.0:
		_is_dead = true
		_play_anim("Death_A", true, 0.08)
		AudioManager.play_sfx("game_over", -2.0, 0.0)
		player_died.emit()


func serialize_state() -> Dictionary:
	return {
		"pos": [global_position.x, global_position.y, global_position.z],
		"yaw": camera_manager.yaw,
		"pitch": camera_manager.pitch,
		"camera_mode": camera_manager.get_mode_name(),
		"hp": hp,
		"stamina": stamina,
		"hunger": hunger,
		"wood": wood,
		"stone": stone,
		"ore": ore,
		"berries": berries,
		"weapon_id": weapon_slots[0],
		"secondary_weapon_id": weapon_slots[1],
		"hero_id": hero_id,
	}


func _emit_all_state() -> void:
	stats_changed.emit(hp, max_hp, stamina, max_stamina, hunger)
	inventory_changed.emit(wood, stone, ore, berries)


func _play_anim(anim_name: String, force: bool = false, blend: float = 0.14) -> void:
	if _anim_player == null or not _anim_player.has_animation(anim_name):
		return
	if anim_name == "Death_A":
		if _anim_tree != null:
			_anim_tree.active = false
		_current_anim = anim_name
		_anim_player.play(anim_name, blend)
		return
	if _anim_tree != null and _anim_tree.active and _action_anim_node != null:
		_action_anim_node.animation = anim_name
		_anim_tree.set("parameters/ActionOneShot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
		_current_anim = anim_name
		return
	if not force and _current_anim == anim_name and _anim_player.is_playing():
		return
	_current_anim = anim_name
	_anim_player.play(anim_name, blend)


func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node
	for c in node.get_children():
		var f := _find_skeleton(c)
		if f != null:
			return f
	return null
