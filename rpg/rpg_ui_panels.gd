class_name RPGUIPanels
extends CanvasLayer

signal modal_closed

var _world_ref: WorldManager = null

# Dialogue Modal
var _dlg_overlay: ColorRect = null
var _dlg_name: Label = null
var _dlg_role: Label = null
var _dlg_body: Label = null
var _dlg_choices: VBoxContainer = null

# RPG Hub Modal (Character / Skills / Quests / Forge)
var _hub_overlay: ColorRect = null
var _hub_tabs: Dictionary = {}
var _hub_content: VBoxContainer = null
var _hub_header_lbl: Label = null
var _active_tab: String = "character"
var _built: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 6
	ensure_built()


func ensure_built() -> void:
	if _built:
		return
	_built = true
	_build_dialogue_modal()
	_build_rpg_hub_modal()


func bind_world(world: WorldManager) -> void:
	_world_ref = world


func is_any_open() -> bool:
	return (_dlg_overlay != null and _dlg_overlay.visible) or (_hub_overlay != null and _hub_overlay.visible)


func close_all() -> void:
	var was_open := is_any_open()
	if _dlg_overlay != null:
		_dlg_overlay.visible = false
	if _hub_overlay != null:
		_hub_overlay.visible = false
	if was_open:
		_set_paused(false)
		_set_mouse_captured(true)
		modal_closed.emit()


func _set_paused(p: bool) -> void:
	if is_inside_tree() and get_tree() != null:
		get_tree().paused = p


func _set_mouse_captured(captured: bool) -> void:
	if not (OS.has_feature("android") or OS.has_feature("ios") or OS.has_feature("mobile")) and DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED if captured else Input.MOUSE_MODE_VISIBLE)


func _build_dialogue_modal() -> void:
	_dlg_overlay = ColorRect.new()
	_dlg_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dlg_overlay.color = Color(0.02, 0.04, 0.04, 0.78)
	_dlg_overlay.visible = false
	add_child(_dlg_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dlg_overlay.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(680, 410)
	panel.add_theme_stylebox_override("panel", MenuTheme.panel_texture_box("panel_dialogue", 28, 22))
	center.add_child(panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	v.add_child(hdr)
	var dlg_icon := MenuTheme.make_icon_rect("dialogue", Vector2(24, 24), MenuTheme.TEXT_TITLE)
	if dlg_icon != null:
		hdr.add_child(dlg_icon)

	_dlg_name = Label.new()
	_dlg_name.text = "Elder Rowan"
	_dlg_name.add_theme_font_size_override("font_size", 24)
	_dlg_name.add_theme_color_override("font_color", MenuTheme.TEXT_TITLE)
	hdr.add_child(_dlg_name)

	_dlg_role = Label.new()
	_dlg_role.text = "Sanctuary Elder"
	_dlg_role.add_theme_font_size_override("font_size", 13)
	_dlg_role.add_theme_color_override("font_color", MenuTheme.TEXT_MUTED)
	v.add_child(_dlg_role)

	_dlg_body = Label.new()
	_dlg_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dlg_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_dlg_body.add_theme_font_size_override("font_size", 16)
	_dlg_body.add_theme_color_override("font_color", MenuTheme.TEXT_MAIN)
	v.add_child(_dlg_body)

	_dlg_choices = VBoxContainer.new()
	_dlg_choices.add_theme_constant_override("separation", 8)
	v.add_child(_dlg_choices)


func open_npc_dialogue(npc_id: String, world: WorldManager = null) -> void:
	ensure_built()
	if world != null:
		_world_ref = world
	if _world_ref == null or _world_ref.player == null or _world_ref.quest_system == null:
		return
	if _hub_overlay != null:
		_hub_overlay.visible = false

	var qs := _world_ref.quest_system
	for ch in _dlg_choices.get_children():
		ch.queue_free()

	match npc_id:
		"elder_rowan":
			_dlg_name.text = "Elder Rowan"
			_dlg_role.text = "Keeper of the Sanctuary • Main Story"
			if qs.get_state("mq_prologue") == RPGQuestSystem.QuestState.ACTIVE:
				_dlg_body.text = "\"Welcome, traveler. You stand in Eternal Ruin's Sanctuary with your Weathered Shortblade ready — yet destiny calls. A dark Blight awakens the ancient dead beyond these gates.\n\nTake these supplies and prove your courage against the Risen Skeletons patrolling the outskirts!\""
				_add_dlg_choice("ACCEPT SUPPLIES & BEGIN ADVENTURE (Complete Prologue)", true, func():
					qs.on_npc_talked("elder_rowan")
					close_all()
				)
			elif qs.get_state("mq_ch1_outskirts") == RPGQuestSystem.QuestState.READY_TURNIN:
				_dlg_body.text = "\"Well fought, young adventurer! The outskirts breathe easier tonight. Take this Stitched Leather Jerkin — and speak with Blacksmith Garrick to temper your steel with Gold!\""
				_add_dlg_choice("CLAIM REWARD & CONTINUE STORY (Chapter 2)", true, func():
					qs.on_npc_talked("elder_rowan")
					close_all()
				)
			elif qs.get_state("mq_ch3_crypt") == RPGQuestSystem.QuestState.ACTIVE:
				_dlg_body.text = "\"The Ancient Crypt Ruins lie northeast of Sanctuary (X: 46, Z: -24). Follow the stone road, cut down the fiends, and vanquish the Hollow Sentinel!\""
				_add_dlg_choice("OPEN QUEST LOG", false, func(): open_rpg_hub("quests"))
			elif qs.get_state("mq_ch4_boss") == RPGQuestSystem.QuestState.ACTIVE:
				_dlg_body.text = "\"The final battle awaits! The Blighted Castle Keep looms northwest of Sanctuary (X: -46, Z: -44). Prepare your finest blade, armor, and Crimson Flasks before confronting the Necromancer Lord!\""
				_add_dlg_choice("OPEN CHARACTER & SKILLS", false, func(): open_rpg_hub("skills"))
			elif qs.get_state("mq_ch4_boss") == RPGQuestSystem.QuestState.COMPLETED:
				_dlg_body.text = "\"Eternal Ruin sings your name, Champion! The Necromancer Lord is fallen, and peace returns to the Sanctuary village.\""
				_add_dlg_choice("OPEN HERO PROFILE", false, func(): open_rpg_hub("character"))
			else:
				_dlg_body.text = "\"Stay vigilant beyond the Sanctuary gates. Defeat monsters to gain EXP, unlock Skills in the RPG menu, and return whenever your quest objective is complete.\""
				_add_dlg_choice("VIEW QUEST LOG", false, func(): open_rpg_hub("quests"))

		"blacksmith_garrick":
			_dlg_name.text = "Blacksmith Garrick"
			_dlg_role.text = "Master Forgesmith • Weapon & Armor Upgrades"
			_dlg_body.text = "\"Steel wins battles where courage alone falters! Bring me Gold and Monster Essence — I'll temper your weapons & armor up to +5, or forge legendary new gear.\""
			_add_dlg_choice("OPEN BLACKSMITH FORGE & UPGRADES", true, func():
				open_rpg_hub("forge")
			)
			_add_dlg_choice("BUY CRIMSON FLASK (25 Gold)", false, func():
				_buy_health_potion()
				open_npc_dialogue("blacksmith_garrick")
			)

		"scout_lyra":
			_dlg_name.text = "Scout Lyra"
			_dlg_role.text = "Grove Pathfinder • Side Quests & Roads"
			_dlg_body.text = "\"I've mapped the roads beyond Sanctuary. The Ancient Crypt Ruins lie east at (X: 46, Z: -24) and the Blighted Castle Keep northwest at (X: -46, Z: -44). Looking for extra Gold, EXP, and Runed steel?\""
			for sq_id: String in ["sq_bounty_raiders", "sq_waystone_warden", "sq_biome_explorer"]:
				var st := qs.get_state(sq_id)
				var cfg: Dictionary = RPGQuestSystem.QUEST_CATALOG[sq_id] as Dictionary
				if st == RPGQuestSystem.QuestState.AVAILABLE:
					var qid_cap: String = sq_id
					_add_dlg_choice("ACCEPT SIDE QUEST: %s (%s)" % [String(cfg["title"]), RPGQuestSystem.format_reward_text(cfg["reward"] as Dictionary)], true, func():
						qs.accept_quest(qid_cap)
						open_npc_dialogue("scout_lyra")
					)
				elif st == RPGQuestSystem.QuestState.READY_TURNIN:
					var qid_cap2: String = sq_id
					_add_dlg_choice("TURN IN: %s" % String(cfg["title"]), true, func():
						qs.complete_quest(qid_cap2)
						open_npc_dialogue("scout_lyra")
					)
			_add_dlg_choice("VIEW ALL QUESTS", false, func(): open_rpg_hub("quests"))

		"merchant_maren":
			_dlg_name.text = "Merchant Maren"
			_dlg_role.text = "Sanctuary Trading Post • Potions & Trade"
			_dlg_body.text = "\"Welcome to the Trading Post! Step inside anytime to browse supplies. Stock up on Crimson Flasks before climbing Cragpeak Highlands or exploring the Ruined Settlement.\""
			_add_dlg_choice("BUY CRIMSON FLASK (25 Gold)", true, func():
				_buy_health_potion()
				open_npc_dialogue("merchant_maren")
			)
			_add_dlg_choice("BUY SUPPLY BUNDLE — 3x FLASKS (65 Gold)", false, func():
				var pl := _world_ref.player
				if pl.rpg_equipment.gold >= 65:
					pl.rpg_equipment.gold -= 65
					pl.rpg_equipment.potions += 3
					pl._emit_all_state()
					_world_ref.toast_message.emit("Purchased 3x Crimson Flasks (-65G)")
				else:
					_world_ref.toast_message.emit("Need 65 Gold for Supply Bundle.")
				open_npc_dialogue("merchant_maren")
			)
			_add_dlg_choice("SELL 1 MONSTER ESSENCE (+20 Gold)", false, func():
				var pl := _world_ref.player
				if pl.rpg_equipment.monster_essence >= 1:
					pl.rpg_equipment.monster_essence -= 1
					pl.rpg_equipment.gold += 20
					pl._emit_all_state()
					_world_ref.toast_message.emit("Sold 1 Monster Essence (+20G)")
				else:
					_world_ref.toast_message.emit("No Monster Essence to trade.")
				open_npc_dialogue("merchant_maren")
			)
			_add_dlg_choice("OPEN EQUIPMENT & GEAR", false, func(): open_rpg_hub("forge"))

		"innkeeper_bramble":
			_dlg_name.text = "Innkeeper Bramble"
			_dlg_role.text = "Hearthstone Tavern & Inn • Rest & Rumors"
			_dlg_body.text = "\"Warm hearth, sturdy roof, and a soft bed upstairs! Rest here to mend your wounds, refill your flasks, and record your journey before venturing out.\""
			_add_dlg_choice("REST AT HEARTHSTONE INN (Full HP/Stamina + 3 Flasks + Save)", true, func():
				var pl := _world_ref.player
				pl.hp = pl.max_hp
				pl.stamina = pl.max_stamina
				if pl.rpg_equipment.potions < 3:
					pl.rpg_equipment.potions = 3
				pl._emit_all_state()
				_world_ref.spawn_heal_vfx(pl.global_position)
				_world_ref.save_current_world()
				_world_ref.toast_message.emit("Rested at Hearthstone Inn — HP, Stamina & Flasks restored!")
				close_all()
			)
			_add_dlg_choice("ASK ABOUT NEARBY REGIONS", false, func():
				_world_ref.toast_message.emit("Roads: Ancient Forest (W), Ruined Settlement (NE), Cragpeak Highlands (SE).")
				close_all()
			)

	_add_dlg_choice("FAREWELL", false, func(): close_all())

	_dlg_overlay.visible = true
	_set_paused(true)
	_set_mouse_captured(false)


func _add_dlg_choice(text: String, primary: bool, action: Callable) -> void:
	var btn := Button.new()
	btn.text = text
	if primary:
		MenuTheme.style_primary_button(btn, 15, 44)
	else:
		MenuTheme.style_button(btn, MenuTheme.BG_CARD, MenuTheme.BORDER_SUBTLE, 14, 40)
	btn.pressed.connect(action)
	_dlg_choices.add_child(btn)


func _build_rpg_hub_modal() -> void:
	_hub_overlay = ColorRect.new()
	_hub_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hub_overlay.color = Color(0.02, 0.04, 0.04, 0.84)
	_hub_overlay.visible = false
	add_child(_hub_overlay)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 36)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_right", 36)
	margin.add_theme_constant_override("margin_bottom", 22)
	_hub_overlay.add_child(margin)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", MenuTheme.panel_texture_box("panel_dark_gold", 22, 16))
	margin.add_child(panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)

	_hub_header_lbl = Label.new()
	_hub_header_lbl.text = "ETERNAL RUIN • CHARACTER CODEX"
	_hub_header_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hub_header_lbl.add_theme_font_size_override("font_size", 21)
	_hub_header_lbl.add_theme_color_override("font_color", MenuTheme.TEXT_TITLE)
	v.add_child(_hub_header_lbl)

	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 8)
	v.add_child(tab_row)
	for td in [
		{"id": "character", "label": "STATUS & GEAR", "icon": "status"},
		{"id": "skills", "label": "SKILL TREE", "icon": "attack"},
		{"id": "quests", "label": "QUEST JOURNAL", "icon": "journal"},
		{"id": "forge", "label": "FORGE & UPGRADE", "icon": "sword"},
	]:
		var tid: String = String(td["id"])
		var b := Button.new()
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.text = String(td["label"])
		b.set_meta("tab_icon", String(td["icon"]))
		MenuTheme.style_button(b, MenuTheme.BG_CARD, MenuTheme.BORDER_SUBTLE, 14, 38, String(td["icon"]))
		b.pressed.connect(func():
			_active_tab = tid
			_refresh_hub()
		)
		tab_row.add_child(b)
		_hub_tabs[tid] = b

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)

	_hub_content = VBoxContainer.new()
	_hub_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hub_content.add_theme_constant_override("separation", 10)
	scroll.add_child(_hub_content)

	var close_btn := Button.new()
	close_btn.text = "CLOSE [K / ESC]"
	MenuTheme.style_primary_button(close_btn, 16, 42)
	close_btn.pressed.connect(close_all)
	v.add_child(close_btn)


func open_rpg_hub(tab_id: String = "character", world: WorldManager = null) -> void:
	ensure_built()
	if world != null:
		_world_ref = world
	if _dlg_overlay != null:
		_dlg_overlay.visible = false
	_active_tab = tab_id
	_refresh_hub()
	_hub_overlay.visible = true
	_set_paused(true)
	_set_mouse_captured(false)


func _refresh_hub() -> void:
	if _hub_content == null or _world_ref == null or _world_ref.player == null:
		return
	var p := _world_ref.player
	p.ensure_rpg_initialized()

	for k in _hub_tabs.keys():
		var tid := String(k)
		var btn: Button = _hub_tabs[tid] as Button
		var ic: String = String(btn.get_meta("tab_icon", ""))
		if tid == _active_tab:
			MenuTheme.style_button(btn, MenuTheme.BG_CARD_ACTIVE, MenuTheme.BORDER_GOLD, 14, 38, ic)
		else:
			MenuTheme.style_button(btn, MenuTheme.BG_CARD, MenuTheme.BORDER_SUBTLE, 14, 38, ic)

	var st := p.rpg_stats
	var eq := p.rpg_equipment
	_hub_header_lbl.text = "Lv.%d %s  •  EXP %d/%d  •  Gold: %dG  •  Essence: %d  •  SP: %d  •  Attr Pts: %d" % [
		st.level, p.hero_id, st.current_exp, st.get_exp_to_next_level(), eq.gold, eq.monster_essence, st.skill_points, st.attribute_points
	]

	for ch in _hub_content.get_children():
		ch.queue_free()

	match _active_tab:
		"character":
			_populate_character_tab(p)
		"skills":
			_populate_skills_tab(p)
		"quests":
			_populate_quests_tab()
		"forge":
			_populate_forge_tab(p)


func _populate_character_tab(p: PlayerController) -> void:
	var st := p.rpg_stats
	var eq := p.rpg_equipment

	var stat_lbl := Label.new()
	stat_lbl.text = "STATS  —  HP: %.0f/%.0f  |  Stamina: %.0f  |  Attack: %.1f  |  Defense: %.1f  |  Crit: %d%%\nWeapon: %s [%s]   •   Armor: %s" % [
		p.hp, st.max_hp, st.max_stamina, st.attack, st.defense, roundi(st.crit_chance * 100.0),
		eq.get_weapon_display_name(eq.equipped_weapon_id),
		eq.get_weapon_scaling_label(eq.equipped_weapon_id),
		eq.get_armor_display_name(eq.equipped_armor_id)
	]
	stat_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stat_lbl.add_theme_font_size_override("font_size", 15)
	stat_lbl.add_theme_color_override("font_color", MenuTheme.TEXT_MAIN)
	_hub_content.add_child(stat_lbl)

	var attr_head := Label.new()
	attr_head.text = "SOULSLIKE ATTRIBUTES (Available Points: %d):" % st.attribute_points
	attr_head.add_theme_font_size_override("font_size", 16)
	attr_head.add_theme_color_override("font_color", MenuTheme.TEXT_TITLE)
	_hub_content.add_child(attr_head)

	var attr_grid := GridContainer.new()
	attr_grid.columns = 5
	attr_grid.add_theme_constant_override("h_separation", 6)
	attr_grid.add_theme_constant_override("v_separation", 6)
	_hub_content.add_child(attr_grid)

	var attr_specs: Array[Array] = [
		["vigor", "VIG", "HP/DEF"],
		["endurance", "END", "Stamina"],
		["strength", "STR", "Heavy ATK"],
		["dexterity", "DEX", "Blade/Crit"],
		["arcane", "ARC", "Skill/Loot"],
	]
	for aspec in attr_specs:
		var aid: String = String(aspec[0])
		var short_n: String = String(aspec[1])
		var hint: String = String(aspec[2])
		var cur_v := st.get_attribute(aid)
		var ab := Button.new()
		ab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ab.text = "%s: %d\n(%s)%s" % [short_n, cur_v, hint, " [+]" if st.attribute_points > 0 else ""]
		ab.disabled = (st.attribute_points <= 0 or cur_v >= RPGStats.ATTR_MAX)
		MenuTheme.style_button(ab, MenuTheme.BG_CARD_ACTIVE if st.attribute_points > 0 else MenuTheme.BG_CARD, MenuTheme.BORDER_GOLD if st.attribute_points > 0 else MenuTheme.BORDER_SUBTLE, 12, 48)
		var acap := aid
		ab.pressed.connect(func():
			p.allocate_rpg_attribute(acap)
			_refresh_hub()
		)
		attr_grid.add_child(ab)

	var w_head := Label.new()
	w_head.text = "OWNED WEAPONS (Tap to Equip):"
	w_head.add_theme_font_size_override("font_size", 16)
	w_head.add_theme_color_override("font_color", MenuTheme.TEXT_TITLE)
	_hub_content.add_child(w_head)

	if eq.owned_weapons.is_empty():
		var none_lbl := Label.new()
		none_lbl.text = "No weapons owned — forge or loot a weapon to equip."
		none_lbl.add_theme_color_override("font_color", MenuTheme.TEXT_MUTED)
		_hub_content.add_child(none_lbl)
	else:
		var wg := GridContainer.new()
		wg.columns = 2
		wg.add_theme_constant_override("h_separation", 8)
		wg.add_theme_constant_override("v_separation", 8)
		_hub_content.add_child(wg)
		for wid in eq.owned_weapons:
			var is_eq := (wid == eq.equipped_weapon_id)
			var b := Button.new()
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.text = "%s%s  (ATK %.0f | %s)" % ["★ " if is_eq else "", eq.get_weapon_display_name(wid), eq.get_weapon_attack(wid), eq.get_weapon_scaling_label(wid)]
			MenuTheme.style_button(b, MenuTheme.BG_CARD_ACTIVE if is_eq else MenuTheme.BG_CARD, MenuTheme.BORDER_GOLD if is_eq else MenuTheme.BORDER_SUBTLE, 13, 44)
			var wcap := wid
			b.pressed.connect(func():
				p.equip_rpg_weapon(wcap)
				_refresh_hub()
			)
			wg.add_child(b)

	var a_head := Label.new()
	a_head.text = "OWNED ARMOR (Tap to Equip):"
	a_head.add_theme_font_size_override("font_size", 16)
	a_head.add_theme_color_override("font_color", MenuTheme.TEXT_TITLE)
	_hub_content.add_child(a_head)

	var ag := GridContainer.new()
	ag.columns = 2
	ag.add_theme_constant_override("h_separation", 8)
	ag.add_theme_constant_override("v_separation", 8)
	_hub_content.add_child(ag)
	for aid in eq.owned_armors:
		var is_eq := (aid == eq.equipped_armor_id)
		var b := Button.new()
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.text = "%s%s  (DEF +%.0f, HP +%.0f)" % ["★ " if is_eq else "", eq.get_armor_display_name(aid), eq.get_armor_defense(aid), eq.get_armor_hp(aid)]
		MenuTheme.style_button(b, MenuTheme.BG_CARD_ACTIVE if is_eq else MenuTheme.BG_CARD, MenuTheme.BORDER_GOLD if is_eq else MenuTheme.BORDER_SUBTLE, 14, 42)
		var acap := aid
		b.pressed.connect(func():
			p.equip_rpg_armor(acap)
			_refresh_hub()
		)
		ag.add_child(b)


func _populate_skills_tab(p: PlayerController) -> void:
	var st := p.rpg_stats
	var sk := p.rpg_skill_tree

	var sp_lbl := Label.new()
	sp_lbl.text = "Available Skill Points: %d  (Earn +1 Skill Point every Level Up!)" % st.skill_points
	sp_lbl.add_theme_font_size_override("font_size", 16)
	sp_lbl.add_theme_color_override("font_color", MenuTheme.TEXT_TITLE)
	_hub_content.add_child(sp_lbl)

	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	_hub_content.add_child(grid)

	for sid in RPGSkillTree.SKILL_ORDER:
		var cfg: Dictionary = RPGSkillTree.SKILL_CATALOG[sid] as Dictionary
		var rk := sk.get_rank(sid)
		var mx := int(cfg["max_rank"])
		var can_up := sk.can_upgrade(sid, st.skill_points)
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", MenuTheme.panel_box(
			MenuTheme.BG_CARD_ACTIVE if rk > 0 else MenuTheme.BG_CARD,
			(cfg["accent"] as Color) if (rk > 0 or can_up) else MenuTheme.BORDER_SUBTLE,
			10, 10, 8
		))
		grid.add_child(card)

		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 6)
		card.add_child(cv)

		var nm := Label.new()
		nm.text = "[%s] %s (%d/%d)" % [String(cfg["branch"]), String(cfg["name"]), rk, mx]
		nm.add_theme_font_size_override("font_size", 14)
		nm.add_theme_color_override("font_color", cfg["accent"] as Color)
		cv.add_child(nm)

		var ds := Label.new()
		ds.text = String(cfg["desc"])
		ds.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ds.add_theme_font_size_override("font_size", 12)
		ds.add_theme_color_override("font_color", MenuTheme.TEXT_MAIN)
		cv.add_child(ds)

		var ub := Button.new()
		ub.text = "MAXED" if rk >= mx else ("UPGRADE (1 SP)" if can_up else "LOCKED")
		ub.disabled = not can_up
		MenuTheme.style_button(ub, MenuTheme.ACCENT_GREEN if can_up else MenuTheme.BG_CARD, MenuTheme.BORDER_GOLD if can_up else MenuTheme.BORDER_SUBTLE, 13, 34)
		var sid_cap := sid
		ub.pressed.connect(func():
			if sk.upgrade_skill(sid_cap, st, p.rpg_equipment):
				p._sync_rpg_totals(true)
				_play_sfx("upgrade", -3.0, 0.05)
				_refresh_hub()
		)
		cv.add_child(ub)


func _populate_quests_tab() -> void:
	if _world_ref == null or _world_ref.quest_system == null:
		return
	var qs := _world_ref.quest_system
	for q in qs.get_all_quest_entries():
		var st_i: int = int(q["state"])
		var tag := "ACTIVE"
		var border := MenuTheme.BORDER_SUBTLE
		if st_i == RPGQuestSystem.QuestState.COMPLETED:
			tag = "COMPLETED"
			border = Color(0.32, 0.78, 0.44, 0.85)
		elif st_i == RPGQuestSystem.QuestState.READY_TURNIN:
			tag = "TURN IN AT SANCTUARY"
			border = MenuTheme.BORDER_GOLD
		elif st_i == RPGQuestSystem.QuestState.AVAILABLE:
			tag = "AVAILABLE (Scout Lyra)"

		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", MenuTheme.panel_box(MenuTheme.BG_CARD, border, 10, 12, 8))
		_hub_content.add_child(card)

		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 4)
		card.add_child(cv)

		var t := Label.new()
		t.text = "[%s] %s  —  %s (%d/%d)" % [String(q["chapter"]), String(q["title"]), tag, int(q["progress"]), int(q["goal"])]
		t.add_theme_font_size_override("font_size", 15)
		t.add_theme_color_override("font_color", MenuTheme.TEXT_TITLE if bool(q["is_main"]) else Color(0.60, 0.92, 0.82))
		cv.add_child(t)

		var d := Label.new()
		d.text = "%s\nReward: %s" % [String(q["desc"]), String(q["reward_text"])]
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.add_theme_font_size_override("font_size", 13)
		d.add_theme_color_override("font_color", MenuTheme.TEXT_MUTED)
		cv.add_child(d)


func _populate_forge_tab(p: PlayerController) -> void:
	var eq := p.rpg_equipment

	# Quick Upgrade Equipped Weapon & Armor + Potion Buy
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 10)
	_hub_content.add_child(top_row)

	var up_w := Button.new()
	up_w.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var w_lvl := eq.get_weapon_upgrade_level(eq.equipped_weapon_id)
	var w_cost := eq.get_upgrade_cost(w_lvl)
	up_w.text = "UPGRADE WEAPON (%s)\nCost: %dG%s" % [
		eq.get_weapon_display_name(eq.equipped_weapon_id),
		int(w_cost["gold"]),
		(", %d Ess" % int(w_cost["essence"])) if int(w_cost["essence"]) > 0 else ""
	]
	up_w.disabled = (eq.equipped_weapon_id == "" or w_lvl >= RPGEquipment.MAX_UPGRADE_LEVEL)
	MenuTheme.style_primary_button(up_w, 13, 54)
	up_w.pressed.connect(func():
		var res := eq.upgrade_weapon(eq.equipped_weapon_id)
		if bool(res.get("ok", false)):
			p._sync_rpg_totals(false)
			p._refresh_equipped_weapon_visual()
			p._emit_all_state()
			_play_sfx("upgrade", -2.5, 0.05)
			if _world_ref != null:
				_world_ref.notify_equipment_upgraded()
				_world_ref.toast_message.emit(String(res["msg"]))
		else:
			if _world_ref != null:
				_world_ref.toast_message.emit(String(res.get("msg", "Cannot upgrade")))
		_refresh_hub()
	)
	top_row.add_child(up_w)

	var up_a := Button.new()
	up_a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var a_lvl := eq.get_armor_upgrade_level(eq.equipped_armor_id)
	var a_cost := eq.get_upgrade_cost(a_lvl)
	up_a.text = "UPGRADE ARMOR (%s)\nCost: %dG%s" % [
		eq.get_armor_display_name(eq.equipped_armor_id),
		int(a_cost["gold"]),
		(", %d Ess" % int(a_cost["essence"])) if int(a_cost["essence"]) > 0 else ""
	]
	up_a.disabled = (a_lvl >= RPGEquipment.MAX_UPGRADE_LEVEL)
	MenuTheme.style_primary_button(up_a, 13, 54)
	up_a.pressed.connect(func():
		var res := eq.upgrade_armor(eq.equipped_armor_id)
		if bool(res.get("ok", false)):
			p._sync_rpg_totals(true)
			p._emit_all_state()
			_play_sfx("upgrade", -2.5, 0.05)
			if _world_ref != null:
				_world_ref.notify_equipment_upgraded()
				_world_ref.toast_message.emit(String(res["msg"]))
		else:
			if _world_ref != null:
				_world_ref.toast_message.emit(String(res.get("msg", "Cannot upgrade")))
		_refresh_hub()
	)
	top_row.add_child(up_a)

	var pot_btn := Button.new()
	pot_btn.custom_minimum_size = Vector2(180, 54)
	pot_btn.text = "BUY FLASK (25G)\nOwned: %d" % eq.potions
	MenuTheme.style_button(pot_btn, Color(0.28, 0.12, 0.18, 0.94), Color(0.96, 0.36, 0.50, 0.90), 13, 54)
	pot_btn.pressed.connect(func():
		_buy_health_potion()
		_refresh_hub()
	)
	top_row.add_child(pot_btn)

	# Craftable Armor & Weapons Grid
	var craft_lbl := Label.new()
	craft_lbl.text = "FORGE NEW ARMOR & WEAPONS:"
	craft_lbl.add_theme_font_size_override("font_size", 15)
	craft_lbl.add_theme_color_override("font_color", MenuTheme.TEXT_TITLE)
	_hub_content.add_child(craft_lbl)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	_hub_content.add_child(grid)

	for aid in RPGEquipment.ARMOR_ORDER:
		if eq.has_armor(aid):
			continue
		var acfg: Dictionary = RPGEquipment.ARMOR_CATALOG[aid] as Dictionary
		var cb := Button.new()
		cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var a_ess := int(acfg.get("craft_essence", 0))
		cb.text = "FORGE ARMOR: %s (DEF+%.0f, HP+%.0f)\n%dG%s" % [
			String(acfg["name"]), float(acfg["defense"]), float(acfg["max_hp"]),
			int(acfg["craft_gold"]), (", %d Essence" % a_ess) if a_ess > 0 else ""
		]
		MenuTheme.style_button(cb, MenuTheme.BG_CARD, acfg["accent"] as Color, 12, 48)
		var aid_c := aid
		cb.pressed.connect(func():
			var res := eq.craft_armor(aid_c)
			if bool(res.get("ok", false)):
				p._sync_rpg_totals(true)
				p._refresh_character_armor_visual()
				p._emit_all_state()
				_play_sfx("upgrade", -2.5, 0.05)
				if _world_ref != null:
					_world_ref.toast_message.emit(String(res["msg"]))
			elif _world_ref != null:
				_world_ref.toast_message.emit(String(res.get("msg", "Insufficient Gold or Essence")))
			_refresh_hub()
		)
		grid.add_child(cb)

	for wid: String in ["axe_A", "hammer_A", "sword_B", "axe_B", "spear_A", "sword_D", "halberd"]:
		if eq.has_weapon(wid):
			continue
		var wcfg: Dictionary = RPGEquipment.WEAPON_CATALOG[wid] as Dictionary
		var cb := Button.new()
		cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var w_ess := int(wcfg.get("craft_essence", 0))
		cb.text = "FORGE WEAPON: %s (ATK %.0f)\n%dG%s" % [
			String(wcfg["name"]), float(wcfg["attack"]),
			int(wcfg["craft_gold"]), (", %d Essence" % w_ess) if w_ess > 0 else ""
		]
		MenuTheme.style_button(cb, MenuTheme.BG_CARD, wcfg["accent"] as Color, 12, 48)
		var wid_c: String = wid
		cb.pressed.connect(func():
			var res := eq.craft_weapon(wid_c)
			if bool(res.get("ok", false)):
				p.equip_rpg_weapon(wid_c)
				p._emit_all_state()
				_play_sfx("upgrade", -2.5, 0.05)
				if _world_ref != null:
					_world_ref.toast_message.emit(String(res["msg"]))
			elif _world_ref != null:
				_world_ref.toast_message.emit(String(res.get("msg", "Insufficient Gold or Essence")))
			_refresh_hub()
		)
		grid.add_child(cb)


func _buy_health_potion() -> void:
	if _world_ref == null or _world_ref.player == null:
		return
	var p := _world_ref.player
	p.ensure_rpg_initialized()
	if p.rpg_equipment.gold < 25:
		_world_ref.toast_message.emit("Need 25 Gold to buy a Health Potion!")
		return
	p.rpg_equipment.add_gold(-25)
	p.rpg_equipment.add_potions(1)
	p._emit_all_state()
	_play_sfx("pickup_chime", -3.0, 0.06)
	_world_ref.toast_message.emit("Purchased +1 Health Potion!")


func _play_sfx(sfx_name: String, vol_db: float = -2.5, pitch_var: float = 0.05) -> void:
	if not is_inside_tree():
		return
	var am := get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("play_sfx"):
		am.call("play_sfx", sfx_name, vol_db, pitch_var)
