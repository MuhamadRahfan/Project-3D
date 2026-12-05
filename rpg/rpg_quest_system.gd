class_name RPGQuestSystem
extends RefCounted

signal quests_updated
signal quest_started(quest_id: String, title: String)
signal quest_completed(quest_id: String, title: String, reward_summary: String)
signal reward_granted(reward: Dictionary)

enum QuestState { LOCKED, AVAILABLE, ACTIVE, READY_TURNIN, COMPLETED }

const QUEST_ORDER: Array[String] = [
	"mq_prologue",
	"mq_ch1_outskirts",
	"mq_ch2_forge",
	"mq_ch3_crypt",
	"mq_ch4_boss",
	"sq_bounty_raiders",
	"sq_waystone_warden",
	"sq_biome_explorer",
]

const QUEST_CATALOG: Dictionary = {
	"mq_prologue": {
		"id": "mq_prologue",
		"is_main": true,
		"chapter": "Prologue",
		"title": "Awakening in Bonefall Grove",
		"giver": "elder_rowan",
		"objective_type": "talk_npc",
		"objective_target": "elder_rowan",
		"goal": 1,
		"desc": "Speak with Elder Rowan at the Sanctuary Clearing to learn of the Blight and receive your first blade.",
		"next_quest": "mq_ch1_outskirts",
		"reward": {"exp": 65, "gold": 35, "weapon": "sword_A", "potions": 2},
	},
	"mq_ch1_outskirts": {
		"id": "mq_ch1_outskirts",
		"is_main": true,
		"chapter": "Chapter 1",
		"title": "Shadows on the Outskirts",
		"giver": "elder_rowan",
		"objective_type": "kill_enemy",
		"objective_target": "any",
		"goal": 3,
		"desc": "Venture outside the Sanctuary and defeat 3 Goblins or Risen Skeletons prowling the wilds, then report to Elder Rowan.",
		"next_quest": "mq_ch2_forge",
		"reward": {"exp": 150, "gold": 80, "armor": "leather_jerkin", "potions": 2},
	},
	"mq_ch2_forge": {
		"id": "mq_ch2_forge",
		"is_main": true,
		"chapter": "Chapter 2",
		"title": "Tempering the Blade",
		"giver": "blacksmith_garrick",
		"objective_type": "upgrade_gear",
		"objective_target": "any",
		"goal": 1,
		"desc": "Earn Gold & Monster Essence from slain foes, then visit Blacksmith Garrick to temper any weapon or armor (+1).",
		"next_quest": "mq_ch3_crypt",
		"reward": {"exp": 210, "gold": 110, "weapon": "sword_B", "potions": 2},
	},
	"mq_ch3_crypt": {
		"id": "mq_ch3_crypt",
		"is_main": true,
		"chapter": "Chapter 3",
		"title": "The Sunken Crypt",
		"giver": "elder_rowan",
		"objective_type": "defeat_boss",
		"objective_target": "hollow_sentinel",
		"goal": 1,
		"desc": "Follow the eastern road to the Ancient Crypt Ruins (X: 46, Z: -24) and vanquish the Hollow Sentinel guarding the sealed stones.",
		"next_quest": "mq_ch4_boss",
		"reward": {"exp": 450, "gold": 240, "weapon": "sword_D", "armor": "knight_plate", "potions": 3},
	},
	"mq_ch4_boss": {
		"id": "mq_ch4_boss",
		"is_main": true,
		"chapter": "Chapter 4",
		"title": "Lord of Bonefall",
		"giver": "elder_rowan",
		"objective_type": "defeat_boss",
		"objective_target": "necromancer_lord",
		"goal": 1,
		"desc": "Storm the Blighted Castle Keep northwest of Sanctuary (X: -46, Z: -44) and defeat the Necromancer Lord to break the curse!",
		"next_quest": "",
		"reward": {"exp": 950, "gold": 550, "weapon": "sword_E", "armor": "grove_aegis", "potions": 5},
	},
	"sq_bounty_raiders": {
		"id": "sq_bounty_raiders",
		"is_main": false,
		"chapter": "Side Quest",
		"title": "Bounty: Forest Raiders",
		"giver": "scout_lyra",
		"objective_type": "kill_enemy",
		"objective_target": "any",
		"goal": 5,
		"desc": "Scout Lyra requests help thinning the goblin and undead patrol. Defeat 5 monsters across Bonefall Grove.",
		"next_quest": "",
		"reward": {"exp": 190, "gold": 120, "potions": 2, "essence": 2},
	},
	"sq_waystone_warden": {
		"id": "sq_waystone_warden",
		"is_main": false,
		"chapter": "Side Quest",
		"title": "Waystone Pilgrimage",
		"giver": "scout_lyra",
		"objective_type": "attune_waystone",
		"objective_target": "any",
		"goal": 2,
		"desc": "Explore Bonefall Grove beyond Sanctuary and attune 2 dormant Waystones (press E / USE) as checkpoints.",
		"next_quest": "",
		"reward": {"exp": 160, "gold": 100, "potions": 2, "essence": 2},
	},
	"sq_biome_explorer": {
		"id": "sq_biome_explorer",
		"is_main": false,
		"chapter": "Side Quest",
		"title": "Cartographer of the Grove",
		"giver": "scout_lyra",
		"objective_type": "discover_biome",
		"objective_target": "any",
		"goal": 3,
		"desc": "Explore the dark fantasy wilds and discover 3 distinct regions (Forest, Mountain, River, Cave, Ruins, etc.).",
		"next_quest": "",
		"reward": {"exp": 240, "gold": 150, "weapon": "sword_C"},
	},
}

var states: Dictionary = {} # quest_id -> QuestState (int)
var progress: Dictionary = {} # quest_id -> int
var tracked_quest_id: String = "mq_prologue"


func _init() -> void:
	reset_new_story()


func reset_new_story() -> void:
	states.clear()
	progress.clear()
	for qid in QUEST_ORDER:
		states[qid] = QuestState.LOCKED
		progress[qid] = 0
	# Start immediately with Prologue active + Side quests available from Scout Lyra
	states["mq_prologue"] = QuestState.ACTIVE
	states["sq_bounty_raiders"] = QuestState.AVAILABLE
	states["sq_waystone_warden"] = QuestState.AVAILABLE
	states["sq_biome_explorer"] = QuestState.AVAILABLE
	tracked_quest_id = "mq_prologue"
	quests_updated.emit()


func get_state(quest_id: String) -> int:
	return int(states.get(quest_id, QuestState.LOCKED))


func get_progress(quest_id: String) -> int:
	return int(progress.get(quest_id, 0))


func get_goal(quest_id: String) -> int:
	if not QUEST_CATALOG.has(quest_id):
		return 1
	return int((QUEST_CATALOG[quest_id] as Dictionary).get("goal", 1))


func get_current_chapter_label() -> String:
	for qid in ["mq_prologue", "mq_ch1_outskirts", "mq_ch2_forge", "mq_ch3_crypt", "mq_ch4_boss"]:
		var st := get_state(qid)
		if st == QuestState.ACTIVE or st == QuestState.READY_TURNIN or st == QuestState.AVAILABLE:
			return String((QUEST_CATALOG[qid] as Dictionary).get("chapter", "Adventure"))
	return "Hero of Bonefall"


func accept_quest(quest_id: String) -> bool:
	if not QUEST_CATALOG.has(quest_id):
		return false
	var st := get_state(quest_id)
	if st != QuestState.AVAILABLE and st != QuestState.LOCKED:
		return false
	states[quest_id] = QuestState.ACTIVE
	progress[quest_id] = 0
	if bool((QUEST_CATALOG[quest_id] as Dictionary).get("is_main", false)) or tracked_quest_id == "":
		tracked_quest_id = quest_id
	quest_started.emit(quest_id, String((QUEST_CATALOG[quest_id] as Dictionary)["title"]))
	quests_updated.emit()
	return true


func complete_quest(quest_id: String) -> Dictionary:
	if not QUEST_CATALOG.has(quest_id):
		return {}
	var st := get_state(quest_id)
	if st == QuestState.COMPLETED:
		return {}
	var cfg: Dictionary = QUEST_CATALOG[quest_id] as Dictionary
	states[quest_id] = QuestState.COMPLETED
	progress[quest_id] = int(cfg["goal"])
	var reward: Dictionary = (cfg.get("reward", {}) as Dictionary).duplicate(true)

	var next_id: String = String(cfg.get("next_quest", ""))
	if next_id != "" and get_state(next_id) == QuestState.LOCKED:
		states[next_id] = QuestState.ACTIVE
		progress[next_id] = 0
		tracked_quest_id = next_id
		quest_started.emit(next_id, String((QUEST_CATALOG[next_id] as Dictionary)["title"]))
	else:
		_pick_next_tracked_quest()

	var summary := format_reward_text(reward)
	reward_granted.emit(reward)
	quest_completed.emit(quest_id, String(cfg["title"]), summary)
	quests_updated.emit()
	return reward


func _pick_next_tracked_quest() -> void:
	for qid in QUEST_ORDER:
		var st := get_state(qid)
		if st == QuestState.ACTIVE or st == QuestState.READY_TURNIN:
			tracked_quest_id = qid
			return
	tracked_quest_id = ""


func on_npc_talked(npc_id: String) -> Dictionary:
	# Completes Prologue on first conversation with Elder Rowan, or turns in any READY_TURNIN quest for this NPC
	for qid in QUEST_ORDER:
		var cfg: Dictionary = QUEST_CATALOG[qid] as Dictionary
		var st := get_state(qid)
		if st == QuestState.ACTIVE and String(cfg["objective_type"]) == "talk_npc" and String(cfg["objective_target"]) == npc_id:
			return complete_quest(qid)
		if st == QuestState.READY_TURNIN and String(cfg["giver"]) == npc_id:
			return complete_quest(qid)
	return {}


func on_enemy_defeated(enemy_kind: String = "any") -> void:
	_advance_objective("kill_enemy", enemy_kind, 1)


func on_boss_defeated(boss_id: String) -> void:
	_advance_objective("defeat_boss", boss_id, 1, true)


func on_waystone_unlocked(_total_unlocked: int = 1) -> void:
	_advance_objective("attune_waystone", "any", 1)


func on_equipment_upgraded() -> void:
	_advance_objective("upgrade_gear", "any", 1, true)


func on_biome_discovered() -> void:
	_advance_objective("discover_biome", "any", 1)


func _advance_objective(obj_type: String, target: String, delta_amt: int, auto_complete: bool = false) -> void:
	var changed := false
	for qid in QUEST_ORDER:
		if get_state(qid) != QuestState.ACTIVE:
			continue
		var cfg: Dictionary = QUEST_CATALOG[qid] as Dictionary
		if String(cfg["objective_type"]) != obj_type:
			continue
		var req_t: String = String(cfg["objective_target"])
		if req_t != "any" and req_t != target:
			continue
		var goal: int = int(cfg["goal"])
		var cur := mini(goal, get_progress(qid) + delta_amt)
		progress[qid] = cur
		changed = true
		if cur >= goal:
			if auto_complete or not bool(cfg["is_main"]):
				complete_quest(qid)
			else:
				states[qid] = QuestState.READY_TURNIN
	if changed:
		quests_updated.emit()


func get_tracked_quest_info() -> Dictionary:
	if tracked_quest_id == "" or not QUEST_CATALOG.has(tracked_quest_id):
		_pick_next_tracked_quest()
	if tracked_quest_id == "" or not QUEST_CATALOG.has(tracked_quest_id):
		return {
			"id": "",
			"chapter": "Free Roam",
			"title": "Explore Bonefall Grove",
			"detail": "All main quests complete! Challenge Dungeons & forge Legendary gear.",
			"progress": 1,
			"goal": 1,
			"ready": false,
		}
	var cfg: Dictionary = QUEST_CATALOG[tracked_quest_id] as Dictionary
	var st := get_state(tracked_quest_id)
	var cur := get_progress(tracked_quest_id)
	var goal := int(cfg["goal"])
	var detail := String(cfg["desc"])
	if st == QuestState.READY_TURNIN:
		detail = "Objective complete! Return to %s at Sanctuary." % _npc_display_name(String(cfg["giver"]))
	elif goal > 1:
		detail = "%s (%d/%d)" % [String(cfg["desc"]), cur, goal]
	return {
		"id": tracked_quest_id,
		"chapter": String(cfg["chapter"]),
		"title": String(cfg["title"]),
		"detail": detail,
		"progress": cur,
		"goal": goal,
		"ready": st == QuestState.READY_TURNIN,
	}


func get_npc_marker(npc_id: String) -> String:
	# Returns "?" if turn-in ready, "!" if main/side quest available or prologue target, else ""
	for qid in QUEST_ORDER:
		var cfg: Dictionary = QUEST_CATALOG[qid] as Dictionary
		var st := get_state(qid)
		if st == QuestState.READY_TURNIN and String(cfg["giver"]) == npc_id:
			return "?"
		if st == QuestState.ACTIVE and String(cfg["objective_type"]) == "talk_npc" and String(cfg["objective_target"]) == npc_id:
			return "!"
	for qid in QUEST_ORDER:
		var cfg: Dictionary = QUEST_CATALOG[qid] as Dictionary
		if get_state(qid) == QuestState.AVAILABLE and String(cfg["giver"]) == npc_id:
			return "!"
	return ""


func get_all_quest_entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for qid in QUEST_ORDER:
		var cfg: Dictionary = QUEST_CATALOG[qid] as Dictionary
		var st := get_state(qid)
		if st == QuestState.LOCKED:
			continue
		out.append({
			"id": qid,
			"is_main": bool(cfg["is_main"]),
			"chapter": String(cfg["chapter"]),
			"title": String(cfg["title"]),
			"desc": String(cfg["desc"]),
			"state": st,
			"progress": get_progress(qid),
			"goal": int(cfg["goal"]),
			"reward_text": format_reward_text(cfg.get("reward", {}) as Dictionary),
		})
	return out


static func _npc_display_name(npc_id: String) -> String:
	match npc_id:
		"elder_rowan":
			return "Elder Rowan"
		"blacksmith_garrick":
			return "Blacksmith Garrick"
		"scout_lyra":
			return "Scout Lyra"
	return "Sanctuary Guide"


static func format_reward_text(reward: Dictionary) -> String:
	var parts: Array[String] = []
	if int(reward.get("exp", 0)) > 0:
		parts.append("+%d EXP" % int(reward["exp"]))
	if int(reward.get("gold", 0)) > 0:
		parts.append("+%dG" % int(reward["gold"]))
	if String(reward.get("weapon", "")) != "":
		var wid := String(reward["weapon"])
		var wn := String((RPGEquipment.WEAPON_CATALOG.get(wid, {}) as Dictionary).get("name", wid))
		parts.append(wn)
	if String(reward.get("armor", "")) != "":
		var aid := String(reward["armor"])
		var an := String((RPGEquipment.ARMOR_CATALOG.get(aid, {}) as Dictionary).get("name", aid))
		parts.append(an)
	if int(reward.get("potions", 0)) > 0:
		parts.append("%dx Potion" % int(reward["potions"]))
	return ", ".join(parts)


func to_dict() -> Dictionary:
	return {
		"states": states.duplicate(true),
		"progress": progress.duplicate(true),
		"tracked_quest_id": tracked_quest_id,
	}


func from_dict(data: Dictionary) -> void:
	reset_new_story()
	var st_d: Variant = data.get("states", null)
	if st_d is Dictionary:
		for k in (st_d as Dictionary).keys():
			var qid := String(k)
			if QUEST_CATALOG.has(qid):
				states[qid] = clampi(int((st_d as Dictionary)[k]), 0, 4)
	var pr_d: Variant = data.get("progress", null)
	if pr_d is Dictionary:
		for k in (pr_d as Dictionary).keys():
			var qid := String(k)
			if QUEST_CATALOG.has(qid):
				progress[qid] = maxi(0, int((pr_d as Dictionary)[k]))
	var tq := String(data.get("tracked_quest_id", ""))
	if tq != "" and QUEST_CATALOG.has(tq):
		tracked_quest_id = tq
	else:
		_pick_next_tracked_quest()
	quests_updated.emit()
