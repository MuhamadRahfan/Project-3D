class_name DungeonManager
extends Node3D

signal dungeon_entered(dungeon_name: String)
signal dungeon_exited(return_pos: Vector3)
signal dungeon_cleared(dungeon_id: String, boss_id: String)
signal boss_hp_changed(boss_name: String, cur_hp: float, max_hp: float, phase: int, visible_bar: bool)

# Old floating box-dungeon arena & portals are intentionally removed from the active world
# (to be rebuilt in a dedicated future Dungeon phase while preserving Bestiary assets, Quests & Bosses).
const DUNGEON_CATALOG: Dictionary = {
	"whispering_crypt": {
		"id": "whispering_crypt",
		"name": "Ancient Crypt Ruins",
		"recommended_level": 2,
		"portal_xz": Vector2(46.0, -24.0),
		"boss_id": "hollow_sentinel",
		"boss_level": 3,
		"guardian_types": ["ancient_guardian", "warrior"],
		"accent": Color(0.32, 0.86, 1.0),
	},
	"blighted_sanctum": {
		"id": "blighted_sanctum",
		"name": "Blighted Castle Keep",
		"recommended_level": 4,
		"portal_xz": Vector2(-46.0, -44.0),
		"boss_id": "necromancer_lord",
		"boss_level": 6,
		"guardian_types": ["dark_knight", "abyssal_demon"],
		"accent": Color(0.84, 0.30, 1.0),
	},
}

var is_in_dungeon: bool = false
var active_dungeon_id: String = ""
var cleared_dungeons: Array[String] = []
var bosses_defeated: Array[String] = []

var _world_ref: Node = null
var _overworld_bosses: Dictionary = {} # dungeon_id -> SurvivalEnemy
var _overworld_guards: Array[SurvivalEnemy] = []
var _spawned_landmarks: Dictionary = {} # dungeon_id -> bool


func setup(world_node: Node) -> void:
	_world_ref = world_node
	is_in_dungeon = false
	active_dungeon_id = ""
	_spawned_landmarks.clear()

	for k_v in _overworld_bosses.keys():
		var b: SurvivalEnemy = _overworld_bosses[k_v] as SurvivalEnemy
		if b != null:
			b.deactivate()
	for g in _overworld_guards:
		if g != null:
			g.deactivate()

	if _overworld_bosses.is_empty():
		for did_v in DUNGEON_CATALOG.keys():
			var did := String(did_v)
			var boss := SurvivalEnemy.new()
			boss.name = "LandmarkBoss_" + did
			add_child(boss)
			boss.defeated.connect(_on_landmark_boss_defeated.bind(did))
			boss.boss_hp_changed.connect(func(bn: String, ch: float, mh: float, ph: int, vis: bool):
				boss_hp_changed.emit(bn, ch, mh, ph, vis)
			)
			boss.boss_summon_requested.connect(_on_boss_summon_minions)
			_overworld_bosses[did] = boss

	if _overworld_guards.is_empty():
		for i in range(6):
			var ge := SurvivalEnemy.new()
			ge.name = "LandmarkGuard_%d" % i
			add_child(ge)
			ge.defeated.connect(_on_guard_defeated)
			_overworld_guards.append(ge)


func update_overworld_encounters(player_pos: Vector3) -> void:
	if _world_ref == null:
		return
	var p2 := Vector2(player_pos.x, player_pos.z)
	for did_v in DUNGEON_CATALOG.keys():
		var did := String(did_v)
		var cfg: Dictionary = DUNGEON_CATALOG[did] as Dictionary
		var xz: Vector2 = cfg["portal_xz"] as Vector2
		if _spawned_landmarks.get(did, false):
			continue
		if bosses_defeated.has(String(cfg["boss_id"])) or cleared_dungeons.has(did):
			continue
		if p2.distance_to(xz) <= 38.0:
			_spawn_landmark_boss_encounter(did, cfg)


func _spawn_landmark_boss_encounter(did: String, cfg: Dictionary) -> void:
	_spawned_landmarks[did] = true
	var boss: SurvivalEnemy = _overworld_bosses.get(did, null) as SurvivalEnemy
	if boss == null or _world_ref == null:
		return
	var xz: Vector2 = cfg["portal_xz"] as Vector2
	var by := maxf(float(_world_ref.sample_ground_height(xz.x, xz.y)), float(_world_ref.get_sea_level()) + 0.5)
	boss.spawn_archetype(_world_ref, Vector3(xz.x, by + 0.5, xz.y), String(cfg["boss_id"]), int(cfg["boss_level"]), false)

	var gtypes: Array = cfg.get("guardian_types", []) as Array
	var g_lvl := maxi(2, int(cfg.get("recommended_level", 2)))
	for i in gtypes.size():
		for g in _overworld_guards:
			if g != null and not g.active:
				var ang := (-0.6 if i == 0 else 0.6)
				var gx := xz.x + sin(ang) * 4.8
				var gz := xz.y + cos(ang) * 4.8
				var gy := maxf(float(_world_ref.sample_ground_height(gx, gz)), float(_world_ref.get_sea_level()) + 0.5)
				g.spawn_archetype(_world_ref, Vector3(gx, gy + 0.5, gz), String(gtypes[i]), g_lvl, false)
				break

	if is_inside_tree():
		var am := get_node_or_null("/root/AudioManager")
		var bpos := boss.global_position if boss.is_inside_tree() else boss.position
		if am != null and am.has_method("play_sfx_3d"):
			am.call("play_sfx_3d", "boss_intro", bpos, -1.5, 0.04, 64.0)
		else:
			_play_sfx("boss_intro", -1.5, 0.04)
	if _world_ref.has_signal("toast_message"):
		_world_ref.toast_message.emit("%s — %s Awaits!" % [String(cfg["name"]), boss.display_name.split(" — ")[0]])


func get_overworld_landmark_enemies() -> Array[SurvivalEnemy]:
	var out: Array[SurvivalEnemy] = []
	for b_v in _overworld_bosses.values():
		var b := b_v as SurvivalEnemy
		if b != null and b.active and b.state != SurvivalEnemy.State.DYING:
			out.append(b)
	for g in _overworld_guards:
		if g != null and g.active and g.state != SurvivalEnemy.State.DYING:
			out.append(g)
	return out


func find_nearby_portal(_world_pos: Vector3, _max_dist: float = 4.6) -> String:
	return ""


func get_portal_world_pos(dungeon_id: String) -> Vector3:
	if DUNGEON_CATALOG.has(dungeon_id) and _world_ref != null:
		var xz: Vector2 = (DUNGEON_CATALOG[dungeon_id] as Dictionary)["portal_xz"] as Vector2
		var gy := float(_world_ref.sample_ground_height(xz.x, xz.y))
		return Vector3(xz.x, gy, xz.y)
	return Vector3.ZERO


func enter_dungeon(_dungeon_id: String, _player: PlayerController) -> bool:
	return false


func open_dungeon_chest(_player: PlayerController) -> String:
	return ""


func exit_dungeon(_player: PlayerController) -> void:
	is_in_dungeon = false
	active_dungeon_id = ""


func get_dungeon_active_enemies() -> Array[SurvivalEnemy]:
	return get_overworld_landmark_enemies()


func try_attack_dungeon_enemies(_origin: Vector3, _aim_dir: Vector3, _reach: float, _dmg: float, _is_heavy: bool, _full_360: bool = false, _hit_exclude: Dictionary = {}) -> bool:
	return false


func _on_guard_defeated(enemy: SurvivalEnemy, drop_pos: Vector3) -> void:
	if _world_ref != null and _world_ref.has_method("grant_enemy_loot"):
		_world_ref.call("grant_enemy_loot", enemy, drop_pos)


func _on_boss_summon_minions(origin: Vector3) -> void:
	var spawned := 0
	for g in _overworld_guards:
		if g != null and not g.active and spawned < 2:
			var off := Vector3(-3.5 if spawned == 0 else 3.5, 0.4, 2.5)
			g.spawn_archetype(_world_ref, origin + off, "imp_fiend" if spawned == 0 else "minion", 3, false)
			spawned += 1


func _on_landmark_boss_defeated(boss: SurvivalEnemy, drop_pos: Vector3, did: String) -> void:
	if _world_ref != null and _world_ref.has_method("grant_enemy_loot"):
		_world_ref.call("grant_enemy_loot", boss, drop_pos)
	if did != "" and not cleared_dungeons.has(did):
		cleared_dungeons.append(did)
	if boss != null and not bosses_defeated.has(boss.archetype_id):
		bosses_defeated.append(boss.archetype_id)
	boss_hp_changed.emit("", 0.0, 1.0, 1, false)
	dungeon_cleared.emit(did, boss.archetype_id if boss != null else "")


func _play_sfx(sfx_name: String, vol_db: float = -2.0, pitch_var: float = 0.05) -> void:
	if not is_inside_tree():
		return
	var am := get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("play_sfx"):
		am.call("play_sfx", sfx_name, vol_db, pitch_var)
