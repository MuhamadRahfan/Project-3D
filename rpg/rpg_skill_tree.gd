class_name RPGSkillTree
extends RefCounted

signal skills_changed

const SKILL_ORDER: Array[String] = [
	"keen_edge", "power_cleave", "executioner",
	"iron_vigor", "grove_mend", "bastion",
	"swift_footwork", "shadow_dash", "treasure_seeker",
]

const SKILL_CATALOG: Dictionary = {
	# Branch 1: Path of the Blade (Offense)
	"keen_edge": {
		"id": "keen_edge",
		"branch": "Blade",
		"tier": 1,
		"name": "Keen Edge",
		"kind": "passive",
		"max_rank": 3,
		"requires": "",
		"desc": "+12% Attack Damage per rank.",
		"accent": Color(0.95, 0.42, 0.30),
	},
	"power_cleave": {
		"id": "power_cleave",
		"branch": "Blade",
		"tier": 2,
		"name": "Power Cleave",
		"kind": "active",
		"slot": 1,
		"cooldown": 6.0,
		"stamina_cost": 18.0,
		"max_rank": 1,
		"requires": "keen_edge",
		"desc": "Active Skill [1 / Q]: 180° sweeping heavy cleave (2.1x ATK + knockback).",
		"accent": Color(1.0, 0.54, 0.24),
	},
	"executioner": {
		"id": "executioner",
		"branch": "Blade",
		"tier": 3,
		"name": "Executioner",
		"kind": "passive",
		"max_rank": 2,
		"requires": "power_cleave",
		"desc": "+6% Crit Chance & +18% Crit Damage per rank.",
		"accent": Color(1.0, 0.78, 0.26),
	},

	# Branch 2: Path of the Warden (Defense & Vitality)
	"iron_vigor": {
		"id": "iron_vigor",
		"branch": "Warden",
		"tier": 1,
		"name": "Iron Vigor",
		"kind": "passive",
		"max_rank": 3,
		"requires": "",
		"desc": "+30 Max HP & +3 Defense per rank.",
		"accent": Color(0.34, 0.80, 0.54),
	},
	"grove_mend": {
		"id": "grove_mend",
		"branch": "Warden",
		"tier": 2,
		"name": "Grove Mend",
		"kind": "active",
		"slot": 2,
		"cooldown": 14.0,
		"stamina_cost": 14.0,
		"max_rank": 1,
		"requires": "iron_vigor",
		"desc": "Active Skill [2 / R]: Restore 38% Max HP & +35 Stamina with healing aura.",
		"accent": Color(0.32, 0.94, 0.62),
	},
	"bastion": {
		"id": "bastion",
		"branch": "Warden",
		"tier": 3,
		"name": "Unbreakable Bastion",
		"kind": "passive",
		"max_rank": 2,
		"requires": "grove_mend",
		"desc": "-12% damage taken while below 40% HP per rank.",
		"accent": Color(0.42, 0.84, 1.0),
	},

	# Branch 3: Path of the Strider (Agility & Fortune)
	"swift_footwork": {
		"id": "swift_footwork",
		"branch": "Strider",
		"tier": 1,
		"name": "Swift Footwork",
		"kind": "passive",
		"max_rank": 3,
		"requires": "",
		"desc": "+15% Stamina Regeneration per rank.",
		"accent": Color(0.38, 0.82, 0.96),
	},
	"shadow_dash": {
		"id": "shadow_dash",
		"branch": "Strider",
		"tier": 2,
		"name": "Shadow Dash",
		"kind": "active",
		"slot": 3,
		"cooldown": 4.5,
		"stamina_cost": 12.0,
		"max_rank": 1,
		"requires": "swift_footwork",
		"desc": "Active Skill [3 / C]: Quick evasion dash forward with brief invulnerability.",
		"accent": Color(0.68, 0.56, 1.0),
	},
	"treasure_seeker": {
		"id": "treasure_seeker",
		"branch": "Strider",
		"tier": 3,
		"name": "Treasure Seeker",
		"kind": "passive",
		"max_rank": 2,
		"requires": "shadow_dash",
		"desc": "+25% Bonus EXP & Gold from monsters, quests, and bosses per rank.",
		"accent": Color(0.98, 0.86, 0.36),
	},
}

var ranks: Dictionary = {} # skill_id -> int


func reset() -> void:
	ranks.clear()
	skills_changed.emit()


func get_rank(skill_id: String) -> int:
	return int(ranks.get(skill_id, 0))


func is_unlocked(skill_id: String) -> bool:
	return get_rank(skill_id) > 0


func can_upgrade(skill_id: String, available_points: int) -> bool:
	if available_points <= 0 or not SKILL_CATALOG.has(skill_id):
		return false
	var cfg: Dictionary = SKILL_CATALOG[skill_id] as Dictionary
	var cur := get_rank(skill_id)
	if cur >= int(cfg["max_rank"]):
		return false
	var req := String(cfg.get("requires", ""))
	if req != "" and get_rank(req) <= 0:
		return false
	return true


func upgrade_skill(skill_id: String, stats: RPGStats, equipment: RPGEquipment = null) -> bool:
	if stats == null or not can_upgrade(skill_id, stats.skill_points):
		return false
	if not stats.spend_skill_point():
		return false
	ranks[skill_id] = get_rank(skill_id) + 1
	stats.recalculate(equipment, self)
	skills_changed.emit()
	return true


func to_dict() -> Dictionary:
	return ranks.duplicate(true)


func from_dict(data: Dictionary) -> void:
	ranks.clear()
	for k in data.keys():
		var sid := String(k)
		if SKILL_CATALOG.has(sid):
			var mx := int((SKILL_CATALOG[sid] as Dictionary)["max_rank"])
			ranks[sid] = clampi(int(data[k]), 0, mx)
	skills_changed.emit()
