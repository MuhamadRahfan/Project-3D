class_name DungeonManager
extends Node3D

signal dungeon_entered(dungeon_name: String)
signal dungeon_exited(return_pos: Vector3)
signal dungeon_cleared(dungeon_id: String, boss_id: String)
signal boss_hp_changed(boss_name: String, cur_hp: float, max_hp: float, phase: int, visible_bar: bool)

const ARENA_ORIGIN := Vector3(0.0, 180.0, 0.0)
const ARENA_HALF := 15.0

const DUNGEON_CATALOG: Dictionary = {
	"whispering_crypt": {
		"id": "whispering_crypt",
		"name": "Whispering Crypt",
		"recommended_level": 2,
		"portal_xz": Vector2(46.0, -24.0),
		"boss_id": "hollow_sentinel",
		"boss_level": 3,
		"guardian_types": ["goblin", "minion", "warrior"],
		"accent": Color(0.32, 0.86, 1.0),
		"chest_gold": 90,
		"chest_essence": 3,
		"chest_potions": 2,
	},
	"blighted_sanctum": {
		"id": "blighted_sanctum",
		"name": "Blighted Sanctum",
		"recommended_level": 4,
		"portal_xz": Vector2(-46.0, -44.0),
		"boss_id": "necromancer_lord",
		"boss_level": 6,
		"guardian_types": ["goblin_raider", "warrior", "mage", "rogue"],
		"accent": Color(0.84, 0.30, 1.0),
		"chest_gold": 180,
		"chest_essence": 5,
		"chest_potions": 3,
	},
}

var is_in_dungeon: bool = false
var active_dungeon_id: String = ""
var cleared_dungeons: Array[String] = []
var bosses_defeated: Array[String] = []

var _world_ref: Node = null
var _portals_root: Node3D = null
var _portal_nodes: Dictionary = {} # dungeon_id -> Node3D
var _arena_root: Node3D = null
var _exit_portal_pos: Vector3 = ARENA_ORIGIN + Vector3(0.0, 0.5, 11.5)
var _chest_pos: Vector3 = ARENA_ORIGIN + Vector3(-8.5, 0.5, -2.0)
var _chest_opened: bool = false
var _chest_mesh: MeshInstance3D = null
var _return_world_pos: Vector3 = Vector3(16.0, 6.0, 16.0)

var _dungeon_enemies: Array[SurvivalEnemy] = []
var _boss_enemy: SurvivalEnemy = null
var _boss_spawned: bool = false
var _anim_phase: float = 0.0


func setup(world_node: Node) -> void:
	_world_ref = world_node
	if _portals_root == null:
		_portals_root = Node3D.new()
		_portals_root.name = "DungeonPortals"
		add_child(_portals_root)
	if _arena_root == null:
		_build_dungeon_arena()
	_spawn_open_world_portals()


func _spawn_open_world_portals() -> void:
	if _portals_root == null or _world_ref == null:
		return
	for ch in _portals_root.get_children():
		ch.queue_free()
	_portal_nodes.clear()

	for did in DUNGEON_CATALOG.keys():
		var cfg: Dictionary = DUNGEON_CATALOG[did] as Dictionary
		var xz: Vector2 = cfg["portal_xz"] as Vector2
		var gy: float = float(_world_ref.sample_ground_height(xz.x, xz.y))
		var sea: float = float(_world_ref.get_sea_level())
		var py := maxf(gy, sea + 0.6)
		var p_node := _build_portal_arch(
			String(cfg["name"]),
			"Lv.%d+ Dungeon • [E / USE]" % int(cfg["recommended_level"]),
			cfg["accent"] as Color
		)
		p_node.position = Vector3(xz.x, py, xz.y)
		_portals_root.add_child(p_node)
		_portal_nodes[String(did)] = p_node


func _build_portal_arch(title: String, subtitle: String, accent: Color) -> Node3D:
	var root := Node3D.new()

	var stone_mat := StandardMaterial3D.new()
	stone_mat.albedo_color = Color(0.28, 0.30, 0.34)
	stone_mat.roughness = 0.90

	var glow_mat := StandardMaterial3D.new()
	glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow_mat.albedo_color = Color(accent.r, accent.g, accent.b, 0.72)

	var pillar_m := BoxMesh.new()
	pillar_m.size = Vector3(0.85, 4.4, 0.85)
	for sx in [-1.7, 1.7]:
		var pil := MeshInstance3D.new()
		pil.mesh = pillar_m
		pil.position = Vector3(sx, 2.2, 0.0)
		pil.material_override = stone_mat
		root.add_child(pil)

	var lintel := MeshInstance3D.new()
	var lm := BoxMesh.new()
	lm.size = Vector3(4.6, 0.75, 1.0)
	lintel.mesh = lm
	lintel.position = Vector3(0.0, 4.5, 0.0)
	lintel.material_override = stone_mat
	root.add_child(lintel)

	var veil := MeshInstance3D.new()
	var vm := BoxMesh.new()
	vm.size = Vector3(2.5, 3.8, 0.16)
	veil.mesh = vm
	veil.position = Vector3(0.0, 2.0, 0.0)
	veil.material_override = glow_mat
	root.add_child(veil)

	var light := OmniLight3D.new()
	light.light_color = accent
	light.light_energy = 1.6
	light.omni_range = 9.0
	light.shadow_enabled = false
	light.position = Vector3(0.0, 2.4, 0.8)
	root.add_child(light)

	var lbl := Label3D.new()
	lbl.text = "%s\n%s" % [title, subtitle]
	lbl.font_size = 32
	lbl.pixel_size = 0.009
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.modulate = accent.lightened(0.35)
	lbl.outline_modulate = Color(0.03, 0.04, 0.05, 0.94)
	lbl.outline_size = 8
	lbl.position = Vector3(0.0, 5.4, 0.0)
	root.add_child(lbl)
	return root


func _build_dungeon_arena() -> void:
	_arena_root = Node3D.new()
	_arena_root.name = "DungeonChamber"
	_arena_root.position = ARENA_ORIGIN
	_arena_root.visible = false
	add_child(_arena_root)

	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color(0.20, 0.22, 0.26)
	floor_mat.roughness = 0.92

	var wall_mat := StandardMaterial3D.new()
	wall_mat.albedo_color = Color(0.15, 0.16, 0.20)
	wall_mat.roughness = 0.95

	# StaticBody3D floor + 4 enclosing stone walls (collision_layer 4 | 8 so player & SpringArm collide cleanly!)
	var body := StaticBody3D.new()
	body.collision_layer = 4 | 8
	_arena_root.add_child(body)

	var fl_mesh := MeshInstance3D.new()
	var fbox := BoxMesh.new()
	fbox.size = Vector3(ARENA_HALF * 2.0, 1.0, ARENA_HALF * 2.0)
	fl_mesh.mesh = fbox
	fl_mesh.position = Vector3(0.0, -0.5, 0.0)
	fl_mesh.material_override = floor_mat
	_arena_root.add_child(fl_mesh)

	var fl_col := CollisionShape3D.new()
	var fsh := BoxShape3D.new()
	fsh.size = fbox.size
	fl_col.shape = fsh
	fl_col.position = Vector3(0.0, -0.5, 0.0)
	body.add_child(fl_col)

	# 4 Dungeon Walls
	var wall_specs: Array[Dictionary] = [
		{"pos": Vector3(0.0, 4.0, -ARENA_HALF), "size": Vector3(ARENA_HALF * 2.0, 8.0, 1.0)},
		{"pos": Vector3(0.0, 4.0, ARENA_HALF), "size": Vector3(ARENA_HALF * 2.0, 8.0, 1.0)},
		{"pos": Vector3(-ARENA_HALF, 4.0, 0.0), "size": Vector3(1.0, 8.0, ARENA_HALF * 2.0)},
		{"pos": Vector3(ARENA_HALF, 4.0, 0.0), "size": Vector3(1.0, 8.0, ARENA_HALF * 2.0)},
	]
	for ws in wall_specs:
		var wmi := MeshInstance3D.new()
		var wbm := BoxMesh.new()
		wbm.size = ws["size"] as Vector3
		wmi.mesh = wbm
		wmi.position = ws["pos"] as Vector3
		wmi.material_override = wall_mat
		_arena_root.add_child(wmi)

		var wc := CollisionShape3D.new()
		var wcs := BoxShape3D.new()
		wcs.size = wbm.size
		wc.shape = wcs
		wc.position = ws["pos"] as Vector3
		body.add_child(wc)

	# Atmospheric corner pillars + warm dungeon torches
	var pil_mesh := CylinderMesh.new()
	pil_mesh.top_radius = 0.65
	pil_mesh.bottom_radius = 0.80
	pil_mesh.height = 7.5
	pil_mesh.radial_segments = 8
	for px in [-9.0, 9.0]:
		for pz in [-9.0, 7.0]:
			var pmi := MeshInstance3D.new()
			pmi.mesh = pil_mesh
			pmi.position = Vector3(px, 3.75, pz)
			pmi.material_override = wall_mat
			_arena_root.add_child(pmi)

			var l := OmniLight3D.new()
			l.light_color = Color(1.0, 0.66, 0.30)
			l.light_energy = 1.65
			l.omni_range = 16.0
			l.shadow_enabled = false
			l.position = Vector3(px * 0.82, 4.2, pz * 0.82)
			_arena_root.add_child(l)

	# Dungeon Treasure Chest (interactive!)
	_chest_mesh = MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(1.3, 0.85, 0.9)
	_chest_mesh.mesh = cm
	var cmat := StandardMaterial3D.new()
	cmat.albedo_color = Color(0.86, 0.64, 0.18)
	cmat.metallic = 0.55
	cmat.roughness = 0.35
	_chest_mesh.material_override = cmat
	_chest_mesh.position = _chest_pos - ARENA_ORIGIN
	_arena_root.add_child(_chest_mesh)

	var chest_lbl := Label3D.new()
	chest_lbl.text = "Dungeon Treasure Chest\n[E / USE]"
	chest_lbl.font_size = 24
	chest_lbl.pixel_size = 0.008
	chest_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	chest_lbl.modulate = Color(1.0, 0.90, 0.42)
	chest_lbl.position = Vector3(0.0, 1.3, 0.0)
	_chest_mesh.add_child(chest_lbl)

	# Exit Portal back to Open World
	var exit_arch := _build_portal_arch("EXIT TO OVERWORLD", "[E / USE] Return to Bonefall Grove", Color(0.32, 0.96, 0.58))
	exit_arch.position = _exit_portal_pos - ARENA_ORIGIN
	_arena_root.add_child(exit_arch)

	# Pooled Dungeon Guardians + Boss node
	for i in range(4):
		var ge := SurvivalEnemy.new()
		ge.name = "DungeonGuardian_%d" % i
		add_child(ge)
		ge.defeated.connect(_on_dungeon_enemy_defeated)
		_dungeon_enemies.append(ge)

	_boss_enemy = SurvivalEnemy.new()
	_boss_enemy.name = "DungeonBoss"
	add_child(_boss_enemy)
	_boss_enemy.defeated.connect(_on_boss_defeated)
	_boss_enemy.boss_hp_changed.connect(func(bn: String, ch: float, mh: float, ph: int, vis: bool):
		boss_hp_changed.emit(bn, ch, mh, ph, vis)
	)
	_boss_enemy.boss_summon_requested.connect(_on_boss_summon_minions)


func find_nearby_portal(world_pos: Vector3, max_dist: float = 4.6) -> String:
	if is_in_dungeon:
		if world_pos.distance_to(_exit_portal_pos) <= max_dist:
			return "__EXIT__"
		if not _chest_opened and world_pos.distance_to(_chest_pos) <= 3.6:
			return "__CHEST__"
		return ""
	for did in _portal_nodes.keys():
		var node: Node3D = _portal_nodes[did] as Node3D
		if node != null and world_pos.distance_to(node.global_position) <= max_dist:
			return String(did)
	return ""


func get_portal_world_pos(dungeon_id: String) -> Vector3:
	if _portal_nodes.has(dungeon_id):
		return (_portal_nodes[dungeon_id] as Node3D).global_position
	return Vector3.ZERO


func enter_dungeon(dungeon_id: String, player: PlayerController) -> bool:
	if not DUNGEON_CATALOG.has(dungeon_id) or player == null:
		return false
	var cfg: Dictionary = DUNGEON_CATALOG[dungeon_id] as Dictionary
	is_in_dungeon = true
	active_dungeon_id = dungeon_id
	_return_world_pos = player.global_position + Vector3(0.0, 0.4, 3.2)
	_chest_opened = false
	_boss_spawned = false

	if _arena_root != null:
		_arena_root.visible = true
	if _chest_mesh != null:
		_chest_mesh.visible = true

	for ge in _dungeon_enemies:
		ge.deactivate()
	if _boss_enemy != null:
		_boss_enemy.deactivate()

	# Teleport player into dungeon entrance
	player.global_position = ARENA_ORIGIN + Vector3(0.0, 0.8, 9.2)
	player.velocity = Vector3.ZERO

	# Spawn Room Guardians
	var gtypes: Array = cfg["guardian_types"] as Array
	var g_lvl: int = maxi(1, int(cfg["recommended_level"]))
	for i in mini(gtypes.size(), _dungeon_enemies.size()):
		var ang := -PI * 0.5 + (float(i) - 0.5 * float(gtypes.size() - 1)) * 0.65
		var pos := ARENA_ORIGIN + Vector3(cos(ang) * 7.5, 0.5, sin(ang) * 6.5 - 2.0)
		_dungeon_enemies[i].spawn_archetype(_world_ref, pos, String(gtypes[i]), g_lvl, true)

	dungeon_entered.emit(String(cfg["name"]))
	return true


func open_dungeon_chest(player: PlayerController) -> String:
	if not is_in_dungeon or _chest_opened or player == null or not DUNGEON_CATALOG.has(active_dungeon_id):
		return ""
	_chest_opened = true
	if _chest_mesh != null:
		_chest_mesh.visible = false
	var cfg: Dictionary = DUNGEON_CATALOG[active_dungeon_id] as Dictionary
	var g := int(cfg["chest_gold"])
	var ess := int(cfg.get("chest_essence", 3))
	var p := int(cfg["chest_potions"])
	if player.rpg_equipment != null:
		player.rpg_equipment.add_gold(g)
		player.rpg_equipment.add_essence(ess)
		player.rpg_equipment.add_potions(p)
		player._emit_all_state()
	_play_sfx("pickup_chime", -2.0, 0.05)
	return "Dungeon Chest: +%d Gold, +%d Essence, +%d Crimson Flasks!" % [g, ess, p]


func exit_dungeon(player: PlayerController) -> void:
	if not is_in_dungeon:
		return
	is_in_dungeon = false
	active_dungeon_id = ""
	for ge in _dungeon_enemies:
		ge.deactivate()
	if _boss_enemy != null:
		_boss_enemy.deactivate()
	if _arena_root != null:
		_arena_root.visible = false
	if player != null:
		player.global_position = _return_world_pos
		player.velocity = Vector3.ZERO
	dungeon_exited.emit(_return_world_pos)


func get_dungeon_active_enemies() -> Array[SurvivalEnemy]:
	var out: Array[SurvivalEnemy] = []
	if not is_in_dungeon:
		return out
	for e in _dungeon_enemies:
		if e != null and e.active and e.state != SurvivalEnemy.State.DYING:
			out.append(e)
	if _boss_enemy != null and _boss_enemy.active and _boss_enemy.state != SurvivalEnemy.State.DYING:
		out.append(_boss_enemy)
	return out


func try_attack_dungeon_enemies(origin: Vector3, aim_dir: Vector3, reach: float, dmg: float, is_heavy: bool, full_360: bool = false, hit_exclude: Dictionary = {}) -> bool:
	if not is_in_dungeon:
		return false
	var hit_any := false
	var flat_aim := Vector3(aim_dir.x, 0.0, aim_dir.z).normalized()
	var targets: Array[SurvivalEnemy] = []
	targets.append_array(_dungeon_enemies)
	if _boss_enemy != null:
		targets.append(_boss_enemy)
	for e in targets:
		if not e.active or e.state == SurvivalEnemy.State.DYING:
			continue
		var eid := e.get_instance_id()
		if hit_exclude.has(eid):
			continue
		var diff := e.global_position - origin
		var d := diff.length()
		var extra := 1.15 if e.is_boss else 0.65
		if d <= reach + extra:
			var dir_to_e := Vector3(diff.x, 0.0, diff.z).normalized() if d > 0.05 else flat_aim
			if full_360 or flat_aim.dot(dir_to_e) > 0.22 or d < 2.2:
				hit_exclude[eid] = true
				e.take_damage(dmg, dir_to_e * (11.0 if is_heavy else 7.5))
				if _world_ref != null and _world_ref.vfx_manager != null:
					_world_ref.vfx_manager.spawn_combat_hit(e.global_position, is_heavy)
				hit_any = true
	return hit_any


func _on_dungeon_enemy_defeated(enemy: SurvivalEnemy, drop_pos: Vector3) -> void:
	if _world_ref != null and _world_ref.has_method("grant_enemy_loot"):
		_world_ref.call("grant_enemy_loot", enemy, drop_pos)
	if not is_in_dungeon or _boss_spawned:
		return
	# Check if all initial guardians are defeated -> Awaken the Dungeon Boss!
	var remaining := 0
	for ge in _dungeon_enemies:
		if ge.active and ge.state != SurvivalEnemy.State.DYING:
			remaining += 1
	if remaining == 0:
		_spawn_dungeon_boss()


func _spawn_dungeon_boss() -> void:
	if _boss_spawned or not DUNGEON_CATALOG.has(active_dungeon_id) or _boss_enemy == null:
		return
	_boss_spawned = true
	var cfg: Dictionary = DUNGEON_CATALOG[active_dungeon_id] as Dictionary
	var boss_pos := ARENA_ORIGIN + Vector3(0.0, 0.6, -7.5)
	_boss_enemy.spawn_archetype(_world_ref, boss_pos, String(cfg["boss_id"]), int(cfg["boss_level"]), true)
	_play_sfx("spawn", -2.0, 0.04)
	if _world_ref != null and _world_ref.has_signal("toast_message"):
		_world_ref.toast_message.emit("BOSS AWAKENED: " + _boss_enemy.display_name)


func _play_sfx(sfx_name: String, vol_db: float = -2.0, pitch_var: float = 0.05) -> void:
	if not is_inside_tree():
		return
	var am := get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("play_sfx"):
		am.call("play_sfx", sfx_name, vol_db, pitch_var)


func _on_boss_summon_minions(origin: Vector3) -> void:
	if not is_in_dungeon:
		return
	var spawned := 0
	for ge in _dungeon_enemies:
		if not ge.active and spawned < 2:
			var off := Vector3(-3.5 if spawned == 0 else 3.5, 0.4, 2.5)
			ge.spawn_archetype(_world_ref, origin + off, "minion", 3, true)
			spawned += 1


func _on_boss_defeated(boss: SurvivalEnemy, drop_pos: Vector3) -> void:
	if _world_ref != null and _world_ref.has_method("grant_enemy_loot"):
		_world_ref.call("grant_enemy_loot", boss, drop_pos)
	if active_dungeon_id != "" and not cleared_dungeons.has(active_dungeon_id):
		cleared_dungeons.append(active_dungeon_id)
	if boss != null and not bosses_defeated.has(boss.archetype_id):
		bosses_defeated.append(boss.archetype_id)
	dungeon_cleared.emit(active_dungeon_id, boss.archetype_id if boss != null else "")


func _process(delta: float) -> void:
	_anim_phase += delta * 2.0
	for did in _portal_nodes.keys():
		var p: Node3D = _portal_nodes[did] as Node3D
		if p != null:
			p.rotation.y = sin(_anim_phase * 0.25) * 0.05
