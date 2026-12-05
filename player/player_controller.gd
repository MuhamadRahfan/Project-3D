class_name PlayerController
extends CharacterBody3D

signal stats_changed(hp: float, max_hp: float, stamina: float, max_stamina: float, hunger: float)
signal loadout_changed(active_name: String, backup_name: String)
signal hotbar_changed(active_index: int, slots_state: Array)
signal action_message(msg: String)
signal hit_confirmed(heavy: bool)
signal damaged_flash
signal player_died
signal sprint_state_changed(active: bool)
signal rpg_state_changed(level: int, cur_exp: int, next_exp: int, gold: int, potions: int, sp: int, essence: int)
signal skill_cooldowns_changed(cd1: float, max1: float, cd2: float, max2: float, cd3: float, max3: float)
signal lock_on_changed(target_name: String, locked: bool)

const GRAVITY := 22.0
const WALK_SPEED := 6.0
const SPRINT_SPEED := 9.2
const JUMP_VELOCITY := 8.2
const HOTBAR_SIZE := 9

const DEFAULT_HOTBAR: Array[String] = [
	"",
	"torch",
	"potion",
	"",
	"",
	"",
	"",
	"",
	"",
]

const ITEM_ORDER: Array[String] = [
	"torch", "potion",
]

const ITEM_CATALOG: Dictionary = {
	"torch": {
		"id": "torch",
		"name": "Adventurer Torch",
		"short_name": "Torch",
		"action_label": "TORCH",
		"icon": "torch",
		"kind": "light",
		"specialty": "torch",
		"weapon_id": "",
		"desc": "Handheld Flame • Illuminates Crypts & Darkness",
		"accent": Color(1.0, 0.68, 0.24),
	},
	"potion": {
		"id": "potion",
		"name": "Crimson Flask",
		"short_name": "Flask",
		"action_label": "HEAL",
		"icon": "berries",
		"kind": "potion",
		"specialty": "heal",
		"desc": "Restores 45% Max HP & +30 Stamina",
		"accent": Color(0.96, 0.24, 0.42),
	},
}

var hero_id: String = "Assassin"
var max_hp: float = 100.0
var hp: float = 100.0
var max_stamina: float = 100.0
var stamina: float = 100.0
var hunger: float = 100.0

var weapon_slots: Array[String] = ["", "", ""]
var hotbar_items: Array[String] = []
var active_slot: int = 0
var active_hotbar_slot: int = 0
var weapon_id: String = ""

var rpg_mode_enabled: bool = true
var rpg_stats: RPGStats = null
var rpg_equipment: RPGEquipment = null
var rpg_skill_tree: RPGSkillTree = null

var move_input: Vector2 = Vector2.ZERO
var sprint_toggled: bool = false
var sprint_mode: int = ControlSettings.SprintMode.TOGGLE
var sprint_held_mobile: bool = false
var joystick_auto_sprint: bool = false
var is_sprinting_active: bool = false
var is_grounded: bool = false
var is_in_water: bool = false
var is_swimming: bool = false
var water_ripple_strength: float = 0.0

var camera_manager: CameraManager = null

var _world_ref: Node = null
var _character_root: Node3D = null
var _model_scale: float = 0.94
var _anim_player: AnimationPlayer = null
var _anim_tree: AnimationTree = null
var _action_anim_node: AnimationNodeAnimation = null
var _dodge_anim_node: AnimationNodeAnimation = null
var _hand_r_attach: BoneAttachment3D = null
var _ground_ray: RayCast3D = null
var _col_shape: CollisionShape3D = null

var _attack_cd: float = 0.0
var _skill1_cd: float = 0.0
var _skill2_cd: float = 0.0
var _skill3_cd: float = 0.0
var _dash_vel: Vector3 = Vector3.ZERO
var _roll_timer: float = 0.0
var _roll_duration: float = 0.40
var _stamina_regen_delay: float = 0.0
var _active_attack: Dictionary = {}
var _locked_target: Node3D = null
var _action_anim_lock: float = 0.0
var _combo_step: int = 0
var _combo_reset_timer: float = 0.0
var _hurt_iframe: float = 0.0
var _sanctuary_heal_accum: float = 0.0
var _rest_tick: float = 0.0
var _step_timer: float = 0.0
var _blend_loco: Vector2 = Vector2.ZERO
var _air_blend: float = 0.0
var _was_grounded: bool = true
var _was_in_water: bool = false
var _air_fall_speed: float = 0.0
var _current_anim: String = ""
var _is_dead: bool = false
var _last_emitted_sprint: bool = false


func _ready() -> void:
	ensure_ready()


func ensure_ready() -> void:
	if _col_shape != null:
		return
	collision_layer = 1
	collision_mask = 2 | 4 | 8
	floor_max_angle = deg_to_rad(52.0)

	ensure_rpg_initialized()

	if hotbar_items.is_empty():
		hotbar_items.assign(DEFAULT_HOTBAR)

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
	camera_manager.bind_player_collider(self)
	camera_manager.ensure_rig()


func ensure_rpg_initialized() -> void:
	if rpg_stats == null:
		rpg_stats = RPGStats.new()
		rpg_stats.leveled_up.connect(_on_rpg_leveled_up)
	if rpg_equipment == null:
		rpg_equipment = RPGEquipment.new()
	if rpg_skill_tree == null:
		rpg_skill_tree = RPGSkillTree.new()
	rpg_stats.recalculate(rpg_equipment, rpg_skill_tree)
	max_hp = rpg_stats.max_hp
	max_stamina = rpg_stats.max_stamina


func load_rpg_data(rpg_dict: Dictionary) -> void:
	ensure_rpg_initialized()
	rpg_mode_enabled = bool(rpg_dict.get("rpg_mode", true))
	var eq_d: Variant = rpg_dict.get("equipment", null)
	if eq_d is Dictionary:
		rpg_equipment.from_dict(eq_d as Dictionary)
	else:
		rpg_equipment.reset_new_adventurer()
	var sk_d: Variant = rpg_dict.get("skills", null)
	if sk_d is Dictionary:
		rpg_skill_tree.from_dict(sk_d as Dictionary)
	else:
		rpg_skill_tree.reset()
	var st_d: Variant = rpg_dict.get("stats", null)
	if st_d is Dictionary:
		rpg_stats.from_dict(st_d as Dictionary, rpg_equipment, rpg_skill_tree)
	else:
		rpg_stats.reset_new_character()
		rpg_stats.recalculate(rpg_equipment, rpg_skill_tree)
	_sync_rpg_totals(false)


func _sync_rpg_totals(refill_on_grow: bool = false) -> void:
	if rpg_stats == null:
		return
	var prev_max := max_hp
	rpg_stats.recalculate(rpg_equipment, rpg_skill_tree)
	max_hp = rpg_stats.max_hp
	max_stamina = rpg_stats.max_stamina
	if refill_on_grow and max_hp > prev_max:
		hp = minf(max_hp, hp + (max_hp - prev_max))
	hp = clampf(hp, 1.0 if not _is_dead else 0.0, max_hp)
	stamina = clampf(stamina, 0.0, max_stamina)
	_emit_rpg_state()
	stats_changed.emit(hp, max_hp, stamina, max_stamina, hunger)


func _on_rpg_leveled_up(new_level: int, total_sp: int) -> void:
	max_hp = rpg_stats.max_hp
	max_stamina = rpg_stats.max_stamina
	hp = max_hp
	stamina = max_stamina
	_play_sfx("upgrade", -1.5, 0.04)
	if _world_ref != null and _world_ref.has_method("spawn_heal_vfx"):
		_world_ref.spawn_heal_vfx(global_position)
	action_message.emit("LEVEL UP! Level %d (+1 SP, +2 Attr Pts • SP: %d)" % [new_level, total_sp])
	_emit_all_state()


func allocate_rpg_attribute(attr_id: String) -> bool:
	ensure_rpg_initialized()
	if not rpg_stats.allocate_attribute(attr_id, rpg_equipment, rpg_skill_tree):
		return false
	_sync_rpg_totals(true)
	_play_sfx("upgrade", -4.0, 0.06)
	return true


func grant_rpg_reward(reward: Dictionary) -> void:
	ensure_rpg_initialized()
	var exp_amt := int(reward.get("exp", 0))
	var gold_amt := int(reward.get("gold", 0))
	var ess_amt := int(reward.get("essence", 0))
	var pot_amt := int(reward.get("potions", 0))
	var w_id := String(reward.get("weapon", ""))
	var a_id := String(reward.get("armor", ""))

	if gold_amt > 0:
		var bonus_g := roundi(float(gold_amt) * rpg_stats.reward_bonus_mult)
		rpg_equipment.add_gold(bonus_g)
	if ess_amt > 0:
		rpg_equipment.add_essence(ess_amt)
	if pot_amt > 0:
		rpg_equipment.add_potions(pot_amt)
		# Place potion on hotbar if slot 3 or empty slot is free
		if not hotbar_items.has("potion"):
			var empty_i := hotbar_items.find("")
			if empty_i >= 1:
				hotbar_items[empty_i] = "potion"
	if w_id != "" and RPGEquipment.WEAPON_CATALOG.has(w_id):
		var had_any := not rpg_equipment.owned_weapons.is_empty()
		rpg_equipment.grant_weapon(w_id, true)
		if not had_any or hotbar_items[0] == "":
			hotbar_items[0] = w_id
			active_hotbar_slot = 0
		elif not hotbar_items.has(w_id):
			var empty_slot := hotbar_items.find("")
			if empty_slot >= 0:
				hotbar_items[empty_slot] = w_id
		equip_rpg_weapon(w_id)
	if a_id != "" and RPGEquipment.ARMOR_CATALOG.has(a_id):
		rpg_equipment.grant_armor(a_id, true)
		_sync_rpg_totals(true)
	if exp_amt > 0:
		rpg_stats.add_exp(exp_amt, rpg_equipment, rpg_skill_tree)
	_sync_rpg_totals(false)
	_emit_all_state()


func equip_rpg_weapon(wid: String) -> void:
	ensure_rpg_initialized()
	if not rpg_equipment.equip_weapon(wid):
		return
	if wid != "":
		var existing := hotbar_items.find(wid)
		if existing >= 0:
			active_hotbar_slot = existing
		else:
			hotbar_items[0] = wid
			active_hotbar_slot = 0
	_sync_rpg_totals(false)
	_equip_hotbar_item(true)


func equip_rpg_armor(aid: String) -> void:
	ensure_rpg_initialized()
	if not rpg_equipment.equip_armor(aid):
		return
	_sync_rpg_totals(true)
	action_message.emit("Equipped Armor: " + rpg_equipment.get_armor_display_name(aid))


func _emit_rpg_state() -> void:
	if rpg_stats != null and rpg_equipment != null:
		rpg_state_changed.emit(
			rpg_stats.level,
			rpg_stats.current_exp,
			rpg_stats.get_exp_to_next_level(),
			rpg_equipment.gold,
			rpg_equipment.potions,
			rpg_stats.skill_points,
			rpg_equipment.monster_essence
		)


func apply_control_settings(settings: ControlSettings) -> void:
	if settings == null:
		return
	sprint_mode = settings.sprint_mode
	if sprint_mode == ControlSettings.SprintMode.HOLD:
		sprint_toggled = false
	if camera_manager != null:
		camera_manager.apply_control_settings(settings)
	_sync_sprint_signal()


func set_mobile_sprint_held(held: bool) -> void:
	if _is_dead:
		sprint_held_mobile = false
		return
	if is_inside_tree() and get_tree().paused:
		sprint_held_mobile = false
		return
	match sprint_mode:
		ControlSettings.SprintMode.HOLD:
			sprint_held_mobile = held
		ControlSettings.SprintMode.TOGGLE:
			if held:
				sprint_toggled = not sprint_toggled
		ControlSettings.SprintMode.AUTO_PUSH:
			if held:
				sprint_toggled = not sprint_toggled
	_sync_sprint_signal()


func toggle_sprint() -> void:
	if _is_dead:
		return
	if is_inside_tree() and get_tree().paused:
		return
	sprint_toggled = not sprint_toggled
	_sync_sprint_signal()


func _sync_sprint_signal() -> void:
	var active_ind := sprint_toggled or sprint_held_mobile or joystick_auto_sprint or is_sprinting_active
	if active_ind != _last_emitted_sprint:
		_last_emitted_sprint = active_ind
		sprint_state_changed.emit(active_ind)


func setup_player(world_node: Node, saved_data: Dictionary) -> void:
	ensure_ready()
	_world_ref = world_node
	_is_dead = false
	_col_shape.disabled = false
	_combo_step = 0
	_combo_reset_timer = 0.0
	_action_anim_lock = 0.0
	_blend_loco = Vector2.ZERO
	_air_blend = 0.0
	_was_grounded = true
	_was_in_water = false
	is_in_water = false
	is_swimming = false
	water_ripple_strength = 0.0

	hero_id = String(saved_data.get("hero_id", "Assassin"))
	hp = clampf(float(saved_data.get("hp", 100.0)), 10.0, max_hp)
	stamina = clampf(float(saved_data.get("stamina", 100.0)), 0.0, max_stamina)
	hunger = 100.0

	var w0: String = String(saved_data.get("weapon_id", ""))
	var w1: String = String(saved_data.get("secondary_weapon_id", ""))
	var w2: String = String(saved_data.get("tertiary_weapon_id", ""))
	if w2 == "pickaxe":
		w2 = "hammer_A"
	weapon_slots.assign([w0, w1, w2])

	hotbar_items.clear()
	var saved_hb: Variant = saved_data.get("hotbar_items", null)
	if saved_hb is Array and (saved_hb as Array).size() == HOTBAR_SIZE:
		for item_v in (saved_hb as Array):
			var sid := String(item_v)
			if sid == "pickaxe":
				sid = "hammer_A"
			elif sid == "berries":
				sid = "potion"
			if sid == "" or ITEM_CATALOG.has(sid) or RPGEquipment.WEAPON_CATALOG.has(sid):
				hotbar_items.append(sid)
			else:
				hotbar_items.append("")
	else:
		hotbar_items.assign(DEFAULT_HOTBAR)

	active_hotbar_slot = clampi(int(saved_data.get("hotbar_slot", 0)), 0, HOTBAR_SIZE - 1)
	active_slot = clampi(active_hotbar_slot, 0, weapon_slots.size() - 1)

	var pos := SaveSystem.array_to_vec3(saved_data.get("pos", [0.0, 6.0, 0.0]), Vector3(0.0, 6.0, 0.0))
	if is_inside_tree():
		global_position = pos
	else:
		position = pos
	velocity = Vector3.ZERO
	_roll_timer = 0.0
	_stamina_regen_delay = 0.0
	_active_attack.clear()
	clear_lock_on()

	camera_manager.yaw = float(saved_data.get("yaw", 0.0))
	camera_manager.pitch = float(saved_data.get("pitch", -0.14))
	camera_manager.set_camera_mode_by_name(String(saved_data.get("camera_mode", "TPP")))

	_mount_character_model()
	_equip_hotbar_item(false)
	_emit_all_state()


func _mount_character_model() -> void:
	if _character_root != null:
		_character_root.queue_free()
		_character_root = null
	_hand_r_attach = null
	_anim_player = null
	_anim_tree = null
	_action_anim_node = null
	_dodge_anim_node = null

	var gc := get_node_or_null("/root/GameConfig") if is_inside_tree() else null
	var model_path := "res://assets/heroes/hooded-rogue-assassin.glb"
	var anim_path := "res://assets/anim_generated/Assassin.res"
	_model_scale = 0.94
	if gc != null:
		var heroes: Dictionary = gc.HEROES as Dictionary
		var fallback_cfg: Dictionary = heroes.get("Assassin", heroes["Knight"]) as Dictionary
		var cfg: Dictionary = heroes.get(hero_id, fallback_cfg) as Dictionary
		model_path = String(cfg.get("model_path", model_path))
		anim_path = String(cfg.get("anim_path", anim_path))
		_model_scale = float(cfg.get("model_scale", 1.0))
	var packed := load(model_path) as PackedScene
	if packed == null:
		return

	_character_root = Node3D.new()
	_character_root.name = "CharacterPivot"
	add_child(_character_root)

	var vis := packed.instantiate() as Node3D
	vis.scale = Vector3.ONE * _model_scale
	_character_root.add_child(vis)

	var skel := _find_skeleton(vis)
	if skel != null and anim_path != "" and ResourceLoader.exists(anim_path):
		_anim_player = AnimationPlayer.new()
		_anim_player.name = "SurvivalAnimPlayer"
		vis.add_child(_anim_player)
		_anim_player.root_node = NodePath("..")
		var lib := load(anim_path) as AnimationLibrary
		if lib != null:
			_anim_player.add_animation_library("", lib.duplicate(false))
			var looping := [
				"Idle_A", "Idle_B", "Walking_A", "Walking_Backwards",
				"Running_A", "Running_B", "Running_Strafe_Left", "Running_Strafe_Right",
				"Jump_Idle", "UAL_Walk", "UAL_Sprint", "UAL_Sword_Idle"
			]
			for anim_name: StringName in _anim_player.get_animation_list():
				var s := String(anim_name)
				var anim := _anim_player.get_animation(anim_name)
				if anim != null:
					anim.loop_mode = Animation.LOOP_LINEAR if s in looping else Animation.LOOP_NONE
			_build_animation_tree(vis)
		_hand_r_attach = BoneAttachment3D.new()
		_hand_r_attach.bone_name = "handslot.r"
		skel.add_child(_hand_r_attach)

	camera_manager.bind_character_visual(_character_root)


func _build_animation_tree(anim_host: Node3D) -> void:
	if _anim_player == null or anim_host == null:
		return
	var blend_tree := AnimationNodeBlendTree.new()

	# 2D BlendSpace for velocity-driven locomotion (Idle -> Walk -> Run/Sprint -> Strafe/Back)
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
	var action_scale := AnimationNodeTimeScale.new()

	var oneshot := AnimationNodeOneShot.new()
	oneshot.fadein_time = 0.07
	oneshot.fadeout_time = 0.12

	_dodge_anim_node = AnimationNodeAnimation.new()
	if _anim_player.has_animation("Dodge_Roll"):
		_dodge_anim_node.animation = "Dodge_Roll"
	elif _anim_player.has_animation("Dodge_Forward"):
		_dodge_anim_node.animation = "Dodge_Forward"
	else:
		_dodge_anim_node.animation = "Idle_A"
	var dodge_scale := AnimationNodeTimeScale.new()

	var dodge_oneshot := AnimationNodeOneShot.new()
	dodge_oneshot.fadein_time = 0.05
	dodge_oneshot.fadeout_time = 0.10

	blend_tree.add_node("Locomotion", bs2d)
	blend_tree.add_node("AirAnim", air_anim)
	blend_tree.add_node("AirBlend", air_blend)
	blend_tree.add_node("ActionAnim", _action_anim_node)
	blend_tree.add_node("ActionTimeScale", action_scale)
	blend_tree.add_node("ActionOneShot", oneshot)
	blend_tree.add_node("DodgeAnim", _dodge_anim_node)
	blend_tree.add_node("DodgeTimeScale", dodge_scale)
	blend_tree.add_node("DodgeOneShot", dodge_oneshot)

	blend_tree.connect_node("AirBlend", 0, "Locomotion")
	blend_tree.connect_node("AirBlend", 1, "AirAnim")
	blend_tree.connect_node("ActionTimeScale", 0, "ActionAnim")
	blend_tree.connect_node("ActionOneShot", 0, "AirBlend")
	blend_tree.connect_node("ActionOneShot", 1, "ActionTimeScale")
	blend_tree.connect_node("DodgeTimeScale", 0, "DodgeAnim")
	blend_tree.connect_node("DodgeOneShot", 0, "ActionOneShot")
	blend_tree.connect_node("DodgeOneShot", 1, "DodgeTimeScale")
	blend_tree.connect_node("output", 0, "DodgeOneShot")

	_anim_tree = AnimationTree.new()
	_anim_tree.name = "SurvivalAnimTree"
	anim_host.add_child(_anim_tree)
	_anim_tree.anim_player = _anim_tree.get_path_to(_anim_player)
	_anim_tree.tree_root = blend_tree
	_anim_tree.active = true


func _make_empty_entry(index: int) -> Dictionary:
	return {
		"index": index,
		"id": "",
		"name": "Empty Slot",
		"short_name": "Empty",
		"action_label": "HAND",
		"icon": "",
		"kind": "empty",
		"specialty": "empty",
		"desc": "Empty • Press I / INV to Assign",
		"accent": Color(0.55, 0.62, 0.58),
		"count": -1,
		"available": true,
	}


func _build_item_state(item_id: String, slot_index: int = -1) -> Dictionary:
	if item_id == "":
		return _make_empty_entry(slot_index)

	# Resolve RPG Weapon Catalog items dynamically (includes upgrade +N & real ATK!)
	if RPGEquipment.WEAPON_CATALOG.has(item_id):
		var wcfg: Dictionary = RPGEquipment.WEAPON_CATALOG[item_id] as Dictionary
		var disp_name := rpg_equipment.get_weapon_display_name(item_id) if rpg_equipment != null else String(wcfg["name"])
		var atk_val := rpg_equipment.get_weapon_attack(item_id) if rpg_equipment != null else float(wcfg["attack"])
		return {
			"index": slot_index,
			"id": item_id,
			"name": disp_name,
			"short_name": String(wcfg["short_name"]),
			"action_label": "ATTACK",
			"icon": String(wcfg["icon"]),
			"kind": "weapon",
			"specialty": String(wcfg.get("specialty", "combat")),
			"weapon_id": item_id,
			"model_path": String(wcfg["model_path"]),
			"desc": "%s • ATK %.0f" % [String(wcfg["rarity"]), atk_val],
			"accent": wcfg["accent"] as Color,
			"count": -1,
			"available": true,
		}

	if not ITEM_CATALOG.has(item_id):
		return _make_empty_entry(slot_index)
	var base: Dictionary = ITEM_CATALOG[item_id] as Dictionary
	var entry: Dictionary = base.duplicate()
	var kind: String = String(base["kind"])
	var cnt: int = -1
	var available: bool = true
	if kind == "potion":
		cnt = rpg_equipment.potions if rpg_equipment != null else 0
		available = cnt > 0
	entry["index"] = slot_index
	entry["count"] = cnt
	entry["available"] = available
	return entry


func get_active_hotbar_entry() -> Dictionary:
	if hotbar_items.size() < HOTBAR_SIZE:
		hotbar_items.assign(DEFAULT_HOTBAR)
	var idx := clampi(active_hotbar_slot, 0, HOTBAR_SIZE - 1)
	return _build_item_state(hotbar_items[idx], idx)


func get_hotbar_state() -> Array:
	if hotbar_items.size() < HOTBAR_SIZE:
		hotbar_items.assign(DEFAULT_HOTBAR)
	var out: Array = []
	for i in HOTBAR_SIZE:
		out.append(_build_item_state(hotbar_items[i], i))
	return out


func get_inventory_catalog_state() -> Array:
	var out: Array = []
	var seen: Dictionary = {}
	# First list all owned RPG weapons (earned through gameplay!)
	if rpg_equipment != null:
		for wid in rpg_equipment.owned_weapons:
			out.append(_build_item_state(wid, -1))
			seen[wid] = true
	# Then Crimson Flasks and Adventurer Torch
	for item_id in ["potion", "torch"]:
		if not seen.has(item_id):
			out.append(_build_item_state(item_id, -1))
			seen[item_id] = true
	return out


func assign_item_to_hotbar(slot_index: int, item_id: String) -> void:
	if hotbar_items.size() < HOTBAR_SIZE:
		hotbar_items.assign(DEFAULT_HOTBAR)
	var idx := clampi(slot_index, 0, HOTBAR_SIZE - 1)
	if item_id != "" and not ITEM_CATALOG.has(item_id) and not RPGEquipment.WEAPON_CATALOG.has(item_id):
		return
	hotbar_items[idx] = item_id
	if idx == active_hotbar_slot:
		_equip_hotbar_item(true)
	else:
		hotbar_changed.emit(active_hotbar_slot, get_hotbar_state())
	_play_sfx("click", -4.0, 0.08)


func select_hotbar_slot(index: int, quick_use_if_same: bool = false) -> void:
	if _is_dead:
		return
	if is_inside_tree() and get_tree().paused:
		return
	var clamped := clampi(index, 0, HOTBAR_SIZE - 1)
	if clamped == active_hotbar_slot:
		if quick_use_if_same:
			var cur := get_active_hotbar_entry()
			if String(cur["kind"]) == "potion":
				use_health_potion()
		return
	active_hotbar_slot = clamped
	if active_hotbar_slot < weapon_slots.size():
		active_slot = active_hotbar_slot
	_equip_hotbar_item(true)
	_play_sfx("click", -4.0, 0.08)


func cycle_hotbar(step: int) -> void:
	if _is_dead:
		return
	if is_inside_tree() and get_tree().paused:
		return
	var next_idx := (active_hotbar_slot + step) % HOTBAR_SIZE
	if next_idx < 0:
		next_idx += HOTBAR_SIZE
	select_hotbar_slot(next_idx, false)


func _equip_hotbar_item(emit_hotbar: bool = true) -> void:
	var entry := get_active_hotbar_entry()
	var kind: String = String(entry["kind"])
	var slot_id: String = String(entry["id"])

	if _hand_r_attach != null:
		for ch in _hand_r_attach.get_children():
			ch.queue_free()

	if kind == "tool" or kind == "weapon":
		var mapped_w: String = String(entry.get("weapon_id", slot_id))
		weapon_id = mapped_w if mapped_w != "" else "sword_A"
		if rpg_equipment != null and rpg_equipment.has_weapon(weapon_id):
			rpg_equipment.equip_weapon(weapon_id)
			_sync_rpg_totals(false)
		var wpath := String(entry.get("model_path", "res://assets/weapons/%s.gltf" % weapon_id))
		if not ResourceLoader.exists(wpath):
			var gc := get_node_or_null("/root/GameConfig") if is_inside_tree() else null
			if gc != null:
				var weapons: Dictionary = gc.WEAPONS as Dictionary
				if weapons.has(weapon_id):
					wpath = String((weapons[weapon_id] as Dictionary)["model_path"])
		if _hand_r_attach != null and ResourceLoader.exists(wpath):
			var sc := load(wpath) as PackedScene
			if sc != null:
				_hand_r_attach.add_child(sc.instantiate())
		if camera_manager != null and ResourceLoader.exists(wpath):
			camera_manager.set_fp_weapon_model(wpath)
		var next_w_idx := (active_slot + 1) % maxi(1, weapon_slots.size())
		var other_id: String = weapon_slots[next_w_idx] if not weapon_slots.is_empty() else ""
		var other_name: String = String((ITEM_CATALOG.get(other_id, {}) as Dictionary).get("short_name", "Swap"))
		loadout_changed.emit(String(entry["name"]), other_name)
	elif kind == "light":
		if _hand_r_attach != null:
			var t_vis := CameraManager.build_torch_visual(true)
			t_vis.scale = Vector3.ONE * 1.15
			_hand_r_attach.add_child(t_vis)
		if camera_manager != null:
			camera_manager.set_fp_held_prop("torch")
		loadout_changed.emit(String(entry["name"]), "Gear")
	elif kind == "empty":
		if camera_manager != null:
			camera_manager.set_fp_held_prop("")
		loadout_changed.emit("Bare Hand", "Gear")
	else:
		if camera_manager != null:
			var show_prop := "berries" if kind == "potion" else slot_id
			if not bool(entry.get("available", true)):
				show_prop = ""
			camera_manager.set_fp_held_prop(show_prop)
		loadout_changed.emit(String(entry["name"]), "Gear")

	if emit_hotbar:
		hotbar_changed.emit(active_hotbar_slot, get_hotbar_state())


func swap_weapon() -> void:
	if _is_dead:
		return
	if is_inside_tree() and get_tree().paused:
		return
	if active_hotbar_slot >= weapon_slots.size():
		select_hotbar_slot(active_slot, false)
	else:
		active_slot = (active_slot + 1) % weapon_slots.size()
		select_hotbar_slot(active_slot, false)


func _physics_process(delta: float) -> void:
	if _is_dead or _world_ref == null:
		return

	_attack_cd = maxf(0.0, _attack_cd - delta)
	_roll_timer = maxf(0.0, _roll_timer - delta)
	_stamina_regen_delay = maxf(0.0, _stamina_regen_delay - delta)
	_process_active_attack(delta)

	var prev_cds := (_skill1_cd > 0.0 or _skill2_cd > 0.0 or _skill3_cd > 0.0)
	_skill1_cd = maxf(0.0, _skill1_cd - delta)
	_skill2_cd = maxf(0.0, _skill2_cd - delta)
	_skill3_cd = maxf(0.0, _skill3_cd - delta)
	if prev_cds:
		skill_cooldowns_changed.emit(_skill1_cd, 6.0, _skill2_cd, 14.0, _skill3_cd, 1.8)
	_action_anim_lock = maxf(0.0, _action_anim_lock - delta)
	_hurt_iframe = maxf(0.0, _hurt_iframe - delta)
	if _combo_reset_timer > 0.0:
		_combo_reset_timer -= delta
		if _combo_reset_timer <= 0.0:
			_combo_step = 0

	_validate_lock_on()

	is_grounded = is_on_floor() or (_ground_ray != null and _ground_ray.is_colliding())
	var sea_y: float = float(_world_ref.get_sea_level())
	var water_depth: float = sea_y - global_position.y
	is_in_water = water_depth > 0.12
	is_swimming = water_depth > 0.92

	# Water entry splash detection (immediate splash VFX + sound + ripple burst)
	if is_in_water and not _was_in_water:
		water_ripple_strength = 1.0
		if _world_ref.has_method("spawn_step_vfx"):
			_world_ref.spawn_step_vfx(Vector3(global_position.x, sea_y, global_position.z), true)
		_play_footstep("water", true)
	_was_in_water = is_in_water

	var input_vec := move_input
	if input_vec.length_squared() < 0.01:
		var ix := 0.0
		var iy := 0.0
		if InputMap.has_action("move_right") and InputMap.has_action("move_left") and InputMap.has_action("move_forward") and InputMap.has_action("move_back"):
			ix = Input.get_action_strength("move_right") - Input.get_action_strength("move_left")
			iy = Input.get_action_strength("move_back") - Input.get_action_strength("move_forward")
		else:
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

	var pc_shift := (InputMap.has_action("sprint") and Input.is_action_pressed("sprint")) or Input.is_key_pressed(KEY_SHIFT)
	var wants_sprint := false
	match sprint_mode:
		ControlSettings.SprintMode.HOLD:
			wants_sprint = pc_shift or sprint_held_mobile
		ControlSettings.SprintMode.AUTO_PUSH:
			wants_sprint = joystick_auto_sprint or pc_shift or sprint_toggled or sprint_held_mobile
		_:
			wants_sprint = sprint_toggled or pc_shift
	var is_moving := move_dir.length_squared() > 0.04
	var is_sprinting := is_moving and wants_sprint and stamina > 4.0 and not is_in_water and _roll_timer <= 0.0
	is_sprinting_active = is_sprinting
	_sync_sprint_signal()
	var spd := SPRINT_SPEED if is_sprinting else WALK_SPEED
	if is_swimming:
		spd *= 0.72
	elif is_in_water:
		spd *= 0.68

	var regen_mult := rpg_stats.stamina_regen_mult if rpg_stats != null else 1.0
	if is_sprinting:
		stamina = maxf(0.0, stamina - 16.0 * delta)
		_stamina_regen_delay = maxf(_stamina_regen_delay, 0.35)
	elif _stamina_regen_delay <= 0.0:
		stamina = minf(max_stamina, stamina + 20.0 * regen_mult * delta)

	_dash_vel = _dash_vel.lerp(Vector3.ZERO, minf(1.0, delta * 9.5))
	var move_scale := 0.35 if _roll_timer > 0.0 else 1.0
	velocity.x = move_dir.x * spd * move_scale + _dash_vel.x
	velocity.z = move_dir.z * spd * move_scale + _dash_vel.z

	if is_swimming:
		var target_swim_y := sea_y - 0.98
		var buoy := clampf((target_swim_y - global_position.y) * 9.0, -3.5, 6.5)
		velocity.y = lerpf(velocity.y, buoy, minf(1.0, delta * 6.5))
		_air_fall_speed = 0.0
	elif not is_on_floor():
		velocity.y -= GRAVITY * delta
		_air_fall_speed = maxf(_air_fall_speed, -velocity.y)
	elif velocity.y < 0.0:
		velocity.y = -0.2

	if global_position.y < -16.0:
		var safe_h: float = _world_ref.sample_ground_height(global_position.x, global_position.z)
		global_position.y = safe_h + 1.5
		velocity.y = 0.0

	move_and_slide()

	# Smoothly track GPU water ripple intensity when touching/wading/swimming
	var touching_water := global_position.y < (sea_y + 0.18)
	var target_ripple := 0.0
	if touching_water:
		target_ripple = 1.0 if is_moving else 0.36
	water_ripple_strength = lerpf(water_ripple_strength, target_ripple, minf(1.0, delta * 5.0))

	# Touchdown detection
	var now_grounded := is_on_floor() or (_ground_ray != null and _ground_ray.is_colliding())
	if now_grounded and not _was_grounded and _air_fall_speed > 3.5:
		camera_manager.trigger_land_dip(clampf(_air_fall_speed * 0.018, 0.08, 0.24))
		if is_in_water:
			water_ripple_strength = 1.0
		if _world_ref.has_method("spawn_step_vfx"):
			var vfx_p := Vector3(global_position.x, sea_y if is_in_water else global_position.y, global_position.z)
			_world_ref.spawn_step_vfx(vfx_p, is_in_water)
		var land_surf: String = _world_ref.get_surface_type(global_position) if _world_ref.has_method("get_surface_type") else ("water" if is_in_water else "grass")
		_play_footstep(land_surf, true)
		if _action_anim_lock <= 0.0:
			_action_anim_lock = 0.16
			_play_anim("Jump_Land", true, 0.08)
		_air_fall_speed = 0.0
	_was_grounded = now_grounded

	# Footstep dust / water splash & surface-synced audio while walking or swimming
	if is_moving and (now_grounded or is_swimming) and _roll_timer <= 0.0:
		_step_timer -= delta
		if _step_timer <= 0.0:
			_step_timer = 0.42 if is_swimming else (0.28 if is_sprinting else 0.46)
			var surf: String = "water" if (is_in_water or is_swimming) else (_world_ref.get_surface_type(global_position) if _world_ref.has_method("get_surface_type") else "grass")
			_play_footstep(surf, is_sprinting)
			if is_sprinting or is_in_water or is_swimming:
				if _world_ref.has_method("spawn_step_vfx"):
					var splash_p := Vector3(global_position.x, sea_y if (is_in_water or is_swimming) else global_position.y, global_position.z)
					_world_ref.spawn_step_vfx(splash_p, is_in_water or is_swimming)
	else:
		_step_timer = 0.12

	# Character facing (Lock-On strafes facing enemy; free movement faces travel direction in TPP)
	if _character_root != null:
		if camera_manager.mode == CameraManager.CameraMode.THIRD_PERSON:
			if _roll_timer > 0.0 and _dash_vel.length_squared() > 0.2:
				_character_root.rotation.y = lerp_angle(_character_root.rotation.y, atan2(_dash_vel.x, _dash_vel.z), minf(1.0, delta * 20.0))
			elif _locked_target != null and is_instance_valid(_locked_target):
				var to_t := _locked_target.global_position - global_position
				if to_t.length_squared() > 0.05:
					_character_root.rotation.y = lerp_angle(_character_root.rotation.y, atan2(to_t.x, to_t.z), minf(1.0, delta * 14.0))
			elif _action_anim_lock > 0.0:
				_character_root.rotation.y = lerp_angle(_character_root.rotation.y, atan2(fwd.x, fwd.z), minf(1.0, delta * 18.0))
			elif is_moving:
				var target_y := atan2(move_dir.x, move_dir.z)
				_character_root.rotation.y = lerp_angle(_character_root.rotation.y, target_y, minf(1.0, delta * 12.0))
		else:
			_character_root.rotation.y = atan2(fwd.x, fwd.z)

	camera_manager.update_rig(delta, is_moving and (now_grounded or is_swimming), is_sprinting, input_vec.x)
	_update_locomotion_animation(delta, now_grounded or is_swimming, is_moving, is_sprinting, input_vec)

	# Sanctuary Safe Zone gentle healing rest
	_rest_tick += delta
	if _rest_tick >= 1.0:
		_rest_tick = 0.0
		var near_rest: bool = _world_ref.has_method("is_in_sanctuary") and bool(_world_ref.call("is_in_sanctuary", global_position))
		if near_rest:
			_sanctuary_heal_accum += 4.5
			if _sanctuary_heal_accum >= 4.0 and hp < max_hp:
				hp = minf(max_hp, hp + maxf(5.0, max_hp * 0.06))
				_sanctuary_heal_accum = 0.0
		stats_changed.emit(hp, max_hp, stamina, max_stamina, hunger)


func _update_locomotion_animation(delta: float, grounded: bool, is_moving: bool, is_sprinting: bool, input_vec: Vector2) -> void:
	if _anim_tree != null and _anim_tree.active:
		var target_blend := Vector2.ZERO
		if is_moving:
			if camera_manager.mode == CameraManager.CameraMode.THIRD_PERSON and _locked_target == null:
				target_blend = Vector2(0.0, 1.0 if is_sprinting else 0.55)
			else:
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
	if _is_dead:
		return
	if is_inside_tree() and get_tree().paused:
		return
	if (is_grounded or is_swimming) and stamina >= 8.0:
		velocity.y = JUMP_VELOCITY * (0.82 if is_swimming else 1.0)
		stamina = maxf(0.0, stamina - 8.0)
		_action_anim_lock = 0.18
		_play_anim("Jump_Start", true, 0.06, 1.15)
		_play_sfx("dodge", -6.0, 0.10)
		if _world_ref != null and _world_ref.has_method("spawn_step_vfx"):
			_world_ref.spawn_step_vfx(global_position, is_in_water or is_swimming)


func trigger_manual_attack() -> void:
	_execute_primary_action(false)


func trigger_heavy_attack() -> void:
	_execute_primary_action(true)


func _execute_primary_action(force_heavy: bool) -> void:
	if _is_dead or _world_ref == null:
		return
	if is_inside_tree() and get_tree().paused:
		return

	var active_entry := get_active_hotbar_entry()
	var active_kind: String = String(active_entry["kind"])

	if not force_heavy:
		if active_kind == "potion":
			use_health_potion()
			return
		if active_kind == "light":
			_action_anim_lock = 0.30
			_play_anim("Use_Item", true, 0.08, 1.3)
			camera_manager.trigger_fp_use_item()
			action_message.emit("Torch Lighting Area")
			return

	if _attack_cd > 0.0 or _roll_timer > 0.08 or not _active_attack.is_empty():
		return

	var specialty: String = String(active_entry.get("specialty", "empty"))
	if force_heavy:
		_combo_step = 3
		_combo_reset_timer = 1.65
	else:
		_combo_step = (_combo_step % 3) + 1
		_combo_reset_timer = 1.65
	var is_heavy := force_heavy or (_combo_step == 3)
	var stam_cost := 16.0 if force_heavy else (9.5 if is_heavy else 6.5)
	if stamina < stam_cost:
		action_message.emit("Low Stamina!")
		return

	if force_heavy:
		_attack_cd = 0.62
	elif specialty == "combat":
		_attack_cd = 0.42 if is_heavy else 0.32
	elif specialty == "empty":
		_attack_cd = 0.36
	else:
		_attack_cd = 0.44 if is_heavy else 0.36

	stamina = maxf(0.0, stamina - stam_cost)
	_stamina_regen_delay = 0.68 if force_heavy else 0.52

	var combat_anim := _pick_tool_animation(specialty, is_heavy, force_heavy)
	var anim_speed := 1.50 if force_heavy else (1.65 if is_heavy else (1.75 if _combo_step == 2 else 1.85))
	var hit_start := 0.24 if force_heavy else (0.16 if is_heavy else 0.13)
	var hit_end := 0.48 if force_heavy else (0.36 if is_heavy else 0.30)
	var atk_dur := 0.66 if force_heavy else (0.48 if is_heavy else 0.42)
	var cancel_t := 0.46 if force_heavy else (0.34 if is_heavy else 0.28)
	_action_anim_lock = atk_dur * 0.72
	_play_anim(combat_anim, true, 0.06, anim_speed)
	camera_manager.trigger_fp_swing(3 if force_heavy else _combo_step)

	ensure_rpg_initialized()
	var skill_m := 0.65 if specialty == "empty" else (1.18 if force_heavy else 1.0)
	var dmg_roll := rpg_stats.compute_outgoing_damage(is_heavy, skill_m)
	var reach: float = (2.8 if specialty == "empty" else 3.9) + rpg_stats.reach_bonus + (0.45 if force_heavy else 0.0)

	_active_attack = {
		"elapsed": 0.0,
		"hit_start": hit_start,
		"hit_end": hit_end,
		"duration": atk_dur,
		"cancel_time": cancel_t,
		"vfx_fired": false,
		"any_hit": false,
		"hit_targets": {},
		"dmg": float(dmg_roll["amount"]),
		"is_crit": bool(dmg_roll["is_crit"]),
		"reach": reach,
		"is_heavy": is_heavy,
		"force_heavy": force_heavy,
		"specialty": specialty,
		"combo_step": _combo_step,
		"skill_cleave": false,
		"aim_origin": camera_manager.get_aim_origin(),
		"aim_dir": camera_manager.get_aim_direction(),
	}
	stats_changed.emit(hp, max_hp, stamina, max_stamina, hunger)


func _process_active_attack(delta: float) -> void:
	if _active_attack.is_empty() or _world_ref == null:
		return
	_active_attack["elapsed"] = float(_active_attack["elapsed"]) + delta
	var el: float = float(_active_attack["elapsed"])
	var hit_start: float = float(_active_attack["hit_start"])
	var hit_end: float = float(_active_attack["hit_end"])
	var dur: float = float(_active_attack["duration"])

	if el >= hit_start and el <= hit_end:
		var is_heavy: bool = bool(_active_attack["is_heavy"])
		var force_heavy: bool = bool(_active_attack["force_heavy"])
		var is_crit: bool = bool(_active_attack["is_crit"])
		var specialty: String = String(_active_attack["specialty"])
		var dmg: float = float(_active_attack["dmg"])
		var reach: float = float(_active_attack["reach"])
		var aim_dir: Vector3 = camera_manager.get_aim_direction()
		if _locked_target != null and is_instance_valid(_locked_target):
			var to_locked := _locked_target.global_position - global_position
			if to_locked.length_squared() > 0.05:
				aim_dir = to_locked.normalized()

		if not bool(_active_attack["vfx_fired"]):
			_active_attack["vfx_fired"] = true
			_play_sfx("swing", -1.6 if force_heavy else (-3.0 if is_heavy else -4.5), 0.12)
			if _world_ref.has_method("spawn_swing_vfx") and specialty != "empty":
				_world_ref.spawn_swing_vfx(global_position, aim_dir, is_heavy, 3 if force_heavy else int(_active_attack["combo_step"]))

		var hit_targets: Dictionary = _active_attack["hit_targets"] as Dictionary
		var hit_enemy := false
		if bool(_active_attack["skill_cleave"]):
			if _world_ref.has_method("try_attack_dungeon_enemies") and _world_ref.get("dungeon_manager") != null and _world_ref.dungeon_manager.is_in_dungeon:
				hit_enemy = bool(_world_ref.dungeon_manager.try_attack_dungeon_enemies(global_position, Vector3.FORWARD, reach, dmg, true, true, hit_targets))
			elif _world_ref.has_method("try_skill_cleave_enemies") and hit_targets.is_empty():
				hit_enemy = bool(_world_ref.call("try_skill_cleave_enemies", global_position, reach, dmg))
				if hit_enemy:
					hit_targets[-1] = true
		else:
			hit_enemy = bool(_world_ref.try_manual_attack_enemies(global_position, aim_dir, reach, dmg, is_heavy or is_crit, hit_targets))

		if hit_enemy:
			if not bool(_active_attack["any_hit"]):
				_active_attack["any_hit"] = true
				camera_manager.add_shake(0.48 if force_heavy else (0.38 if (is_heavy or is_crit) else 0.22))
				hit_confirmed.emit(is_heavy or is_crit)
				if is_crit:
					action_message.emit("CRITICAL HIT! %.0f DMG" % dmg)
				elif force_heavy:
					action_message.emit("HEAVY STRIKE! %.0f DMG" % dmg)

	if el >= dur:
		_active_attack.clear()


func trigger_skill_1() -> void:
	# Active Skill 1: Power Cleave (unlocked via Blade branch in Skill Tree)
	if _is_dead or _world_ref == null:
		return
	if is_inside_tree() and get_tree().paused:
		return
	ensure_rpg_initialized()
	if not rpg_skill_tree.is_unlocked("power_cleave"):
		action_message.emit("Unlock Power Cleave in Skill Tree [K / RPG]!")
		return
	if _skill1_cd > 0.0:
		action_message.emit("Power Cleave cooling down (%.1fs)" % _skill1_cd)
		return
	if stamina < 18.0:
		action_message.emit("Need 18 Stamina for Power Cleave!")
		return
	_skill1_cd = 6.0
	stamina = maxf(0.0, stamina - 18.0)
	_stamina_regen_delay = 0.65
	_action_anim_lock = 0.50
	var cleave_anim := "Melee_2H_Attack_Spin" if (_anim_player != null and _anim_player.has_animation("Melee_2H_Attack_Spin")) else "Melee_1H_Attack_Jump_Chop"
	_play_anim(cleave_anim, true, 0.06, 1.85)
	camera_manager.trigger_fp_swing(3)
	var dmg_roll := rpg_stats.compute_outgoing_damage(true, 1.55 * rpg_stats.skill_power_mult)
	_active_attack = {
		"elapsed": 0.0,
		"hit_start": 0.20,
		"hit_end": 0.46,
		"duration": 0.62,
		"cancel_time": 0.46,
		"vfx_fired": false,
		"harvest_done": true,
		"any_hit": false,
		"hit_targets": {},
		"dmg": float(dmg_roll["amount"]),
		"is_crit": bool(dmg_roll["is_crit"]),
		"reach": 4.8 + rpg_stats.reach_bonus,
		"is_heavy": true,
		"force_heavy": true,
		"specialty": "combat",
		"combo_step": 3,
		"skill_cleave": true,
		"aim_origin": camera_manager.get_aim_origin(),
		"aim_dir": camera_manager.get_aim_direction(),
	}
	action_message.emit("POWER CLEAVE! (%.0f DMG)" % float(dmg_roll["amount"]))
	skill_cooldowns_changed.emit(_skill1_cd, 6.0, _skill2_cd, 14.0, _skill3_cd, 1.8)
	stats_changed.emit(hp, max_hp, stamina, max_stamina, hunger)


func trigger_skill_2() -> void:
	# Active Skill 2: Grove Mend (unlocked via Warden branch in Skill Tree)
	if _is_dead:
		return
	if is_inside_tree() and get_tree().paused:
		return
	ensure_rpg_initialized()
	if not rpg_skill_tree.is_unlocked("grove_mend"):
		action_message.emit("Unlock Grove Mend in Skill Tree [K / RPG]!")
		return
	if _skill2_cd > 0.0:
		action_message.emit("Grove Mend cooling down (%.1fs)" % _skill2_cd)
		return
	if stamina < 14.0:
		action_message.emit("Need 14 Stamina for Grove Mend!")
		return
	_skill2_cd = 14.0
	stamina = minf(max_stamina, stamina - 14.0 + 35.0)
	var heal_amt := max_hp * 0.38 * rpg_stats.skill_power_mult
	hp = minf(max_hp, hp + heal_amt)
	_action_anim_lock = 0.35
	_play_anim("Use_Item", true, 0.08, 1.3)
	if camera_manager != null:
		camera_manager.trigger_fp_use_item()
	if _world_ref != null and _world_ref.has_method("spawn_heal_vfx"):
		_world_ref.spawn_heal_vfx(global_position)
	_play_sfx("pickup_chime", -2.5, 0.05)
	action_message.emit("GROVE MEND! (+%.0f HP, +35 Stamina)" % heal_amt)
	skill_cooldowns_changed.emit(_skill1_cd, 6.0, _skill2_cd, 14.0, _skill3_cd, 1.8)
	stats_changed.emit(hp, max_hp, stamina, max_stamina, hunger)


func trigger_dodge_roll() -> void:
	trigger_skill_3()


func trigger_skill_3() -> void:
	# Core Soulslike Dodge Roll (always available from Lv.1 with i-frames; supports recovery dodge-cancel)
	if _is_dead:
		return
	if is_inside_tree() and get_tree().paused:
		return
	ensure_rpg_initialized()
	if _skill3_cd > 0.0 or _roll_timer > 0.0:
		return
	if not _active_attack.is_empty() and float(_active_attack.get("elapsed", 0.0)) < float(_active_attack.get("cancel_time", 0.25)):
		return
	var upgraded := rpg_skill_tree.is_unlocked("shadow_dash")
	var cost := 11.0 if upgraded else 15.0
	if stamina < cost:
		action_message.emit("Low Stamina to Roll!")
		return
	_active_attack.clear()
	_action_anim_lock = 0.0
	_skill3_cd = 1.15 if upgraded else 1.45
	stamina = maxf(0.0, stamina - cost)
	_stamina_regen_delay = 0.55
	_roll_duration = 0.40
	_roll_timer = _roll_duration
	_hurt_iframe = 0.52 if upgraded else 0.36
	var fwd := camera_manager.get_forward_flat()
	var dash_dir := fwd
	var ix := move_input.x
	var iy := move_input.y
	if absf(ix) <= 0.04 and absf(iy) <= 0.04:
		ix = Input.get_action_strength("move_right") - Input.get_action_strength("move_left") if InputMap.has_action("move_right") else 0.0
		iy = Input.get_action_strength("move_back") - Input.get_action_strength("move_forward") if InputMap.has_action("move_back") else 0.0
	if absf(ix) > 0.04 or absf(iy) > 0.04:
		var right := camera_manager.get_right_flat()
		dash_dir = (right * ix - fwd * iy).normalized()
	_dash_vel = dash_dir * (18.0 if upgraded else 14.5)

	var dodge_clip := _pick_dodge_animation(ix, iy)
	_play_dodge_anim(dodge_clip, 1.35 if dodge_clip == "Dodge_Roll" else 1.0)
	_play_sfx("dodge", -4.0, 0.08)
	if _world_ref != null and _world_ref.has_method("spawn_step_vfx"):
		_world_ref.spawn_step_vfx(global_position, is_in_water)
	if upgraded:
		action_message.emit("SHADOW ROLL!")
	skill_cooldowns_changed.emit(_skill1_cd, 6.0, _skill2_cd, 14.0, _skill3_cd, 1.8)
	stats_changed.emit(hp, max_hp, stamina, max_stamina, hunger)


func toggle_lock_on() -> void:
	if _is_dead or _world_ref == null:
		return
	if _locked_target != null and is_instance_valid(_locked_target):
		clear_lock_on()
		return
	var candidates: Array = []
	if _world_ref.has_method("get_active_enemies"):
		candidates = _world_ref.call("get_active_enemies") as Array
	var best: Node3D = null
	var best_score := 99999.0
	var cam_fwd := camera_manager.get_forward_flat()
	for e_v in candidates:
		if not (e_v is Node3D) or not is_instance_valid(e_v):
			continue
		var en := e_v as Node3D
		if en.get("active") != true or int(en.get("state")) == 4:
			continue
		var diff := en.global_position - global_position
		var dist := diff.length()
		if dist > 22.0 or dist < 0.2:
			continue
		var dir := Vector3(diff.x, 0.0, diff.z).normalized()
		var align := 1.0 - clampf(cam_fwd.dot(dir), -1.0, 1.0)
		var score := dist + align * 8.0
		if score < best_score:
			best_score = score
			best = en
	if best != null:
		_locked_target = best
		camera_manager.set_lock_target(best)
		var tname := String(best.get("display_name")) if best.get("display_name") != null else "Target"
		lock_on_changed.emit(tname.split(" — ")[0], true)
		_play_sfx("click", -4.0, 0.05)
	else:
		action_message.emit("No Enemy in Lock-On Range")


func clear_lock_on() -> void:
	var was_locked := (_locked_target != null)
	_locked_target = null
	if camera_manager != null:
		camera_manager.set_lock_target(null)
	if was_locked:
		lock_on_changed.emit("", false)


func _validate_lock_on() -> void:
	if _locked_target == null:
		return
	if not is_instance_valid(_locked_target) or _locked_target.get("active") != true or int(_locked_target.get("state")) == 4:
		clear_lock_on()
		return
	if global_position.distance_to(_locked_target.global_position) > 28.0:
		clear_lock_on()


func get_locked_enemy() -> Node3D:
	return _locked_target if (_locked_target != null and is_instance_valid(_locked_target)) else null


func use_health_potion() -> void:
	if _is_dead:
		return
	if is_inside_tree() and get_tree().paused:
		return
	ensure_rpg_initialized()
	if rpg_equipment.potions > 0:
		rpg_equipment.add_potions(-1)
		var heal := max_hp * 0.45
		hp = minf(max_hp, hp + heal)
		stamina = minf(max_stamina, stamina + 30.0)
		_action_anim_lock = 0.36
		_play_anim("Use_Item", true, 0.08)
		if camera_manager != null:
			camera_manager.trigger_fp_use_item()
		if _world_ref != null and _world_ref.has_method("spawn_heal_vfx"):
			_world_ref.spawn_heal_vfx(global_position)
		_play_sfx("pickup_chime", -3.0, 0.06)
		action_message.emit("Crimson Flask (+%.0f HP, +30 Stamina)" % heal)
		_emit_all_state()
		return
	action_message.emit("No Crimson Flasks left! Rest at a Waystone or buy from Garrick.")


func _pick_tool_animation(_specialty: String, is_heavy: bool, force_heavy: bool = false) -> String:
	if force_heavy and _anim_player != null and _anim_player.has_animation("Melee_2H_Attack_Chop"):
		return "Melee_2H_Attack_Chop"
	if is_heavy:
		return "Melee_1H_Attack_Jump_Chop"
	return "Melee_1H_Attack_Slice_Diagonal" if _combo_step == 2 else "Melee_1H_Attack_Slice_Horizontal"


func _pick_dodge_animation(ix: float, iy: float) -> String:
	var candidates: Array[String] = []
	if _locked_target != null and is_instance_valid(_locked_target):
		if absf(ix) > absf(iy) and absf(ix) > 0.35:
			candidates.append("Dodge_Right" if ix > 0.0 else "Dodge_Left")
		elif iy > 0.35:
			candidates.append("Dodge_Backward")
	candidates.append("Dodge_Roll")
	candidates.append("Dodge_Forward")
	candidates.append("Jump_Start")
	if _anim_player != null:
		for c in candidates:
			if _anim_player.has_animation(c):
				return c
	return "Jump_Start"


func trigger_interact() -> void:
	if _is_dead or _world_ref == null:
		return
	if is_inside_tree() and get_tree().paused:
		return
	var msg: String = _world_ref.try_player_interact(self)
	if msg != "":
		_action_anim_lock = 0.35
		_play_anim("PickUp", true, 0.08)
		camera_manager.trigger_fp_use_item()
		action_message.emit(msg)


func take_damage(amount: float) -> void:
	if _is_dead or _hurt_iframe > 0.0:
		return
	ensure_rpg_initialized()
	_hurt_iframe = 0.52
	var final_dmg := rpg_stats.compute_incoming_damage(amount, hp / maxf(1.0, max_hp))
	hp = maxf(0.0, hp - final_dmg)
	camera_manager.add_shake(0.50)
	damaged_flash.emit()
	_action_anim_lock = 0.20
	_play_anim("Hit_A", true, 0.06, 1.2)
	_play_sfx("hurt", -3.0, 0.08)
	stats_changed.emit(hp, max_hp, stamina, max_stamina, hunger)
	if hp <= 0.0:
		_is_dead = true
		_active_attack.clear()
		clear_lock_on()
		_play_anim("Death_A", true, 0.08)
		_play_sfx("game_over", -2.0, 0.0)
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
		"weapon_id": rpg_equipment.equipped_weapon_id if rpg_equipment != null else weapon_slots[0],
		"secondary_weapon_id": weapon_slots[1] if weapon_slots.size() > 1 else "",
		"tertiary_weapon_id": weapon_slots[2] if weapon_slots.size() > 2 else "",
		"hotbar_slot": active_hotbar_slot,
		"hotbar_items": hotbar_items.duplicate(),
		"hero_id": hero_id,
	}


func serialize_rpg_state() -> Dictionary:
	ensure_rpg_initialized()
	return {
		"rpg_mode": rpg_mode_enabled,
		"stats": rpg_stats.to_dict(),
		"equipment": rpg_equipment.to_dict(),
		"skills": rpg_skill_tree.to_dict(),
	}


func _emit_all_state() -> void:
	stats_changed.emit(hp, max_hp, stamina, max_stamina, hunger)
	hotbar_changed.emit(active_hotbar_slot, get_hotbar_state())
	_emit_rpg_state()


func _play_sfx(sfx_name: String, vol_db: float = -3.0, pitch_var: float = 0.08) -> void:
	if not is_inside_tree():
		return
	var am := get_node_or_null("/root/AudioManager")
	if am != null:
		am.play_sfx(sfx_name, vol_db, pitch_var)


func _play_footstep(surface: String, sprinting: bool) -> void:
	if not is_inside_tree():
		return
	var am := get_node_or_null("/root/AudioManager")
	if am != null:
		am.play_footstep(surface, sprinting)


func _play_dodge_anim(anim_name: String, speed_scale: float = 1.0) -> void:
	if _anim_player == null or not _anim_player.has_animation(anim_name):
		return
	if _anim_tree != null and _anim_tree.active and _dodge_anim_node != null:
		_anim_tree.set("parameters/ActionOneShot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)
		_dodge_anim_node.animation = anim_name
		_anim_tree.set("parameters/DodgeTimeScale/scale", speed_scale)
		_anim_tree.set("parameters/DodgeOneShot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
		_current_anim = anim_name
		return
	_play_anim(anim_name, true, 0.05, speed_scale)


func _play_anim(anim_name: String, force: bool = false, blend: float = 0.14, speed_scale: float = 1.0) -> void:
	if _anim_player == null or not _anim_player.has_animation(anim_name):
		return
	if anim_name == "Death_A":
		if _anim_tree != null:
			_anim_tree.active = false
		_current_anim = anim_name
		_anim_player.play(anim_name, blend, speed_scale)
		return
	if _anim_tree != null and _anim_tree.active and _action_anim_node != null:
		_action_anim_node.animation = anim_name
		_anim_tree.set("parameters/ActionTimeScale/scale", speed_scale)
		_anim_tree.set("parameters/ActionOneShot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
		_current_anim = anim_name
		return
	if not force and _current_anim == anim_name and _anim_player.is_playing():
		return
	_current_anim = anim_name
	_anim_player.play(anim_name, blend, speed_scale)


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
