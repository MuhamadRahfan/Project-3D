class_name QuestManager
extends Node

signal quest_updated(title: String, detail: String, target_pos: Vector3, has_target: bool)
signal world_cleansed(world_tier: int)
signal side_quest_completed(reward_title: String)

var world_tier: int = 1
var shrines_cleansed: int = 0
var shrines_total: int = 3
var guardians_defeated: int = 0
var guardians_total: int = 3
var relics_collected: int = 0
var relics_total: int = 5
var chests_opened: int = 0
var chests_total: int = 4
var camps_cleared: int = 0
var camps_total: int = 0
var boss_defeated: bool = false

var active_target_pos: Vector3 = Vector3.ZERO
var has_active_target: bool = false
var current_title: String = ""
var current_detail: String = ""

var _shrines_ref: Array[WorldInteractable] = []


func reset_for_tier(
	tier: int,
	shrines: Array[WorldInteractable],
	total_chests: int,
	total_relics: int,
	total_guardians: int,
	total_camps: int
) -> void:
	world_tier = maxi(1, tier)
	_shrines_ref = shrines
	shrines_cleansed = 0
	shrines_total = shrines.size()
	guardians_defeated = 0
	guardians_total = total_guardians
	relics_collected = 0
	relics_total = total_relics
	chests_opened = 0
	chests_total = total_chests
	camps_cleared = 0
	camps_total = total_camps
	boss_defeated = false
	refresh_objective(Vector3.ZERO)


func on_shrine_cleansed(player_pos: Vector3) -> void:
	shrines_cleansed = mini(shrines_total, shrines_cleansed + 1)
	refresh_objective(player_pos)


func on_guardian_defeated(player_pos: Vector3) -> void:
	guardians_defeated = mini(guardians_total, guardians_defeated + 1)
	refresh_objective(player_pos)
	if guardians_defeated == guardians_total:
		side_quest_completed.emit("GUARDIAN SLAYER")


func on_relic_collected(player_pos: Vector3) -> void:
	relics_collected = mini(relics_total, relics_collected + 1)
	refresh_objective(player_pos)
	if relics_collected == relics_total:
		side_quest_completed.emit("RELIC MASTER")


func on_chest_opened(player_pos: Vector3) -> void:
	chests_opened = mini(chests_total, chests_opened + 1)
	refresh_objective(player_pos)


func on_camp_cleared(player_pos: Vector3) -> void:
	camps_cleared = mini(camps_total, camps_cleared + 1)
	refresh_objective(player_pos)


func on_boss_defeated(player_pos: Vector3) -> void:
	boss_defeated = true
	refresh_objective(player_pos)
	world_cleansed.emit(world_tier)


func refresh_objective(player_pos: Vector3) -> void:
	if boss_defeated:
		current_title = "WORLD TIER %d CLEANSED!" % world_tier
		current_detail = "Shrines %d/%d • Guardians %d/%d • Relics %d/%d" % [
			shrines_cleansed, shrines_total, guardians_defeated, guardians_total, relics_collected, relics_total
		]
		active_target_pos = Vector3.ZERO
		has_active_target = false
		quest_updated.emit(current_title, current_detail, active_target_pos, false)
		return

	if shrines_cleansed < shrines_total:
		var nearest: WorldInteractable = null
		var best_d := INF
		for sh in _shrines_ref:
			if sh.is_completed:
				continue
			var d := player_pos.distance_to(sh.global_position)
			if d < best_d:
				best_d = d
				nearest = sh
		current_title = "QUEST: Cleanse Nature Shrines (%d/%d)" % [shrines_cleansed, shrines_total]
		if nearest != null:
			var dist_m := int(round(best_d))
			current_detail = "Next: %s (%dm)  •  Relics %d/%d" % [nearest.title, dist_m, relics_collected, relics_total]
			active_target_pos = nearest.global_position
			has_active_target = true
		else:
			current_detail = "Explore the biomes and cleanse corrupted shrines"
			has_active_target = false
	else:
		var dist_boss := int(round(player_pos.distance_to(GameConfig.BOSS_ALTAR_POS)))
		current_title = "FINAL QUEST: Slay the Necromancer Lord"
		current_detail = "Head North to Blighted Deadwood (%dm)" % dist_boss
		active_target_pos = GameConfig.BOSS_ALTAR_POS
		has_active_target = true

	quest_updated.emit(current_title, current_detail, active_target_pos, has_active_target)
