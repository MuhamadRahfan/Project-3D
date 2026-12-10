class_name RPGEquipment
extends RefCounted

signal equipment_changed
signal currency_changed(gold: int, essence: int, potions: int)

const MAX_UPGRADE_LEVEL := 5

const WEAPON_ORDER: Array[String] = [
	"sword_A", "dagger_A", "axe_A", "hammer_A",
	"sword_B", "axe_B", "spear_A", "dagger_B", "sword_C",
	"sword_D", "axe_C", "sword_E", "halberd",
]

const WEAPON_CATALOG: Dictionary = {
	"sword_A": {
		"id": "sword_A",
		"name": "Weathered Shortblade",
		"short_name": "Shortblade",
		"rarity": "Common",
		"icon": "sword",
		"specialty": "combat",
		"model_path": "res://assets/weapons/sword_A.gltf",
		"attack": 14.0,
		"crit": 0.02,
		"reach": 0.15,
		"craft_gold": 35,
		"craft_essence": 0,
		"desc": "Starter adventurer blade given in Eternal Ruin's Sanctuary.",
		"accent": Color(0.80, 0.85, 0.90),
	},
	"dagger_A": {
		"id": "dagger_A",
		"name": "Scout Dagger",
		"short_name": "Dagger",
		"rarity": "Common",
		"icon": "sword",
		"specialty": "combat",
		"model_path": "res://assets/weapons/dagger_A.gltf",
		"attack": 13.0,
		"crit": 0.08,
		"reach": -0.1,
		"craft_gold": 45,
		"craft_essence": 0,
		"desc": "Swift iron dagger with elevated critical strike chance.",
		"accent": Color(0.76, 0.86, 0.88),
	},
	"axe_A": {
		"id": "axe_A",
		"name": "Raider Hatchet",
		"short_name": "Hatchet",
		"rarity": "Common",
		"icon": "axe",
		"specialty": "combat",
		"model_path": "res://assets/weapons/axe_A.gltf",
		"attack": 16.0,
		"crit": 0.02,
		"reach": 0.2,
		"craft_gold": 50,
		"craft_essence": 1,
		"desc": "Heavy cleaving battle hatchet favored by Grove raiders.",
		"accent": Color(0.88, 0.72, 0.44),
	},
	"hammer_A": {
		"id": "hammer_A",
		"name": "Iron Warhammer",
		"short_name": "Warhammer",
		"rarity": "Common",
		"icon": "axe",
		"specialty": "combat",
		"model_path": "res://assets/weapons/pbr/ornate_war_hammer/ornate_war_hammer_1k.gltf",
		"attack": 17.0,
		"crit": 0.03,
		"reach": 0.25,
		"craft_gold": 55,
		"craft_essence": 1,
		"desc": "Crushing iron warhammer built to shatter shields and bones.",
		"accent": Color(0.74, 0.80, 0.88),
	},
	"sword_B": {
		"id": "sword_B",
		"name": "Knight Broadsword",
		"short_name": "Broadsword",
		"rarity": "Rare",
		"icon": "sword",
		"specialty": "combat",
		"model_path": "res://assets/weapons/pbr/medieval-longsword.glb",
		"attack": 22.0,
		"crit": 0.05,
		"reach": 0.3,
		"craft_gold": 95,
		"craft_essence": 2,
		"desc": "Balanced steel broadsword forged for frontline combat.",
		"accent": Color(0.38, 0.76, 1.0),
	},
	"axe_B": {
		"id": "axe_B",
		"name": "Berserker Axe",
		"short_name": "War Axe",
		"rarity": "Rare",
		"icon": "axe",
		"specialty": "combat",
		"model_path": "res://assets/weapons/axe_B.gltf",
		"attack": 24.0,
		"crit": 0.04,
		"reach": 0.35,
		"craft_gold": 110,
		"craft_essence": 2,
		"desc": "Brutal twin-edge waraxe prized by Grove vanguard fighters.",
		"accent": Color(0.92, 0.68, 0.34),
	},
	"spear_A": {
		"id": "spear_A",
		"name": "Forest Pike",
		"short_name": "Pike",
		"rarity": "Rare",
		"icon": "sword",
		"specialty": "combat",
		"model_path": "res://assets/weapons/spear_A.gltf",
		"attack": 21.0,
		"crit": 0.06,
		"reach": 0.75,
		"craft_gold": 115,
		"craft_essence": 2,
		"desc": "Extended polearm keeping undead foes at safe distance.",
		"accent": Color(0.42, 0.84, 0.68),
	},
	"dagger_B": {
		"id": "dagger_B",
		"name": "Shadow Fang",
		"short_name": "Shadow Fang",
		"rarity": "Rare",
		"icon": "sword",
		"specialty": "combat",
		"model_path": "res://assets/weapons/pbr/ornate_medieval_dagger/ornate_medieval_dagger_1k.gltf",
		"attack": 20.0,
		"crit": 0.14,
		"reach": 0.1,
		"craft_gold": 120,
		"craft_essence": 2,
		"desc": "Razor-edged assassin blade with lethal critical precision.",
		"accent": Color(0.58, 0.76, 1.0),
	},
	"sword_C": {
		"id": "sword_C",
		"name": "Runed Blade",
		"short_name": "Runed Blade",
		"rarity": "Rare",
		"icon": "sword",
		"specialty": "combat",
		"model_path": "res://assets/weapons/pbr/runic-fantasy-sword.glb",
		"attack": 26.0,
		"crit": 0.07,
		"reach": 0.4,
		"craft_gold": 150,
		"craft_essence": 3,
		"desc": "Ancient steel etched with glowing Sanctuary runes.",
		"accent": Color(0.42, 0.82, 1.0),
	},
	"sword_D": {
		"id": "sword_D",
		"name": "Sunfire Greatsword",
		"short_name": "Sunfire",
		"rarity": "Epic",
		"icon": "sword",
		"specialty": "combat",
		"model_path": "res://assets/weapons/pbr/cursed-claymore.glb",
		"attack": 34.0,
		"crit": 0.09,
		"reach": 0.55,
		"craft_gold": 240,
		"craft_essence": 4,
		"desc": "Radiant greatsword tempered to purge Crypt guardians.",
		"accent": Color(0.82, 0.48, 1.0),
	},
	"axe_C": {
		"id": "axe_C",
		"name": "Titan Waraxe",
		"short_name": "Titan Axe",
		"rarity": "Epic",
		"icon": "axe",
		"specialty": "combat",
		"model_path": "res://assets/weapons/axe_C.gltf",
		"attack": 36.0,
		"crit": 0.06,
		"reach": 0.55,
		"craft_gold": 255,
		"craft_essence": 4,
		"desc": "Colossal dungeon-forged greataxe with shattering cleave.",
		"accent": Color(0.84, 0.46, 0.98),
	},
	"sword_E": {
		"id": "sword_E",
		"name": "Mythic Groveblade",
		"short_name": "Groveblade",
		"rarity": "Legendary",
		"icon": "sword",
		"specialty": "combat",
		"model_path": "res://assets/weapons/pbr/antique_estoc/antique_estoc_1k.gltf",
		"attack": 46.0,
		"crit": 0.14,
		"reach": 0.7,
		"craft_gold": 420,
		"craft_essence": 6,
		"desc": "Legendary relic blade of Eternal Ruin's ancient wardens.",
		"accent": Color(1.0, 0.80, 0.24),
	},
	"halberd": {
		"id": "halberd",
		"name": "Warlord Halberd",
		"short_name": "Halberd",
		"rarity": "Legendary",
		"icon": "axe",
		"specialty": "combat",
		"model_path": "res://assets/weapons/pbr/dark-knight-halberd.glb",
		"attack": 48.0,
		"crit": 0.10,
		"reach": 0.85,
		"craft_gold": 440,
		"craft_essence": 6,
		"desc": "Masterwork boss-slaying halberd of unmatched reach and force.",
		"accent": Color(1.0, 0.76, 0.22),
	},
}

const ARMOR_ORDER: Array[String] = [
	"adventurer_tunic",
	"leather_jerkin",
	"ironbark_mail",
	"knight_plate",
	"dark_knight",
	"grove_aegis",
]

const ARMOR_CATALOG: Dictionary = {
	"adventurer_tunic": {
		"id": "adventurer_tunic",
		"name": "Simple Adventurer Tunic",
		"rarity": "Common",
		"defense": 1.0,
		"max_hp": 0.0,
		"craft_gold": 0,
		"craft_essence": 0,
		"desc": "Humble traveler attire worn at the start of the journey.",
		"accent": Color(0.76, 0.78, 0.74),
	},
	"leather_jerkin": {
		"id": "leather_jerkin",
		"name": "Stitched Leather Jerkin",
		"rarity": "Common",
		"defense": 5.0,
		"max_hp": 25.0,
		"craft_gold": 55,
		"craft_essence": 1,
		"desc": "Reinforced scout leather offering nimble protection.",
		"accent": Color(0.76, 0.56, 0.34),
	},
	"ironbark_mail": {
		"id": "ironbark_mail",
		"name": "Ironbark Chainmail",
		"rarity": "Rare",
		"defense": 11.0,
		"max_hp": 60.0,
		"craft_gold": 125,
		"craft_essence": 2,
		"desc": "Interlocking iron rings forged for dark forest skirmishes.",
		"accent": Color(0.42, 0.78, 0.96),
	},
	"knight_plate": {
		"id": "knight_plate",
		"name": "Vanguard Knight Plate",
		"rarity": "Epic",
		"defense": 18.0,
		"max_hp": 110.0,
		"craft_gold": 230,
		"craft_essence": 4,
		"desc": "Full medieval fluted steel plate forged for frontline knight combat.",
		"accent": Color(0.80, 0.46, 1.0),
	},
	"dark_knight": {
		"id": "dark_knight",
		"name": "Abyssal Dark Knight Plate",
		"rarity": "Epic",
		"defense": 23.0,
		"max_hp": 145.0,
		"craft_gold": 310,
		"craft_essence": 5,
		"desc": "Obsidian-forged dark knight plate crowned with a horned draconic helm.",
		"accent": Color(0.92, 0.24, 0.28),
	},
	"grove_aegis": {
		"id": "grove_aegis",
		"name": "Grove Warden Aegis",
		"rarity": "Legendary",
		"defense": 28.0,
		"max_hp": 180.0,
		"craft_gold": 390,
		"craft_essence": 6,
		"desc": "Ancient Guardian bronze-gold plate blessed by the Sanctuary runes.",
		"accent": Color(1.0, 0.80, 0.24),
	},
}

var owned_weapons: Array[String] = ["sword_A"]
var owned_armors: Array[String] = ["adventurer_tunic"]
var equipped_weapon_id: String = "sword_A"
var equipped_armor_id: String = "adventurer_tunic"
var weapon_upgrades: Dictionary = {} # weapon_id -> int (0..5)
var armor_upgrades: Dictionary = {} # armor_id -> int (0..5)
var gold: int = 25
var monster_essence: int = 0
var potions: int = 2


func reset_new_adventurer() -> void:
	# New world starts with exactly one starter sword (equipped & active) and base traveler tunic
	owned_weapons.assign(["sword_A"])
	owned_armors.assign(["adventurer_tunic"])
	equipped_weapon_id = "sword_A"
	equipped_armor_id = "adventurer_tunic"
	weapon_upgrades.clear()
	armor_upgrades.clear()
	gold = 25
	monster_essence = 0
	potions = 2
	equipment_changed.emit()
	currency_changed.emit(gold, monster_essence, potions)


func has_weapon(weapon_id: String) -> bool:
	return weapon_id != "" and owned_weapons.has(weapon_id)


func has_armor(armor_id: String) -> bool:
	return armor_id != "" and owned_armors.has(armor_id)


func grant_weapon(weapon_id: String, auto_equip_if_none: bool = true) -> bool:
	if not WEAPON_CATALOG.has(weapon_id):
		return false
	var added := false
	if not owned_weapons.has(weapon_id):
		owned_weapons.append(weapon_id)
		added = true
	if auto_equip_if_none and equipped_weapon_id == "":
		equipped_weapon_id = weapon_id
	equipment_changed.emit()
	return added


func grant_armor(armor_id: String, auto_equip: bool = false) -> bool:
	if not ARMOR_CATALOG.has(armor_id):
		return false
	var added := false
	if not owned_armors.has(armor_id):
		owned_armors.append(armor_id)
		added = true
	if auto_equip:
		equipped_armor_id = armor_id
	equipment_changed.emit()
	return added


func equip_weapon(weapon_id: String) -> bool:
	if weapon_id == "":
		equipped_weapon_id = ""
		equipment_changed.emit()
		return true
	if not owned_weapons.has(weapon_id):
		return false
	equipped_weapon_id = weapon_id
	equipment_changed.emit()
	return true


func equip_armor(armor_id: String) -> bool:
	if not owned_armors.has(armor_id):
		return false
	equipped_armor_id = armor_id
	equipment_changed.emit()
	return true


func get_weapon_upgrade_level(weapon_id: String) -> int:
	return clampi(int(weapon_upgrades.get(weapon_id, 0)), 0, MAX_UPGRADE_LEVEL)


func get_armor_upgrade_level(armor_id: String) -> int:
	return clampi(int(armor_upgrades.get(armor_id, 0)), 0, MAX_UPGRADE_LEVEL)


func get_weapon_attack(weapon_id: String) -> float:
	if weapon_id == "" or not WEAPON_CATALOG.has(weapon_id):
		return 0.0
	var cfg: Dictionary = WEAPON_CATALOG[weapon_id] as Dictionary
	var upg := get_weapon_upgrade_level(weapon_id)
	return float(cfg["attack"]) * (1.0 + float(upg) * 0.18)


func get_equipped_weapon_attack() -> float:
	return get_weapon_attack(equipped_weapon_id)


func get_equipped_weapon_crit() -> float:
	if equipped_weapon_id == "" or not WEAPON_CATALOG.has(equipped_weapon_id):
		return 0.0
	return float((WEAPON_CATALOG[equipped_weapon_id] as Dictionary).get("crit", 0.0))


const SCALING_WEIGHTS: Dictionary = {
	"S": 1.35,
	"A": 1.00,
	"B": 0.72,
	"C": 0.48,
	"D": 0.25,
	"-": 0.0,
}

const WEAPON_SCALING: Dictionary = {
	"sword_A": {"str": "C", "dex": "C", "arc": "-"},
	"dagger_A": {"str": "D", "dex": "A", "arc": "-"},
	"axe_A": {"str": "B", "dex": "D", "arc": "-"},
	"hammer_A": {"str": "B", "dex": "-", "arc": "-"},
	"sword_B": {"str": "B", "dex": "C", "arc": "-"},
	"axe_B": {"str": "A", "dex": "D", "arc": "-"},
	"spear_A": {"str": "C", "dex": "B", "arc": "-"},
	"dagger_B": {"str": "D", "dex": "S", "arc": "D"},
	"sword_C": {"str": "B", "dex": "B", "arc": "C"},
	"sword_D": {"str": "B", "dex": "B", "arc": "B"},
	"axe_C": {"str": "S", "dex": "D", "arc": "-"},
	"sword_E": {"str": "A", "dex": "A", "arc": "B"},
	"halberd": {"str": "S", "dex": "C", "arc": "-"},
}


func get_weapon_scaling(weapon_id: String) -> Dictionary:
	return (WEAPON_SCALING.get(weapon_id, {"str": "D", "dex": "D", "arc": "-"}) as Dictionary)


func get_weapon_scaling_label(weapon_id: String) -> String:
	if weapon_id == "" or not WEAPON_CATALOG.has(weapon_id):
		return "Bare Hands"
	var sc := get_weapon_scaling(weapon_id)
	var parts: Array[String] = []
	for k in [["str", "STR"], ["dex", "DEX"], ["arc", "ARC"]]:
		var grade := String(sc.get(k[0], "-"))
		if grade != "-" and grade != "":
			parts.append("%s %s" % [k[1], grade])
	return " / ".join(parts) if not parts.is_empty() else "None"


func get_weapon_scaling_bonus(weapon_id: String, str_val: int, dex_val: int, arc_val: int) -> float:
	if weapon_id == "" or not WEAPON_CATALOG.has(weapon_id):
		return float(maxi(0, str_val - 10)) * 0.45 + float(maxi(0, dex_val - 10)) * 0.45
	var sc := get_weapon_scaling(weapon_id)
	var upg := get_weapon_upgrade_level(weapon_id)
	var upg_mult := 1.0 + float(upg) * 0.14
	var base_atk := float((WEAPON_CATALOG[weapon_id] as Dictionary)["attack"])
	var str_w := float(SCALING_WEIGHTS.get(String(sc.get("str", "-")), 0.0))
	var dex_w := float(SCALING_WEIGHTS.get(String(sc.get("dex", "-")), 0.0))
	var arc_w := float(SCALING_WEIGHTS.get(String(sc.get("arc", "-")), 0.0))
	var bonus := (
		float(maxi(0, str_val - 10)) * str_w
		+ float(maxi(0, dex_val - 10)) * dex_w
		+ float(maxi(0, arc_val - 10)) * arc_w
	) * (0.65 + base_atk * 0.025) * upg_mult
	return bonus


func get_equipped_weapon_reach_bonus() -> float:
	if equipped_weapon_id == "" or not WEAPON_CATALOG.has(equipped_weapon_id):
		return 0.0
	return float((WEAPON_CATALOG[equipped_weapon_id] as Dictionary).get("reach", 0.0))


func get_armor_defense(armor_id: String) -> float:
	if not ARMOR_CATALOG.has(armor_id):
		return 1.0
	var cfg: Dictionary = ARMOR_CATALOG[armor_id] as Dictionary
	var upg := get_armor_upgrade_level(armor_id)
	return float(cfg["defense"]) * (1.0 + float(upg) * 0.18)


func get_armor_hp(armor_id: String) -> float:
	if not ARMOR_CATALOG.has(armor_id):
		return 0.0
	var cfg: Dictionary = ARMOR_CATALOG[armor_id] as Dictionary
	var upg := get_armor_upgrade_level(armor_id)
	return float(cfg["max_hp"]) * (1.0 + float(upg) * 0.18)


func get_equipped_armor_defense() -> float:
	return get_armor_defense(equipped_armor_id)


func get_equipped_armor_hp() -> float:
	return get_armor_hp(equipped_armor_id)


func get_weapon_display_name(weapon_id: String) -> String:
	if weapon_id == "" or not WEAPON_CATALOG.has(weapon_id):
		return "Bare Hands"
	var base := String((WEAPON_CATALOG[weapon_id] as Dictionary)["name"])
	var upg := get_weapon_upgrade_level(weapon_id)
	return "%s +%d" % [base, upg] if upg > 0 else base


func get_armor_display_name(armor_id: String) -> String:
	if not ARMOR_CATALOG.has(armor_id):
		return "Simple Adventurer Tunic"
	var base := String((ARMOR_CATALOG[armor_id] as Dictionary)["name"])
	var upg := get_armor_upgrade_level(armor_id)
	return "%s +%d" % [base, upg] if upg > 0 else base


func get_upgrade_cost(current_lvl: int) -> Dictionary:
	return {
		"gold": 40 + current_lvl * 35,
		"essence": current_lvl,
	}


func upgrade_weapon(weapon_id: String, _legacy_ore: int = 0) -> Dictionary:
	if not has_weapon(weapon_id):
		return {"ok": false, "msg": "Weapon not owned!"}
	var cur := get_weapon_upgrade_level(weapon_id)
	if cur >= MAX_UPGRADE_LEVEL:
		return {"ok": false, "msg": "Weapon is already at Max (+5)!"}
	var cost := get_upgrade_cost(cur)
	var need_g: int = int(cost["gold"])
	var need_ess: int = int(cost["essence"])
	if gold < need_g or monster_essence < need_ess:
		return {"ok": false, "msg": "Need %dG%s" % [need_g, (", %d Essence" % need_ess) if need_ess > 0 else ""]}
	gold -= need_g
	monster_essence -= need_ess
	weapon_upgrades[weapon_id] = cur + 1
	equipment_changed.emit()
	currency_changed.emit(gold, monster_essence, potions)
	return {
		"ok": true,
		"spent_essence": need_ess,
		"new_level": cur + 1,
		"msg": "Tempered %s!" % get_weapon_display_name(weapon_id),
	}


func upgrade_armor(armor_id: String, _legacy_ore: int = 0) -> Dictionary:
	if not has_armor(armor_id):
		return {"ok": false, "msg": "Armor not owned!"}
	var cur := get_armor_upgrade_level(armor_id)
	if cur >= MAX_UPGRADE_LEVEL:
		return {"ok": false, "msg": "Armor is already at Max (+5)!"}
	var cost := get_upgrade_cost(cur)
	var need_g: int = int(cost["gold"])
	var need_ess: int = int(cost["essence"])
	if gold < need_g or monster_essence < need_ess:
		return {"ok": false, "msg": "Need %dG%s" % [need_g, (", %d Essence" % need_ess) if need_ess > 0 else ""]}
	gold -= need_g
	monster_essence -= need_ess
	armor_upgrades[armor_id] = cur + 1
	equipment_changed.emit()
	currency_changed.emit(gold, monster_essence, potions)
	return {
		"ok": true,
		"spent_essence": need_ess,
		"new_level": cur + 1,
		"msg": "Reinforced %s!" % get_armor_display_name(armor_id),
	}


func craft_weapon(weapon_id: String, _legacy_ore: int = 0, _legacy_wood: int = 0) -> Dictionary:
	if not WEAPON_CATALOG.has(weapon_id):
		return {"ok": false, "msg": "Unknown weapon"}
	if has_weapon(weapon_id):
		return {"ok": false, "msg": "Already owned!"}
	var cfg: Dictionary = WEAPON_CATALOG[weapon_id] as Dictionary
	var ng: int = int(cfg["craft_gold"])
	var ness: int = int(cfg.get("craft_essence", 0))
	if gold < ng or monster_essence < ness:
		return {"ok": false, "msg": "Need %dG%s" % [ng, (", %d Essence" % ness) if ness > 0 else ""]}
	gold -= ng
	monster_essence -= ness
	grant_weapon(weapon_id, true)
	currency_changed.emit(gold, monster_essence, potions)
	return {"ok": true, "spent_essence": ness, "msg": "Forged %s!" % String(cfg["name"])}


func craft_armor(armor_id: String, _legacy_ore: int = 0, _legacy_wood: int = 0) -> Dictionary:
	if not ARMOR_CATALOG.has(armor_id):
		return {"ok": false, "msg": "Unknown armor"}
	if has_armor(armor_id):
		return {"ok": false, "msg": "Already owned!"}
	var cfg: Dictionary = ARMOR_CATALOG[armor_id] as Dictionary
	var ng: int = int(cfg["craft_gold"])
	var ness: int = int(cfg.get("craft_essence", 0))
	if gold < ng or monster_essence < ness:
		return {"ok": false, "msg": "Need %dG%s" % [ng, (", %d Essence" % ness) if ness > 0 else ""]}
	gold -= ng
	monster_essence -= ness
	grant_armor(armor_id, true)
	currency_changed.emit(gold, monster_essence, potions)
	return {"ok": true, "spent_essence": ness, "msg": "Forged & Equipped %s!" % String(cfg["name"])}


func add_gold(amount: int) -> void:
	if amount == 0:
		return
	gold = maxi(0, gold + amount)
	currency_changed.emit(gold, monster_essence, potions)


func add_essence(amount: int) -> void:
	if amount == 0:
		return
	monster_essence = maxi(0, monster_essence + amount)
	currency_changed.emit(gold, monster_essence, potions)


func add_potions(amount: int) -> void:
	if amount == 0:
		return
	potions = maxi(0, potions + amount)
	currency_changed.emit(gold, monster_essence, potions)


func to_dict() -> Dictionary:
	return {
		"owned_weapons": owned_weapons.duplicate(),
		"owned_armors": owned_armors.duplicate(),
		"equipped_weapon_id": equipped_weapon_id,
		"equipped_armor_id": equipped_armor_id,
		"weapon_upgrades": weapon_upgrades.duplicate(true),
		"armor_upgrades": armor_upgrades.duplicate(true),
		"gold": gold,
		"monster_essence": monster_essence,
		"potions": potions,
	}


func from_dict(data: Dictionary) -> void:
	owned_weapons.clear()
	var ow: Variant = data.get("owned_weapons", [])
	if ow is Array:
		for wv in (ow as Array):
			var ws := String(wv)
			if WEAPON_CATALOG.has(ws) and not owned_weapons.has(ws):
				owned_weapons.append(ws)

	owned_armors.clear()
	var oa: Variant = data.get("owned_armors", ["adventurer_tunic"])
	if oa is Array:
		for av in (oa as Array):
			var as_id := String(av)
			if ARMOR_CATALOG.has(as_id) and not owned_armors.has(as_id):
				owned_armors.append(as_id)
	if not owned_armors.has("adventurer_tunic"):
		owned_armors.insert(0, "adventurer_tunic")

	var ew := String(data.get("equipped_weapon_id", ""))
	equipped_weapon_id = ew if (ew == "" or owned_weapons.has(ew)) else (owned_weapons[0] if not owned_weapons.is_empty() else "")
	var ea := String(data.get("equipped_armor_id", "adventurer_tunic"))
	equipped_armor_id = ea if owned_armors.has(ea) else "adventurer_tunic"

	weapon_upgrades.clear()
	var wu: Variant = data.get("weapon_upgrades", {})
	if wu is Dictionary:
		for k in (wu as Dictionary).keys():
			weapon_upgrades[String(k)] = clampi(int((wu as Dictionary)[k]), 0, MAX_UPGRADE_LEVEL)

	armor_upgrades.clear()
	var au: Variant = data.get("armor_upgrades", {})
	if au is Dictionary:
		for k in (au as Dictionary).keys():
			armor_upgrades[String(k)] = clampi(int((au as Dictionary)[k]), 0, MAX_UPGRADE_LEVEL)

	gold = maxi(0, int(data.get("gold", 15)))
	monster_essence = maxi(0, int(data.get("monster_essence", 0)))
	potions = maxi(0, int(data.get("potions", 0)))
	equipment_changed.emit()
	currency_changed.emit(gold, monster_essence, potions)
