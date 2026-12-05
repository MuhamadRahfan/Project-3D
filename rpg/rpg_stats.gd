class_name RPGStats
extends RefCounted

signal stats_updated
signal leveled_up(new_level: int, total_skill_points: int)
signal exp_gained(amount: int, current_exp: int, exp_needed: int)

const MAX_LEVEL := 30
const ATTR_BASE := 10
const ATTR_MAX := 60
const ATTR_ORDER: Array[String] = ["vigor", "endurance", "strength", "dexterity", "arcane"]

var level: int = 1
var current_exp: int = 0
var skill_points: int = 0
var attribute_points: int = 0

var vigor: int = ATTR_BASE
var endurance: int = ATTR_BASE
var strength: int = ATTR_BASE
var dexterity: int = ATTR_BASE
var arcane: int = ATTR_BASE

# Derived totals (recomputed whenever level, attributes, equipment, or skills change)
var max_hp: float = 100.0
var max_stamina: float = 100.0
var attack: float = 10.0
var defense: float = 3.0
var crit_chance: float = 0.08
var crit_multiplier: float = 1.65
var stamina_regen_mult: float = 1.0
var low_hp_damage_reduction: float = 0.0
var reward_bonus_mult: float = 1.0
var skill_power_mult: float = 1.0
var reach_bonus: float = 0.0


func reset_new_character() -> void:
	level = 1
	current_exp = 0
	skill_points = 0
	attribute_points = 0
	vigor = ATTR_BASE
	endurance = ATTR_BASE
	strength = ATTR_BASE
	dexterity = ATTR_BASE
	arcane = ATTR_BASE
	recalculate(null, null)


func get_exp_to_next_level(for_level: int = -1) -> int:
	var lvl := level if for_level <= 0 else for_level
	if lvl >= MAX_LEVEL:
		return 0
	return maxi(100, roundi(100.0 * pow(float(lvl), 1.45)))


func get_exp_ratio() -> float:
	if level >= MAX_LEVEL:
		return 1.0
	var need := get_exp_to_next_level()
	return clampf(float(current_exp) / float(maxi(1, need)), 0.0, 1.0)


func add_exp(raw_amount: int, equipment: RPGEquipment = null, skill_tree: RPGSkillTree = null) -> int:
	if raw_amount <= 0 or level >= MAX_LEVEL:
		return 0
	var gained := maxi(1, roundi(float(raw_amount) * reward_bonus_mult))
	current_exp += gained
	var levels_gained := 0
	while level < MAX_LEVEL:
		var need := get_exp_to_next_level()
		if current_exp < need:
			break
		current_exp -= need
		level += 1
		skill_points += 1
		attribute_points += 2
		levels_gained += 1
	recalculate(equipment, skill_tree)
	exp_gained.emit(gained, current_exp, get_exp_to_next_level())
	if levels_gained > 0:
		leveled_up.emit(level, skill_points)
	return levels_gained


func spend_skill_point() -> bool:
	if skill_points <= 0:
		return false
	skill_points -= 1
	stats_updated.emit()
	return true


func get_attribute(attr_id: String) -> int:
	match attr_id:
		"vigor":
			return vigor
		"endurance":
			return endurance
		"strength":
			return strength
		"dexterity":
			return dexterity
		"arcane":
			return arcane
	return ATTR_BASE


func allocate_attribute(attr_id: String, equipment: RPGEquipment = null, skill_tree: RPGSkillTree = null) -> bool:
	if attribute_points <= 0 or not (attr_id in ATTR_ORDER):
		return false
	var cur := get_attribute(attr_id)
	if cur >= ATTR_MAX:
		return false
	match attr_id:
		"vigor":
			vigor += 1
		"endurance":
			endurance += 1
		"strength":
			strength += 1
		"dexterity":
			dexterity += 1
		"arcane":
			arcane += 1
	attribute_points -= 1
	recalculate(equipment, skill_tree)
	return true


func recalculate(equipment: RPGEquipment = null, skill_tree: RPGSkillTree = null) -> void:
	var lvl_idx := float(maxi(0, level - 1))
	var vig_bonus := float(maxi(0, vigor - ATTR_BASE))
	var end_bonus := float(maxi(0, endurance - ATTR_BASE))
	var dex_bonus := float(maxi(0, dexterity - ATTR_BASE))
	var arc_bonus := float(maxi(0, arcane - ATTR_BASE))

	var base_hp := 100.0 + lvl_idx * 16.0 + vig_bonus * 14.0
	var base_stam := 100.0 + lvl_idx * 5.0 + end_bonus * 8.0
	var base_atk := 8.0 + lvl_idx * 2.5
	var base_def := 2.0 + lvl_idx * 1.2 + vig_bonus * 0.25
	var base_crit := 0.08 + dex_bonus * 0.008
	var base_crit_mult := 1.65

	var eq_atk := 0.0
	var eq_scale := 0.0
	var eq_def := 0.0
	var eq_hp := 0.0
	var eq_crit := 0.0
	var eq_reach := 0.0
	if equipment != null:
		eq_atk = equipment.get_equipped_weapon_attack()
		eq_scale = equipment.get_weapon_scaling_bonus(equipment.equipped_weapon_id, strength, dexterity, arcane)
		eq_crit = equipment.get_equipped_weapon_crit()
		eq_reach = equipment.get_equipped_weapon_reach_bonus()
		eq_def = equipment.get_equipped_armor_defense()
		eq_hp = equipment.get_equipped_armor_hp()
	else:
		eq_scale = float(maxi(0, strength - ATTR_BASE)) * 0.45 + dex_bonus * 0.45

	var atk_pct := 0.0
	var sk_hp := 0.0
	var sk_def := 0.0
	var sk_crit := 0.0
	var sk_crit_mult := 0.0
	var sk_stam_regen := 0.0
	var sk_low_hp_dr := 0.0
	var sk_reward := 0.0

	if skill_tree != null:
		atk_pct = float(skill_tree.get_rank("keen_edge")) * 0.12
		sk_crit = float(skill_tree.get_rank("executioner")) * 0.06
		sk_crit_mult = float(skill_tree.get_rank("executioner")) * 0.18
		sk_hp = float(skill_tree.get_rank("iron_vigor")) * 30.0
		sk_def = float(skill_tree.get_rank("iron_vigor")) * 3.0
		sk_low_hp_dr = float(skill_tree.get_rank("bastion")) * 0.12
		sk_stam_regen = float(skill_tree.get_rank("swift_footwork")) * 0.15
		sk_reward = float(skill_tree.get_rank("treasure_seeker")) * 0.25

	max_hp = base_hp + eq_hp + sk_hp
	max_stamina = base_stam
	attack = (base_atk + eq_atk + eq_scale) * (1.0 + atk_pct)
	defense = base_def + eq_def + sk_def
	crit_chance = clampf(base_crit + eq_crit + sk_crit, 0.05, 0.75)
	crit_multiplier = base_crit_mult + sk_crit_mult
	stamina_regen_mult = 1.0 + sk_stam_regen + end_bonus * 0.03
	low_hp_damage_reduction = clampf(sk_low_hp_dr, 0.0, 0.45)
	reward_bonus_mult = 1.0 + sk_reward + arc_bonus * 0.03
	skill_power_mult = 1.0 + arc_bonus * 0.025
	reach_bonus = eq_reach
	stats_updated.emit()


func compute_outgoing_damage(heavy: bool = false, skill_mult: float = 1.0) -> Dictionary:
	var base := attack * (1.62 if heavy else 1.0) * skill_mult
	var is_crit := randf() < crit_chance
	var total := base * (crit_multiplier if is_crit else 1.0)
	return {
		"amount": maxf(1.0, total),
		"is_crit": is_crit,
	}


func compute_incoming_damage(raw_damage: float, current_hp_ratio: float = 1.0) -> float:
	var mitigated := raw_damage * (100.0 / (100.0 + maxf(0.0, defense) * 3.5))
	if current_hp_ratio < 0.40 and low_hp_damage_reduction > 0.0:
		mitigated *= (1.0 - low_hp_damage_reduction)
	return maxf(1.0, mitigated)


func to_dict() -> Dictionary:
	return {
		"level": level,
		"exp": current_exp,
		"skill_points": skill_points,
		"attribute_points": attribute_points,
		"attributes": {
			"vigor": vigor,
			"endurance": endurance,
			"strength": strength,
			"dexterity": dexterity,
			"arcane": arcane,
		},
	}


func from_dict(data: Dictionary, equipment: RPGEquipment = null, skill_tree: RPGSkillTree = null) -> void:
	level = clampi(int(data.get("level", 1)), 1, MAX_LEVEL)
	current_exp = maxi(0, int(data.get("exp", 0)))
	skill_points = maxi(0, int(data.get("skill_points", 0)))
	attribute_points = maxi(0, int(data.get("attribute_points", 0)))
	var attrs: Variant = data.get("attributes", {})
	if attrs is Dictionary:
		var ad := attrs as Dictionary
		vigor = clampi(int(ad.get("vigor", ATTR_BASE)), ATTR_BASE, ATTR_MAX)
		endurance = clampi(int(ad.get("endurance", ATTR_BASE)), ATTR_BASE, ATTR_MAX)
		strength = clampi(int(ad.get("strength", ATTR_BASE)), ATTR_BASE, ATTR_MAX)
		dexterity = clampi(int(ad.get("dexterity", ATTR_BASE)), ATTR_BASE, ATTR_MAX)
		arcane = clampi(int(ad.get("arcane", ATTR_BASE)), ATTR_BASE, ATTR_MAX)
	recalculate(equipment, skill_tree)
