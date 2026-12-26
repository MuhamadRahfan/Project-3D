class_name RPGUIPanels
extends CanvasLayer

signal modal_closed

const COL_BG_BACKDROP := Color(0.015, 0.018, 0.024, 0.88)
const COL_PANEL_DARK := Color(0.045, 0.049, 0.060, 0.97)
const COL_CARD_DARK := Color(0.070, 0.075, 0.090, 0.96)
const COL_CARD_ACTIVE := Color(0.145, 0.118, 0.072, 0.97)
const COL_GOLD_MUTE := Color(0.58, 0.48, 0.29, 0.88)
const COL_GOLD_BRIGHT := Color(0.86, 0.73, 0.46, 0.98)
const COL_GOLD_RULE := Color(0.56, 0.46, 0.28, 0.48)
const COL_TEXT_PARCHMENT := Color(0.93, 0.89, 0.80, 1.0)
const COL_TEXT_SUB := Color(0.68, 0.63, 0.54, 1.0)
const COL_ESSENCE := Color(0.58, 0.82, 0.98, 1.0)
const COL_AFFORD_NO := Color(0.86, 0.36, 0.34, 1.0)

var _world_ref: WorldManager = null

# Dialogue Modal
var _dlg_overlay: ColorRect = null
var _dlg_name: Label = null
var _dlg_role: Label = null
var _dlg_body: Label = null
var _dlg_choices: VBoxContainer = null

# RPG Hub Modal (Status & Gear / Skill Tree / Quest Journal / Forge & Upgrade)
var _hub_overlay: ColorRect = null
var _hub_margin: MarginContainer = null
var _hub_tabs: Dictionary = {}
var _hub_body_host: Control = null
var _hub_scroll: ScrollContainer = null
var _hub_content: VBoxContainer = null
var _hub_header_lbl: Label = null
var _hub_currency_lbl: Label = null
var _active_tab: String = "character"
var _built: bool = false

# Persistent lightweight 3D Character Preview Stage (Android 6 GB RAM friendly)
var _char_tab_split: HBoxContainer = null
var _char_left_col: VBoxContainer = null
var _char_right_scroll: ScrollContainer = null
var _char_right_content: VBoxContainer = null
var _preview_frame: PanelContainer = null
var _preview_container: SubViewportContainer = null
var _preview_vp: SubViewport = null
var _preview_root: Node3D = null
var _preview_turntable: Node3D = null
var _preview_hero_model: Node3D = null
var _preview_caption_lbl: Label = null
var _preview_loadout_box: VBoxContainer = null
var _preview_sig: String = ""
var _preview_yaw: float = -0.35
var _preview_dragging: bool = false
var _preview_last_x: float = 0.0
var _preview_time: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 6
	ensure_built()
	if get_viewport() != null and not get_viewport().size_changed.is_connected(_apply_responsive_margins):
		get_viewport().size_changed.connect(_apply_responsive_margins)


func ensure_built() -> void:
	if _built:
		return
	_built = true
	_build_dialogue_modal()
	_build_rpg_hub_modal()
	_apply_responsive_margins()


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
	_set_preview_rendering_active(false)
	_preview_dragging = false
	if was_open:
		_set_paused(false)
		_set_mouse_captured(true)
		modal_closed.emit()


func _process(delta: float) -> void:
	if _hub_overlay == null or not _hub_overlay.visible or _active_tab != "character":
		return
	if _preview_turntable == null:
		return
	_preview_time += delta
	if not _preview_dragging:
		_preview_turntable.rotation.y = _preview_yaw + sin(_preview_time * 0.65) * 0.14
	else:
		_preview_turntable.rotation.y = _preview_yaw


func _set_paused(p: bool) -> void:
	if is_inside_tree() and get_tree() != null:
		get_tree().paused = p


func _set_mouse_captured(captured: bool) -> void:
	if not (OS.has_feature("android") or OS.has_feature("ios") or OS.has_feature("mobile")) and DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED if captured else Input.MOUSE_MODE_VISIBLE)


func _apply_responsive_margins() -> void:
	if _hub_margin == null:
		return
	var pad_x := 28
	var pad_y := 16
	if is_inside_tree() and get_viewport() != null and DisplayServer.get_name() != "headless":
		var vp := get_viewport().get_visible_rect().size
		var win := Vector2(DisplayServer.window_get_size())
		var safe := DisplayServer.get_display_safe_area()
		if win.x > 10.0 and win.y > 10.0 and safe.size.x > 10 and safe.size.y > 10:
			var sx := vp.x / win.x
			var sy := vp.y / win.y
			var left_in := int(round(float(safe.position.x) * sx))
			var right_in := int(round(maxf(0.0, win.x - float(safe.end.x)) * sx))
			var top_in := int(round(float(safe.position.y) * sy))
			var bot_in := int(round(maxf(0.0, win.y - float(safe.end.y)) * sy))
			_hub_margin.add_theme_constant_override("margin_left", maxi(pad_x, left_in + 14))
			_hub_margin.add_theme_constant_override("margin_right", maxi(pad_x, right_in + 14))
			_hub_margin.add_theme_constant_override("margin_top", maxi(pad_y, top_in + 10))
			_hub_margin.add_theme_constant_override("margin_bottom", maxi(pad_y, bot_in + 10))
			return
	_hub_margin.add_theme_constant_override("margin_left", pad_x)
	_hub_margin.add_theme_constant_override("margin_right", pad_x)
	_hub_margin.add_theme_constant_override("margin_top", pad_y)
	_hub_margin.add_theme_constant_override("margin_bottom", pad_y)


# ---------------------------------------------------------------------------
# Dialogue Modal (preserved intact with dark-fantasy polish)
# ---------------------------------------------------------------------------

func _build_dialogue_modal() -> void:
	_dlg_overlay = ColorRect.new()
	_dlg_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dlg_overlay.color = Color(0.015, 0.02, 0.026, 0.80)
	_dlg_overlay.visible = false
	add_child(_dlg_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dlg_overlay.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(680, 410)
	panel.add_theme_stylebox_override("panel", _dark_panel_style(COL_PANEL_DARK, COL_GOLD_MUTE, 8, 26, 20))
	center.add_child(panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	v.add_child(hdr)
	var dlg_icon := MenuTheme.make_icon_rect("dialogue", Vector2(24, 24), COL_GOLD_BRIGHT)
	if dlg_icon != null:
		hdr.add_child(dlg_icon)

	_dlg_name = Label.new()
	_dlg_name.text = "Elder Rowan"
	_dlg_name.add_theme_font_size_override("font_size", 24)
	_dlg_name.add_theme_color_override("font_color", COL_GOLD_BRIGHT)
	hdr.add_child(_dlg_name)

	_dlg_role = Label.new()
	_dlg_role.text = "Sanctuary Elder"
	_dlg_role.add_theme_font_size_override("font_size", 13)
	_dlg_role.add_theme_color_override("font_color", COL_TEXT_SUB)
	v.add_child(_dlg_role)

	v.add_child(_make_gold_divider())

	_dlg_body = Label.new()
	_dlg_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dlg_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_dlg_body.add_theme_font_size_override("font_size", 16)
	_dlg_body.add_theme_color_override("font_color", COL_TEXT_PARCHMENT)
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
	_set_preview_rendering_active(false)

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
	btn.focus_mode = Control.FOCUS_NONE
	if primary:
		MenuTheme.style_primary_button(btn, 15, 46)
	else:
		MenuTheme.style_button(btn, COL_CARD_DARK, COL_GOLD_MUTE, 14, 44)
	btn.pressed.connect(action)
	_dlg_choices.add_child(btn)


# ---------------------------------------------------------------------------
# Medieval Dark-Fantasy RPG Hub Shell
# ---------------------------------------------------------------------------

func _build_rpg_hub_modal() -> void:
	_hub_overlay = ColorRect.new()
	_hub_overlay.name = "RPGHubOverlay"
	_hub_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hub_overlay.color = COL_BG_BACKDROP
	_hub_overlay.visible = false
	add_child(_hub_overlay)

	_hub_margin = MarginContainer.new()
	_hub_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hub_overlay.add_child(_hub_margin)

	var panel := PanelContainer.new()
	panel.name = "RPGHubFrame"
	panel.add_theme_stylebox_override("panel", _dark_panel_style(COL_PANEL_DARK, COL_GOLD_MUTE, 8, 18, 14))
	_hub_margin.add_child(panel)

	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)

	# Top Header Bar: Title + Live Currencies + Touch-friendly Close Button
	var hdr_row := HBoxContainer.new()
	hdr_row.add_theme_constant_override("separation", 12)
	hdr_row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(hdr_row)

	var title_col := VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_col.add_theme_constant_override("separation", 2)
	hdr_row.add_child(title_col)

	_hub_header_lbl = Label.new()
	_hub_header_lbl.text = "ETERNAL RUIN • CHARACTER CODEX"
	_hub_header_lbl.add_theme_font_size_override("font_size", 19)
	_hub_header_lbl.add_theme_color_override("font_color", COL_GOLD_BRIGHT)
	title_col.add_child(_hub_header_lbl)

	_hub_currency_lbl = Label.new()
	_hub_currency_lbl.text = "Gold: 0G   •   Essence: 0   •   Flasks: 0   •   SP: 0   •   Attr Pts: 0"
	_hub_currency_lbl.add_theme_font_size_override("font_size", 13)
	_hub_currency_lbl.add_theme_color_override("font_color", COL_TEXT_PARCHMENT)
	title_col.add_child(_hub_currency_lbl)

	var close_btn := Button.new()
	close_btn.custom_minimum_size = Vector2(124, 44)
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.text = "CLOSE"
	MenuTheme.style_button(close_btn, Color(0.18, 0.08, 0.09, 0.96), Color(0.76, 0.34, 0.32, 0.92), 14, 44, "exit")
	close_btn.pressed.connect(close_all)
	hdr_row.add_child(close_btn)

	v.add_child(_make_gold_divider())

	# 4 Main Navigation Tabs (Status & Gear, Skill Tree, Quest Journal, Forge & Upgrade)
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
		b.focus_mode = Control.FOCUS_NONE
		b.text = String(td["label"])
		b.set_meta("tab_icon", String(td["icon"]))
		MenuTheme.style_button(b, COL_CARD_DARK, COL_GOLD_MUTE, 14, 46, String(td["icon"]))
		b.pressed.connect(func():
			_active_tab = tid
			_refresh_hub()
		)
		tab_row.add_child(b)
		_hub_tabs[tid] = b

	# Body Host switches cleanly between 2-column Status & Gear (with persistent 3D preview) and full-width Scroll Tabs
	_hub_body_host = Control.new()
	_hub_body_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hub_body_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_hub_body_host)

	# 1) Status & Gear 2-Column Split (Left: 3D Character Preview + Equipped Summary | Right: Scrollable Stats & Gear Cards)
	_char_tab_split = HBoxContainer.new()
	_char_tab_split.name = "StatusGearSplit"
	_char_tab_split.set_anchors_preset(Control.PRESET_FULL_RECT)
	_char_tab_split.add_theme_constant_override("separation", 14)
	_hub_body_host.add_child(_char_tab_split)

	_char_left_col = VBoxContainer.new()
	_char_left_col.custom_minimum_size = Vector2(286, 0)
	_char_left_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_char_left_col.add_theme_constant_override("separation", 8)
	_char_tab_split.add_child(_char_left_col)

	_build_character_preview_stage()

	_char_right_scroll = ScrollContainer.new()
	_char_right_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_char_right_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_char_right_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_char_tab_split.add_child(_char_right_scroll)

	_char_right_content = VBoxContainer.new()
	_char_right_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_char_right_content.add_theme_constant_override("separation", 12)
	_char_right_scroll.add_child(_char_right_content)

	# 2) Full-Width Scroll Container for Skills, Quests, and Forge tabs
	_hub_scroll = ScrollContainer.new()
	_hub_scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hub_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_hub_scroll.visible = false
	_hub_body_host.add_child(_hub_scroll)

	_hub_content = VBoxContainer.new()
	_hub_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hub_content.add_theme_constant_override("separation", 12)
	_hub_scroll.add_child(_hub_content)


func _build_character_preview_stage() -> void:
	_preview_frame = PanelContainer.new()
	_preview_frame.name = "CharacterPreviewFrame"
	_preview_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_preview_frame.add_theme_stylebox_override("panel", _dark_panel_style(Color(0.032, 0.036, 0.046, 0.98), COL_GOLD_MUTE, 6, 4, 4))
	_char_left_col.add_child(_preview_frame)

	var stage_overlay := Control.new()
	stage_overlay.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage_overlay.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage_overlay.clip_contents = true
	_preview_frame.add_child(stage_overlay)

	_preview_container = SubViewportContainer.new()
	_preview_container.name = "HeroPreviewViewportContainer"
	_preview_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	_preview_container.stretch = true
	_preview_container.gui_input.connect(_on_preview_gui_input)
	stage_overlay.add_child(_preview_container)

	_preview_vp = SubViewport.new()
	_preview_vp.name = "HeroPreviewViewport"
	_preview_vp.own_world_3d = true
	_preview_vp.transparent_bg = false
	_preview_vp.msaa_3d = Viewport.MSAA_DISABLED
	_preview_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_preview_vp.size = Vector2i(280, 320)
	_preview_container.add_child(_preview_vp)

	_preview_root = Node3D.new()
	_preview_root.name = "HeroPreviewScene"
	_preview_vp.add_child(_preview_root)

	# Lightweight dark-fantasy studio environment (shadowless for fast 6 GB RAM Android performance)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.045, 0.050, 0.064, 1.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.42, 0.44, 0.50, 1.0)
	env.ambient_light_energy = 0.72
	var we := WorldEnvironment.new()
	we.environment = env
	_preview_root.add_child(we)

	var cam := Camera3D.new()
	cam.fov = 34.0
	cam.near = 0.1
	cam.far = 25.0
	cam.transform = Transform3D(Basis.IDENTITY, Vector3(0.0, 1.24, 3.35)).looking_at(Vector3(0.0, 0.96, 0.0), Vector3.UP)
	_preview_root.add_child(cam)

	var key_light := DirectionalLight3D.new()
	key_light.light_color = Color(1.0, 0.91, 0.76)
	key_light.light_energy = 1.45
	key_light.shadow_enabled = false
	key_light.rotation_degrees = Vector3(-28.0, 34.0, 0.0)
	_preview_root.add_child(key_light)

	var rim_light := OmniLight3D.new()
	rim_light.light_color = Color(0.58, 0.72, 0.95)
	rim_light.light_energy = 1.10
	rim_light.omni_range = 8.0
	rim_light.shadow_enabled = false
	rim_light.position = Vector3(-1.8, 2.0, -1.6)
	_preview_root.add_child(rim_light)

	_preview_turntable = Node3D.new()
	_preview_turntable.name = "HeroTurntable"
	_preview_turntable.rotation.y = _preview_yaw
	_preview_root.add_child(_preview_turntable)

	# Dark carved stone pedestal disc
	var ped := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.62
	cyl.bottom_radius = 0.70
	cyl.height = 0.12
	cyl.radial_segments = 24
	ped.mesh = cyl
	ped.position = Vector3(0.0, -0.06, 0.0)
	var ped_mat := StandardMaterial3D.new()
	ped_mat.albedo_color = Color(0.11, 0.11, 0.13)
	ped_mat.roughness = 0.85
	ped_mat.metallic = 0.15
	ped.material_override = ped_mat
	_preview_turntable.add_child(ped)

	# Bottom caption bar inside preview frame
	var cap_bar := PanelContainer.new()
	cap_bar.anchor_left = 0.0
	cap_bar.anchor_right = 1.0
	cap_bar.anchor_top = 1.0
	cap_bar.anchor_bottom = 1.0
	cap_bar.offset_top = -44.0
	cap_bar.offset_bottom = 0.0
	cap_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cap_sb := StyleBoxFlat.new()
	cap_sb.bg_color = Color(0.025, 0.028, 0.036, 0.82)
	cap_sb.border_color = COL_GOLD_RULE
	cap_sb.border_width_top = 1
	cap_sb.content_margin_left = 8
	cap_sb.content_margin_right = 8
	cap_sb.content_margin_top = 4
	cap_sb.content_margin_bottom = 4
	cap_bar.add_theme_stylebox_override("panel", cap_sb)
	stage_overlay.add_child(cap_bar)

	_preview_caption_lbl = Label.new()
	_preview_caption_lbl.text = "Assassin • Lv.1\nDrag to rotate"
	_preview_caption_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_preview_caption_lbl.add_theme_font_size_override("font_size", 12)
	_preview_caption_lbl.add_theme_color_override("font_color", COL_GOLD_BRIGHT)
	_preview_caption_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cap_bar.add_child(_preview_caption_lbl)

	# Equipped Loadout Summary beneath 3D Preview
	_preview_loadout_box = VBoxContainer.new()
	_preview_loadout_box.add_theme_constant_override("separation", 6)
	_char_left_col.add_child(_preview_loadout_box)


func _on_preview_gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		_preview_dragging = st.pressed
		_preview_last_x = st.position.x
	elif event is InputEventScreenDrag and _preview_dragging:
		var sd := event as InputEventScreenDrag
		_preview_yaw += (sd.position.x - _preview_last_x) * 0.014
		_preview_last_x = sd.position.x
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_preview_dragging = mb.pressed
			_preview_last_x = mb.position.x
	elif event is InputEventMouseMotion and _preview_dragging:
		var mm := event as InputEventMouseMotion
		_preview_yaw += mm.relative.x * 0.012


func _set_preview_rendering_active(active: bool) -> void:
	if _preview_vp == null:
		return
	if active and DisplayServer.get_name() != "headless":
		_preview_vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	else:
		_preview_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED


func _sync_character_preview(p: PlayerController) -> void:
	if _preview_turntable == null or p == null or p.rpg_equipment == null:
		return
	var eq := p.rpg_equipment
	var st := p.rpg_stats
	if _preview_caption_lbl != null:
		_preview_caption_lbl.text = "%s  •  Level %d\nDrag preview to rotate" % [p.hero_id, st.level]

	var sig := "%s|%s|%s|%d" % [p.hero_id, eq.equipped_armor_id, eq.equipped_weapon_id, eq.get_weapon_upgrade_level(eq.equipped_weapon_id)]
	if sig == _preview_sig and _preview_hero_model != null:
		return
	_preview_sig = sig

	if _preview_hero_model != null:
		_preview_hero_model.queue_free()
		_preview_hero_model = null

	var model_path := "res://assets/characters/ubc/Superhero_Male_FullBody.gltf"
	var anim_path := "res://assets/anim_generated/UBC_Male.res"
	var model_scale := 1.0
	var gc := get_node_or_null("/root/GameConfig") if is_inside_tree() else null
	if gc != null:
		var heroes: Dictionary = gc.HEROES as Dictionary
		var fallback_cfg: Dictionary = heroes.get("Assassin", heroes["Knight"]) as Dictionary
		var hcfg: Dictionary = heroes.get(p.hero_id, fallback_cfg) as Dictionary
		model_path = String(hcfg.get("model_path", model_path))
		anim_path = String(hcfg.get("anim_path", anim_path))
		model_scale = float(hcfg.get("model_scale", 1.0))

	if not ResourceLoader.exists(model_path):
		return
	var packed := load(model_path) as PackedScene
	if packed == null:
		return
	_preview_hero_model = packed.instantiate() as Node3D
	_preview_hero_model.scale = Vector3.ONE * (1.02 * model_scale)
	_preview_turntable.add_child(_preview_hero_model)

	const _CVH := preload("res://systems/character_visual_helper.gd")
	const _WVH := preload("res://systems/weapon_visual_helper.gd")
	var skel := _find_skeleton(_preview_hero_model)
	if skel != null:
		if model_path.contains("/ubc/"):
			_CVH.apply_medieval_ubc_appearance(_preview_hero_model, skel, p.hero_id, eq.equipped_armor_id)
		if anim_path != "" and ResourceLoader.exists(anim_path):
			var ap := AnimationPlayer.new()
			ap.name = "PreviewAnimPlayer"
			_preview_hero_model.add_child(ap)
			ap.root_node = NodePath("..")
			var lib := load(anim_path) as AnimationLibrary
			if lib != null:
				ap.add_animation_library("", lib.duplicate(false))
				_CVH.apply_loop_modes(ap)
				var idle_name := "Idle_Loop" if ap.has_animation("Idle_Loop") else ("Idle_A" if ap.has_animation("Idle_A") else "")
				if idle_name != "":
					ap.play(idle_name)
		# Mount currently equipped weapon
		var wid := eq.equipped_weapon_id
		if wid != "" and RPGEquipment.WEAPON_CATALOG.has(wid):
			var wcfg: Dictionary = RPGEquipment.WEAPON_CATALOG[wid] as Dictionary
			var wpath := String(wcfg.get("model_path", ""))
			if wpath != "" and ResourceLoader.exists(wpath):
				var hand := _CVH.create_hand_attachment(skel, true)
				var wnode := _WVH.build_weapon_node(wpath, wid, eq.get_weapon_upgrade_level(wid), false, false)
				if hand != null and wnode != null:
					hand.add_child(wnode)
		# Mount off-hand shield if applicable for armor tier
		if eq.equipped_armor_id in ["ironbark_mail", "knight_plate", "dark_knight", "grove_aegis"]:
			var sh_attach := _CVH.create_shield_attachment(skel)
			var sh_node := _WVH.build_shield_node(eq.equipped_armor_id)
			if sh_attach != null and sh_node != null:
				sh_attach.add_child(sh_node)


func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for c in node.get_children():
		var found := _find_skeleton(c)
		if found != null:
			return found
	return null


func open_rpg_hub(tab_id: String = "character", world: WorldManager = null) -> void:
	ensure_built()
	if world != null:
		_world_ref = world
	if _dlg_overlay != null:
		_dlg_overlay.visible = false
	_active_tab = tab_id
	_apply_responsive_margins()
	_refresh_hub()
	_hub_overlay.visible = true
	_set_preview_rendering_active(_active_tab == "character")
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
			MenuTheme.style_button(btn, COL_CARD_ACTIVE, COL_GOLD_BRIGHT, 14, 46, ic)
		else:
			MenuTheme.style_button(btn, COL_CARD_DARK, COL_GOLD_MUTE, 14, 46, ic)

	var st := p.rpg_stats
	var eq := p.rpg_equipment
	_hub_header_lbl.text = "ETERNAL RUIN  •  Lv.%d %s  (EXP %d / %d)" % [
		st.level, p.hero_id, st.current_exp, st.get_exp_to_next_level()
	]
	if _hub_currency_lbl != null:
		_hub_currency_lbl.text = "Gold: %dG   •   Essence: %d   •   Flasks: %d   •   Skill Pts: %d   •   Attr Pts: %d" % [
			eq.gold, eq.monster_essence, eq.potions, st.skill_points, st.attribute_points
		]

	var is_char := (_active_tab == "character")
	if _char_tab_split != null:
		_char_tab_split.visible = is_char
	if _hub_scroll != null:
		_hub_scroll.visible = not is_char
	_set_preview_rendering_active(is_char and _hub_overlay != null and _hub_overlay.visible)

	if is_char:
		for ch in _char_right_content.get_children():
			ch.queue_free()
		_populate_character_tab(p)
	else:
		for ch in _hub_content.get_children():
			ch.queue_free()
		match _active_tab:
			"skills":
				_populate_skills_tab(p)
			"quests":
				_populate_quests_tab()
			"forge":
				_populate_forge_tab(p)


# ---------------------------------------------------------------------------
# Tab 1: STATUS & GEAR (3D Character Preview + Stat Tiles + Gear Cards)
# ---------------------------------------------------------------------------

func _populate_character_tab(p: PlayerController) -> void:
	var st := p.rpg_stats
	var eq := p.rpg_equipment

	_sync_character_preview(p)

	# Left column equipped summary beneath 3D preview
	if _preview_loadout_box != null:
		for ch in _preview_loadout_box.get_children():
			ch.queue_free()
		var w_wid := eq.equipped_weapon_id
		var w_rarity := _weapon_rarity(w_wid)
		var w_stat := "ATK %.0f  •  %s" % [eq.get_weapon_attack(w_wid), eq.get_weapon_scaling_label(w_wid)] if w_wid != "" else "Unarmed"
		_preview_loadout_box.add_child(_make_equipped_mini_slot(
			"ACTIVE WEAPON",
			eq.get_weapon_display_name(w_wid),
			w_stat,
			_load_weapon_icon(w_wid),
			_rarity_color(w_rarity)
		))
		var a_aid := eq.equipped_armor_id
		var a_rarity := _armor_rarity(a_aid)
		var a_stat := "DEF +%.0f  •  HP +%.0f" % [eq.get_armor_defense(a_aid), eq.get_armor_hp(a_aid)]
		_preview_loadout_box.add_child(_make_equipped_mini_slot(
			"ACTIVE ARMOR",
			eq.get_armor_display_name(a_aid),
			a_stat,
			_load_armor_icon(a_aid),
			_rarity_color(a_rarity)
		))

	# Right column: Section 1 — Combat Statistics Grid
	_char_right_content.add_child(_make_section_header("COMBAT STATUS"))
	var stat_grid := GridContainer.new()
	stat_grid.columns = 3
	stat_grid.add_theme_constant_override("h_separation", 8)
	stat_grid.add_theme_constant_override("v_separation", 8)
	_char_right_content.add_child(stat_grid)

	stat_grid.add_child(_make_stat_tile("HEALTH", "%.0f / %.0f" % [p.hp, st.max_hp], Color(0.88, 0.34, 0.32)))
	stat_grid.add_child(_make_stat_tile("STAMINA", "%.0f" % st.max_stamina, Color(0.46, 0.74, 0.94)))
	stat_grid.add_child(_make_stat_tile("ATTACK", "%.1f" % st.attack, COL_GOLD_BRIGHT))
	stat_grid.add_child(_make_stat_tile("DEFENSE", "%.1f" % st.defense, Color(0.76, 0.84, 0.92)))
	stat_grid.add_child(_make_stat_tile("CRIT CHANCE", "%d%%" % roundi(st.crit_chance * 100.0), Color(0.96, 0.76, 0.38)))
	stat_grid.add_child(_make_stat_tile("WEAPON SCALING", eq.get_weapon_scaling_label(eq.equipped_weapon_id), COL_TEXT_PARCHMENT))

	# Section 2 — Soulslike Attributes
	_char_right_content.add_child(_make_section_header("ATTRIBUTES  •  AVAILABLE POINTS: %d" % st.attribute_points))
	var attr_grid := GridContainer.new()
	attr_grid.columns = 5
	attr_grid.add_theme_constant_override("h_separation", 8)
	attr_grid.add_theme_constant_override("v_separation", 8)
	_char_right_content.add_child(attr_grid)

	var attr_specs: Array[Array] = [
		["vigor", "VIG", "HP / DEF"],
		["endurance", "END", "Stamina"],
		["strength", "STR", "Heavy ATK"],
		["dexterity", "DEX", "Blade / Crit"],
		["arcane", "ARC", "Skill / Loot"],
	]
	for aspec in attr_specs:
		var aid: String = String(aspec[0])
		var short_n: String = String(aspec[1])
		var hint: String = String(aspec[2])
		var cur_v := st.get_attribute(aid)
		var can_add := (st.attribute_points > 0 and cur_v < RPGStats.ATTR_MAX)

		var acard := PanelContainer.new()
		acard.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		acard.add_theme_stylebox_override("panel", _dark_panel_style(COL_CARD_DARK, COL_GOLD_BRIGHT if can_add else COL_GOLD_MUTE, 6, 8, 8))
		attr_grid.add_child(acard)

		var av := VBoxContainer.new()
		av.alignment = BoxContainer.ALIGNMENT_CENTER
		av.add_theme_constant_override("separation", 3)
		acard.add_child(av)

		var lbl_k := Label.new()
		lbl_k.text = short_n
		lbl_k.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl_k.add_theme_font_size_override("font_size", 12)
		lbl_k.add_theme_color_override("font_color", COL_GOLD_BRIGHT)
		av.add_child(lbl_k)

		var lbl_v := Label.new()
		lbl_v.text = str(cur_v)
		lbl_v.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl_v.add_theme_font_size_override("font_size", 20)
		lbl_v.add_theme_color_override("font_color", COL_TEXT_PARCHMENT)
		av.add_child(lbl_v)

		var lbl_h := Label.new()
		lbl_h.text = hint
		lbl_h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl_h.add_theme_font_size_override("font_size", 11)
		lbl_h.add_theme_color_override("font_color", COL_TEXT_SUB)
		av.add_child(lbl_h)

		var ab := Button.new()
		ab.focus_mode = Control.FOCUS_NONE
		ab.text = "+1" if can_add else ("MAX" if cur_v >= RPGStats.ATTR_MAX else "—")
		ab.disabled = not can_add
		MenuTheme.style_button(ab, COL_CARD_ACTIVE if can_add else Color(0.05, 0.055, 0.065, 0.8), COL_GOLD_BRIGHT if can_add else COL_GOLD_RULE, 13, 38)
		var acap := aid
		ab.pressed.connect(func():
			p.allocate_rpg_attribute(acap)
			_refresh_hub()
		)
		av.add_child(ab)

	# Section 3 — Owned Weapons Cards
	_char_right_content.add_child(_make_section_header("OWNED WEAPONS  (%d)" % eq.owned_weapons.size()))
	if eq.owned_weapons.is_empty():
		var none_lbl := Label.new()
		none_lbl.text = "No weapons owned — visit Forge & Upgrade to craft a weapon."
		none_lbl.add_theme_font_size_override("font_size", 14)
		none_lbl.add_theme_color_override("font_color", COL_TEXT_SUB)
		_char_right_content.add_child(none_lbl)
	else:
		var wg := GridContainer.new()
		wg.columns = 2
		wg.add_theme_constant_override("h_separation", 10)
		wg.add_theme_constant_override("v_separation", 10)
		_char_right_content.add_child(wg)
		for wid in eq.owned_weapons:
			var is_eq := (wid == eq.equipped_weapon_id)
			var wcfg: Dictionary = RPGEquipment.WEAPON_CATALOG.get(wid, {}) as Dictionary
			var rarity := String(wcfg.get("rarity", "Common"))
			var crit_pct := roundi(float(wcfg.get("crit", 0.0)) * 100.0)
			var stats_txt := "ATK %.0f   •   CRIT +%d%%   •   %s" % [
				eq.get_weapon_attack(wid), crit_pct, eq.get_weapon_scaling_label(wid)
			]
			var wcap := wid
			wg.add_child(_make_gear_item_card(
				eq.get_weapon_display_name(wid),
				rarity,
				stats_txt,
				_load_weapon_icon(wid),
				is_eq,
				func():
					p.equip_rpg_weapon(wcap)
					_refresh_hub()
			))

	# Section 4 — Owned Armor Cards
	_char_right_content.add_child(_make_section_header("OWNED ARMOR  (%d)" % eq.owned_armors.size()))
	var ag := GridContainer.new()
	ag.columns = 2
	ag.add_theme_constant_override("h_separation", 10)
	ag.add_theme_constant_override("v_separation", 10)
	_char_right_content.add_child(ag)
	for aid in eq.owned_armors:
		var is_eq := (aid == eq.equipped_armor_id)
		var acfg: Dictionary = RPGEquipment.ARMOR_CATALOG.get(aid, {}) as Dictionary
		var rarity := String(acfg.get("rarity", "Common"))
		var stats_txt := "DEF +%.0f   •   HP +%.0f" % [eq.get_armor_defense(aid), eq.get_armor_hp(aid)]
		var acap := aid
		ag.add_child(_make_gear_item_card(
			eq.get_armor_display_name(aid),
			rarity,
			stats_txt,
			_load_armor_icon(aid),
			is_eq,
			func():
				p.equip_rpg_armor(acap)
				_refresh_hub()
		))


# ---------------------------------------------------------------------------
# Tab 2: SKILL TREE (Dark-Fantasy Cards, Touch-Friendly)
# ---------------------------------------------------------------------------

func _populate_skills_tab(p: PlayerController) -> void:
	var st := p.rpg_stats
	var sk := p.rpg_skill_tree

	_hub_content.add_child(_make_section_header("SKILL TREE  •  AVAILABLE SKILL POINTS: %d" % st.skill_points))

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
		var accent: Color = cfg["accent"] as Color

		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", _dark_panel_style(
			COL_CARD_ACTIVE if rk > 0 else COL_CARD_DARK,
			accent if (rk > 0 or can_up) else COL_GOLD_MUTE,
			7, 14, 12
		))
		grid.add_child(card)

		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 7)
		card.add_child(cv)

		var top_r := HBoxContainer.new()
		top_r.add_theme_constant_override("separation", 6)
		cv.add_child(top_r)

		var branch_lbl := Label.new()
		branch_lbl.text = String(cfg["branch"]).to_upper()
		branch_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		branch_lbl.add_theme_font_size_override("font_size", 11)
		branch_lbl.add_theme_color_override("font_color", accent)
		top_r.add_child(branch_lbl)

		var rank_lbl := Label.new()
		rank_lbl.text = "Rank %d / %d" % [rk, mx]
		rank_lbl.add_theme_font_size_override("font_size", 12)
		rank_lbl.add_theme_color_override("font_color", COL_GOLD_BRIGHT if rk > 0 else COL_TEXT_SUB)
		top_r.add_child(rank_lbl)

		var nm := Label.new()
		nm.text = String(cfg["name"])
		nm.add_theme_font_size_override("font_size", 16)
		nm.add_theme_color_override("font_color", COL_TEXT_PARCHMENT)
		cv.add_child(nm)

		var ds := Label.new()
		ds.text = String(cfg["desc"])
		ds.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ds.size_flags_vertical = Control.SIZE_EXPAND_FILL
		ds.add_theme_font_size_override("font_size", 13)
		ds.add_theme_color_override("font_color", COL_TEXT_SUB)
		cv.add_child(ds)

		var ub := Button.new()
		ub.focus_mode = Control.FOCUS_NONE
		ub.text = "MAXED" if rk >= mx else ("UPGRADE (1 SP)" if can_up else "LOCKED")
		ub.disabled = not can_up
		MenuTheme.style_button(ub, MenuTheme.ACCENT_GREEN if can_up else Color(0.05, 0.055, 0.065, 0.9), COL_GOLD_BRIGHT if can_up else COL_GOLD_RULE, 14, 44)
		var sid_cap := sid
		ub.pressed.connect(func():
			if sk.upgrade_skill(sid_cap, st, p.rpg_equipment):
				p._sync_rpg_totals(true)
				_play_sfx("upgrade", -3.0, 0.05)
				_refresh_hub()
		)
		cv.add_child(ub)


# ---------------------------------------------------------------------------
# Tab 3: QUEST JOURNAL (Dark-Fantasy Cards)
# ---------------------------------------------------------------------------

func _populate_quests_tab() -> void:
	if _world_ref == null or _world_ref.quest_system == null:
		return
	_hub_content.add_child(_make_section_header("ACTIVE & DISCOVERED CHRONICLES"))
	var qs := _world_ref.quest_system
	for q in qs.get_all_quest_entries():
		var st_i: int = int(q["state"])
		var tag := "ACTIVE"
		var border := COL_GOLD_MUTE
		var tag_col := COL_GOLD_BRIGHT
		if st_i == RPGQuestSystem.QuestState.COMPLETED:
			tag = "COMPLETED"
			border = Color(0.32, 0.72, 0.44, 0.88)
			tag_col = Color(0.56, 0.90, 0.62)
		elif st_i == RPGQuestSystem.QuestState.READY_TURNIN:
			tag = "TURN IN AT SANCTUARY"
			border = COL_GOLD_BRIGHT
			tag_col = Color(1.0, 0.88, 0.46)
		elif st_i == RPGQuestSystem.QuestState.AVAILABLE:
			tag = "AVAILABLE • SCOUT LYRA"
			tag_col = Color(0.60, 0.86, 0.94)

		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _dark_panel_style(COL_CARD_DARK, border, 7, 16, 12))
		_hub_content.add_child(card)

		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 6)
		card.add_child(cv)

		var hdr := HBoxContainer.new()
		hdr.add_theme_constant_override("separation", 10)
		cv.add_child(hdr)

		var t := Label.new()
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.text = "[%s]  %s" % [String(q["chapter"]), String(q["title"])]
		t.add_theme_font_size_override("font_size", 16)
		t.add_theme_color_override("font_color", COL_GOLD_BRIGHT if bool(q["is_main"]) else Color(0.64, 0.90, 0.82))
		hdr.add_child(t)

		var status_lbl := Label.new()
		status_lbl.text = "%s  (%d / %d)" % [tag, int(q["progress"]), int(q["goal"])]
		status_lbl.add_theme_font_size_override("font_size", 13)
		status_lbl.add_theme_color_override("font_color", tag_col)
		hdr.add_child(status_lbl)

		var d := Label.new()
		d.text = String(q["desc"])
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.add_theme_font_size_override("font_size", 14)
		d.add_theme_color_override("font_color", COL_TEXT_PARCHMENT)
		cv.add_child(d)

		var rw := Label.new()
		rw.text = "Reward: " + String(q["reward_text"])
		rw.add_theme_font_size_override("font_size", 13)
		rw.add_theme_color_override("font_color", COL_GOLD_BRIGHT)
		cv.add_child(rw)


# ---------------------------------------------------------------------------
# Tab 4: FORGE & UPGRADE (Rich Item Cards with Icons, Gold & Essence Costs)
# ---------------------------------------------------------------------------

func _populate_forge_tab(p: PlayerController) -> void:
	var eq := p.rpg_equipment

	# Top Section: Temper Equipped Gear & Sanctuary Flasks (3 structured cards)
	_hub_content.add_child(_make_section_header("TEMPER EQUIPPED GEAR & SUPPLIES"))
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 10)
	_hub_content.add_child(top_row)

	# 1. Temper Weapon Card
	var w_id := eq.equipped_weapon_id
	var w_lvl := eq.get_weapon_upgrade_level(w_id)
	var w_cost := eq.get_upgrade_cost(w_lvl)
	var w_gold := int(w_cost["gold"])
	var w_ess := int(w_cost["essence"])
	var w_maxed := (w_id == "" or w_lvl >= RPGEquipment.MAX_UPGRADE_LEVEL)
	var w_can := (not w_maxed and eq.gold >= w_gold and eq.monster_essence >= w_ess)
	top_row.add_child(_make_temper_card(
		"TEMPER WEAPON",
		eq.get_weapon_display_name(w_id),
		("MAX LEVEL (+%d)" % RPGEquipment.MAX_UPGRADE_LEVEL) if w_maxed else ("ATK %.0f  •  +%d → +%d" % [eq.get_weapon_attack(w_id), w_lvl, w_lvl + 1]),
		_load_weapon_icon(w_id),
		_rarity_color(_weapon_rarity(w_id)),
		w_gold, w_ess, eq.gold, eq.monster_essence,
		"MAXED" if w_maxed else "UPGRADE WEAPON",
		w_maxed, w_can,
		func():
			var res := eq.upgrade_weapon(eq.equipped_weapon_id)
			if bool(res.get("ok", false)):
				p._sync_rpg_totals(false)
				p._refresh_equipped_weapon_visual()
				p._emit_all_state()
				_play_sfx("upgrade", -2.5, 0.05)
				if _world_ref != null:
					_world_ref.notify_equipment_upgraded()
					_world_ref.toast_message.emit(String(res["msg"]))
			elif _world_ref != null:
				_world_ref.toast_message.emit(String(res.get("msg", "Cannot upgrade")))
			_refresh_hub()
	))

	# 2. Temper Armor Card
	var a_id := eq.equipped_armor_id
	var a_lvl := eq.get_armor_upgrade_level(a_id)
	var a_cost := eq.get_upgrade_cost(a_lvl)
	var a_gold := int(a_cost["gold"])
	var a_ess := int(a_cost["essence"])
	var a_maxed := (a_lvl >= RPGEquipment.MAX_UPGRADE_LEVEL)
	var a_can := (not a_maxed and eq.gold >= a_gold and eq.monster_essence >= a_ess)
	top_row.add_child(_make_temper_card(
		"TEMPER ARMOR",
		eq.get_armor_display_name(a_id),
		("MAX LEVEL (+%d)" % RPGEquipment.MAX_UPGRADE_LEVEL) if a_maxed else ("DEF +%.0f  •  +%d → +%d" % [eq.get_armor_defense(a_id), a_lvl, a_lvl + 1]),
		_load_armor_icon(a_id),
		_rarity_color(_armor_rarity(a_id)),
		a_gold, a_ess, eq.gold, eq.monster_essence,
		"MAXED" if a_maxed else "UPGRADE ARMOR",
		a_maxed, a_can,
		func():
			var res := eq.upgrade_armor(eq.equipped_armor_id)
			if bool(res.get("ok", false)):
				p._sync_rpg_totals(true)
				p._emit_all_state()
				_play_sfx("upgrade", -2.5, 0.05)
				if _world_ref != null:
					_world_ref.notify_equipment_upgraded()
					_world_ref.toast_message.emit(String(res["msg"]))
			elif _world_ref != null:
				_world_ref.toast_message.emit(String(res.get("msg", "Cannot upgrade")))
			_refresh_hub()
	))

	# 3. Buy Crimson Flask Card
	top_row.add_child(_make_temper_card(
		"SANCTUARY SUPPLY",
		"Crimson Flask",
		"Restores HP in battle  •  Owned: %d" % eq.potions,
		MenuTheme.get_icon("potion"),
		Color(0.84, 0.30, 0.34, 0.96),
		25, 0, eq.gold, eq.monster_essence,
		"BUY FLASK",
		false, eq.gold >= 25,
		func():
			_buy_health_potion()
			_refresh_hub()
	))

	# Craftable Armor Cards
	var craft_armors: Array[String] = []
	for aid in RPGEquipment.ARMOR_ORDER:
		if not eq.has_armor(aid):
			craft_armors.append(aid)

	if not craft_armors.is_empty():
		_hub_content.add_child(_make_section_header("FORGE NEW ARMOR"))
		var armor_grid := GridContainer.new()
		armor_grid.columns = 2
		armor_grid.add_theme_constant_override("h_separation", 10)
		armor_grid.add_theme_constant_override("v_separation", 10)
		_hub_content.add_child(armor_grid)

		for aid in craft_armors:
			var acfg: Dictionary = RPGEquipment.ARMOR_CATALOG[aid] as Dictionary
			var a_g := int(acfg.get("craft_gold", 0))
			var a_e := int(acfg.get("craft_essence", 0))
			var aid_c := aid
			armor_grid.add_child(_make_forge_item_card(
				String(acfg["name"]),
				String(acfg.get("rarity", "Common")),
				"DEF +%.0f   •   HP +%.0f" % [float(acfg["defense"]), float(acfg["max_hp"])],
				String(acfg.get("desc", "")),
				_load_armor_icon(aid),
				a_g, a_e, eq.gold, eq.monster_essence,
				func():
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
			))

	# Craftable Weapon Cards
	var craft_weapons: Array[String] = []
	for wid: String in ["axe_A", "hammer_A", "sword_B", "axe_B", "spear_A", "sword_D", "halberd"]:
		if not eq.has_weapon(wid):
			craft_weapons.append(wid)

	if not craft_weapons.is_empty():
		_hub_content.add_child(_make_section_header("FORGE NEW WEAPONS"))
		var weapon_grid := GridContainer.new()
		weapon_grid.columns = 2
		weapon_grid.add_theme_constant_override("h_separation", 10)
		weapon_grid.add_theme_constant_override("v_separation", 10)
		_hub_content.add_child(weapon_grid)

		for wid in craft_weapons:
			var wcfg: Dictionary = RPGEquipment.WEAPON_CATALOG[wid] as Dictionary
			var w_g := int(wcfg.get("craft_gold", 0))
			var w_e := int(wcfg.get("craft_essence", 0))
			var crit_pct := roundi(float(wcfg.get("crit", 0.0)) * 100.0)
			var wid_c := wid
			weapon_grid.add_child(_make_forge_item_card(
				String(wcfg["name"]),
				String(wcfg.get("rarity", "Common")),
				"ATK %.0f   •   CRIT +%d%%" % [float(wcfg["attack"]), crit_pct],
				String(wcfg.get("desc", "")),
				_load_weapon_icon(wid),
				w_g, w_e, eq.gold, eq.monster_essence,
				func():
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
			))

	if craft_armors.is_empty() and craft_weapons.is_empty():
		var all_lbl := Label.new()
		all_lbl.text = "All Blacksmith blueprints have been forged! Temper your favorite gear to +5 above."
		all_lbl.add_theme_font_size_override("font_size", 14)
		all_lbl.add_theme_color_override("font_color", COL_GOLD_BRIGHT)
		_hub_content.add_child(all_lbl)


# ---------------------------------------------------------------------------
# Reusable Dark-Fantasy Card Builders & Icon Loaders
# ---------------------------------------------------------------------------

func _make_section_header(title: String) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	var lbl := Label.new()
	lbl.text = title
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.add_theme_color_override("font_color", COL_GOLD_BRIGHT)
	box.add_child(lbl)
	box.add_child(_make_gold_divider())
	return box


func _make_gold_divider() -> ColorRect:
	var r := ColorRect.new()
	r.custom_minimum_size = Vector2(0, 1)
	r.color = COL_GOLD_RULE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


func _make_stat_tile(tag: String, value_text: String, val_col: Color) -> PanelContainer:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", _dark_panel_style(COL_CARD_DARK, COL_GOLD_RULE, 6, 10, 7))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	card.add_child(v)

	var l_tag := Label.new()
	l_tag.text = tag
	l_tag.add_theme_font_size_override("font_size", 11)
	l_tag.add_theme_color_override("font_color", COL_TEXT_SUB)
	v.add_child(l_tag)

	var l_val := Label.new()
	l_val.text = value_text
	l_val.clip_text = true
	l_val.add_theme_font_size_override("font_size", 16)
	l_val.add_theme_color_override("font_color", val_col)
	v.add_child(l_val)
	return card


func _make_equipped_mini_slot(eyebrow: String, item_name: String, stat_text: String, icon_tex: Texture2D, rarity_col: Color) -> PanelContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _dark_panel_style(COL_CARD_DARK, rarity_col, 6, 8, 7))
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	card.add_child(hb)

	hb.add_child(_make_icon_slot(icon_tex, rarity_col, 44))

	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tv.add_theme_constant_override("separation", 1)
	hb.add_child(tv)

	var l_eye := Label.new()
	l_eye.text = eyebrow
	l_eye.add_theme_font_size_override("font_size", 10)
	l_eye.add_theme_color_override("font_color", rarity_col)
	tv.add_child(l_eye)

	var l_nm := Label.new()
	l_nm.text = item_name
	l_nm.clip_text = true
	l_nm.add_theme_font_size_override("font_size", 14)
	l_nm.add_theme_color_override("font_color", COL_TEXT_PARCHMENT)
	tv.add_child(l_nm)

	var l_st := Label.new()
	l_st.text = stat_text
	l_st.clip_text = true
	l_st.add_theme_font_size_override("font_size", 12)
	l_st.add_theme_color_override("font_color", COL_TEXT_SUB)
	tv.add_child(l_st)
	return card


func _make_gear_item_card(item_name: String, rarity: String, stats_text: String, icon_tex: Texture2D, is_equipped: bool, on_equip: Callable) -> PanelContainer:
	var r_col := _rarity_color(rarity)
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", _dark_panel_style(
		COL_CARD_ACTIVE if is_equipped else COL_CARD_DARK,
		COL_GOLD_BRIGHT if is_equipped else r_col.lerp(COL_GOLD_MUTE, 0.45),
		7, 10, 10
	))

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	card.add_child(hb)

	hb.add_child(_make_icon_slot(icon_tex, r_col, 54))

	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mid.add_theme_constant_override("separation", 3)
	hb.add_child(mid)

	var r_lbl := Label.new()
	r_lbl.text = rarity.to_upper()
	r_lbl.add_theme_font_size_override("font_size", 11)
	r_lbl.add_theme_color_override("font_color", r_col)
	mid.add_child(r_lbl)

	var nm_lbl := Label.new()
	nm_lbl.text = item_name
	nm_lbl.clip_text = true
	nm_lbl.add_theme_font_size_override("font_size", 15)
	nm_lbl.add_theme_color_override("font_color", COL_TEXT_PARCHMENT)
	mid.add_child(nm_lbl)

	var st_lbl := Label.new()
	st_lbl.text = stats_text
	st_lbl.clip_text = true
	st_lbl.add_theme_font_size_override("font_size", 12)
	st_lbl.add_theme_color_override("font_color", COL_TEXT_SUB)
	mid.add_child(st_lbl)

	var act_btn := Button.new()
	act_btn.custom_minimum_size = Vector2(92, 44)
	act_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	act_btn.focus_mode = Control.FOCUS_NONE
	act_btn.text = "EQUIPPED" if is_equipped else "EQUIP"
	act_btn.disabled = is_equipped
	MenuTheme.style_button(
		act_btn,
		Color(0.22, 0.17, 0.08, 0.96) if is_equipped else Color(0.11, 0.12, 0.15, 0.96),
		COL_GOLD_BRIGHT if is_equipped else COL_GOLD_MUTE,
		13, 44
	)
	act_btn.pressed.connect(on_equip)
	hb.add_child(act_btn)
	return card


func _make_temper_card(
	eyebrow: String,
	item_name: String,
	detail_text: String,
	icon_tex: Texture2D,
	accent_col: Color,
	cost_gold: int,
	cost_ess: int,
	cur_gold: int,
	cur_ess: int,
	btn_label: String,
	is_disabled: bool,
	can_afford: bool,
	on_pressed: Callable
) -> PanelContainer:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", _dark_panel_style(COL_CARD_DARK, accent_col.lerp(COL_GOLD_MUTE, 0.4), 7, 12, 10))

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	card.add_child(v)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	v.add_child(hdr)

	hdr.add_child(_make_icon_slot(icon_tex, accent_col, 48))

	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tv.add_theme_constant_override("separation", 2)
	hdr.add_child(tv)

	var l_eye := Label.new()
	l_eye.text = eyebrow
	l_eye.add_theme_font_size_override("font_size", 11)
	l_eye.add_theme_color_override("font_color", COL_GOLD_BRIGHT)
	tv.add_child(l_eye)

	var l_nm := Label.new()
	l_nm.text = item_name
	l_nm.clip_text = true
	l_nm.add_theme_font_size_override("font_size", 15)
	l_nm.add_theme_color_override("font_color", COL_TEXT_PARCHMENT)
	tv.add_child(l_nm)

	var l_det := Label.new()
	l_det.text = detail_text
	l_det.clip_text = true
	l_det.add_theme_font_size_override("font_size", 12)
	l_det.add_theme_color_override("font_color", COL_TEXT_SUB)
	tv.add_child(l_det)

	v.add_child(_make_cost_row(cost_gold, cost_ess, cur_gold, cur_ess, is_disabled))

	var btn := Button.new()
	btn.focus_mode = Control.FOCUS_NONE
	btn.text = btn_label
	btn.disabled = is_disabled
	MenuTheme.style_button(
		btn,
		MenuTheme.ACCENT_GREEN if (not is_disabled and can_afford) else Color(0.08, 0.085, 0.10, 0.94),
		COL_GOLD_BRIGHT if (not is_disabled and can_afford) else COL_GOLD_RULE,
		13, 44
	)
	btn.pressed.connect(on_pressed)
	v.add_child(btn)
	return card


func _make_forge_item_card(
	item_name: String,
	rarity: String,
	stats_text: String,
	desc_text: String,
	icon_tex: Texture2D,
	cost_gold: int,
	cost_ess: int,
	cur_gold: int,
	cur_ess: int,
	on_forge: Callable
) -> PanelContainer:
	var r_col := _rarity_color(rarity)
	var can_afford := (cur_gold >= cost_gold and cur_ess >= cost_ess)

	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", _dark_panel_style(COL_CARD_DARK, r_col.lerp(COL_GOLD_MUTE, 0.35), 7, 12, 10))

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	card.add_child(v)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	v.add_child(top)

	top.add_child(_make_icon_slot(icon_tex, r_col, 58))

	var info_v := VBoxContainer.new()
	info_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_v.add_theme_constant_override("separation", 3)
	top.add_child(info_v)

	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 8)
	info_v.add_child(name_row)

	var nm := Label.new()
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nm.text = item_name
	nm.clip_text = true
	nm.add_theme_font_size_override("font_size", 15)
	nm.add_theme_color_override("font_color", COL_TEXT_PARCHMENT)
	name_row.add_child(nm)

	var rar_lbl := Label.new()
	rar_lbl.text = rarity.to_upper()
	rar_lbl.add_theme_font_size_override("font_size", 11)
	rar_lbl.add_theme_color_override("font_color", r_col)
	name_row.add_child(rar_lbl)

	var st_lbl := Label.new()
	st_lbl.text = stats_text
	st_lbl.add_theme_font_size_override("font_size", 13)
	st_lbl.add_theme_color_override("font_color", COL_GOLD_BRIGHT)
	info_v.add_child(st_lbl)

	if desc_text != "":
		var ds_lbl := Label.new()
		ds_lbl.text = desc_text
		ds_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ds_lbl.add_theme_font_size_override("font_size", 12)
		ds_lbl.add_theme_color_override("font_color", COL_TEXT_SUB)
		info_v.add_child(ds_lbl)

	v.add_child(_make_gold_divider())

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 10)
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(foot)

	var cost_box := _make_cost_row(cost_gold, cost_ess, cur_gold, cur_ess, false)
	cost_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(cost_box)

	var forge_btn := Button.new()
	forge_btn.custom_minimum_size = Vector2(108, 44)
	forge_btn.focus_mode = Control.FOCUS_NONE
	forge_btn.text = "FORGE"
	MenuTheme.style_button(
		forge_btn,
		MenuTheme.ACCENT_GREEN if can_afford else Color(0.08, 0.085, 0.10, 0.92),
		COL_GOLD_BRIGHT if can_afford else COL_GOLD_RULE,
		14, 44, "sword"
	)
	forge_btn.pressed.connect(on_forge)
	foot.add_child(forge_btn)
	return card


func _make_cost_row(cost_gold: int, cost_ess: int, cur_gold: int, cur_ess: int, is_maxed: bool) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	if is_maxed:
		var m_lbl := Label.new()
		m_lbl.text = "Fully Tempered"
		m_lbl.add_theme_font_size_override("font_size", 13)
		m_lbl.add_theme_color_override("font_color", COL_GOLD_BRIGHT)
		row.add_child(m_lbl)
		return row

	var g_lbl := Label.new()
	g_lbl.text = "Gold: %dG" % cost_gold
	g_lbl.add_theme_font_size_override("font_size", 13)
	g_lbl.add_theme_color_override("font_color", COL_GOLD_BRIGHT if cur_gold >= cost_gold else COL_AFFORD_NO)
	row.add_child(g_lbl)

	var e_lbl := Label.new()
	e_lbl.text = "Essence: %d" % cost_ess
	e_lbl.add_theme_font_size_override("font_size", 13)
	e_lbl.add_theme_color_override("font_color", (COL_ESSENCE if cur_ess >= cost_ess else COL_AFFORD_NO) if cost_ess > 0 else COL_TEXT_SUB)
	row.add_child(e_lbl)
	return row


func _make_icon_slot(icon_tex: Texture2D, border_col: Color, box_px: int) -> PanelContainer:
	var slot := PanelContainer.new()
	slot.custom_minimum_size = Vector2(box_px, box_px)
	slot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slot.add_theme_stylebox_override("panel", _dark_panel_style(Color(0.025, 0.028, 0.036, 0.98), border_col, 5, 4, 4))
	var tr := TextureRect.new()
	tr.texture = icon_tex
	tr.custom_minimum_size = Vector2(box_px - 10, box_px - 10)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(tr)
	return slot


func _dark_panel_style(bg_col: Color, border_col: Color, radius: int, pad_x: int, pad_y: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.border_color = border_col
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb


func _weapon_rarity(wid: String) -> String:
	if wid != "" and RPGEquipment.WEAPON_CATALOG.has(wid):
		return String((RPGEquipment.WEAPON_CATALOG[wid] as Dictionary).get("rarity", "Common"))
	return "Common"


func _armor_rarity(aid: String) -> String:
	if aid != "" and RPGEquipment.ARMOR_CATALOG.has(aid):
		return String((RPGEquipment.ARMOR_CATALOG[aid] as Dictionary).get("rarity", "Common"))
	return "Common"


func _rarity_color(rarity: String) -> Color:
	match rarity:
		"Legendary":
			return Color(0.96, 0.78, 0.30, 1.0)
		"Epic":
			return Color(0.76, 0.48, 0.94, 1.0)
		"Rare":
			return Color(0.42, 0.76, 0.96, 1.0)
		_:
			return Color(0.76, 0.66, 0.46, 0.95)


func _load_weapon_icon(weapon_id: String) -> Texture2D:
	if weapon_id != "":
		var tex := MenuTheme.load_ui_texture("res://assets/branding/weapons/%s.png" % weapon_id)
		if tex != null:
			return tex
	return MenuTheme.get_icon("sword")


func _load_armor_icon(armor_id: String) -> Texture2D:
	if armor_id != "":
		var tex := MenuTheme.load_ui_texture("res://assets/branding/armors/%s.png" % armor_id)
		if tex != null:
			return tex
	return MenuTheme.get_icon("status")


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
