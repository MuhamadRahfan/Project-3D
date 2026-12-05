class_name MainMenu
extends Node

var background_3d: MenuBackground3D = null

var _ui_layer: CanvasLayer = null
var _safe_margin: MarginContainer = null
var _main_panel: Control = null
var _play_btn: Button = null
var _world_badge: Label = null
var _hero_badge: Label = null

var _char_panel: PanelContainer = null
var _char_grid: GridContainer = null
var _char_info_lbl: Label = null
var _char_btns: Dictionary = {}

var _credits_overlay: ColorRect = null
var _fade_curtain: ColorRect = null
var _built: bool = false
var _transitioning: bool = false


func _ready() -> void:
	ensure_built()
	if not (OS.has_feature("android") or OS.has_feature("ios") or OS.has_feature("mobile")) and DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	var sess := get_node_or_null("/root/GameSession")
	if sess != null and sess.has_method("ensure_initialized"):
		sess.call("ensure_initialized")
		sess.call("apply_global_settings")
	_refresh_menu_state()
	MenuTheme.fade_in(self, _fade_curtain, 0.42)


func ensure_built() -> void:
	if _built:
		return
	_built = true

	background_3d = MenuBackground3D.new()
	background_3d.name = "MenuBackground3D"
	add_child(background_3d)
	background_3d.ensure_built()

	_ui_layer = CanvasLayer.new()
	_ui_layer.name = "MainMenuUI"
	_ui_layer.layer = 5
	add_child(_ui_layer)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_layer.add_child(root)

	# Subtle left-to-right gradient backdrop so menu text is ultra-legible while 3D world & hero shine on right
	var left_vignette := ColorRect.new()
	left_vignette.anchor_left = 0.0
	left_vignette.anchor_right = 0.44
	left_vignette.anchor_top = 0.0
	left_vignette.anchor_bottom = 1.0
	left_vignette.color = Color(0.02, 0.04, 0.04, 0.42)
	left_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(left_vignette)

	_safe_margin = MarginContainer.new()
	_safe_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	_safe_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_safe_margin)
	_apply_safe_margins()

	var hbox := HBoxContainer.new()
	hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_safe_margin.add_child(hbox)

	# Left column: Logo + Main Menu Stack
	var left_col := VBoxContainer.new()
	left_col.custom_minimum_size = Vector2(400, 0)
	left_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_col.alignment = BoxContainer.ALIGNMENT_CENTER
	left_col.add_theme_constant_override("separation", 12)
	hbox.add_child(left_col)
	_main_panel = left_col

	# Stylized BONEFALLGROVE Logo Box
	var logo_card := PanelContainer.new()
	logo_card.add_theme_stylebox_override("panel", MenuTheme.panel_box(Color(0.05, 0.09, 0.08, 0.84), MenuTheme.BORDER_GOLD, 14, 18, 12))
	left_col.add_child(logo_card)

	var logo_v := VBoxContainer.new()
	logo_v.add_theme_constant_override("separation", 2)
	logo_card.add_child(logo_v)

	var title := Label.new()
	title.text = "BONEFALLGROVE"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 36)
	title.add_theme_color_override("font_color", MenuTheme.TEXT_TITLE)
	title.add_theme_color_override("font_outline_color", Color(0.03, 0.06, 0.04, 0.96))
	title.add_theme_constant_override("outline_size", 6)
	logo_v.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "OPEN WORLD ACTION RPG  •  EDITION v2.0.0"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 12)
	subtitle.add_theme_color_override("font_color", Color(0.76, 0.92, 0.82))
	logo_v.add_child(subtitle)

	_world_badge = Label.new()
	_world_badge.text = "Active World: None"
	_world_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_world_badge.add_theme_font_size_override("font_size", 13)
	_world_badge.add_theme_color_override("font_color", Color(0.95, 0.90, 0.62))
	logo_v.add_child(_world_badge)

	# Menu Buttons Container
	var btn_box := VBoxContainer.new()
	btn_box.add_theme_constant_override("separation", 8)
	left_col.add_child(btn_box)

	_play_btn = Button.new()
	_play_btn.text = "PLAY"
	MenuTheme.style_primary_button(_play_btn, 21, 54)
	_play_btn.pressed.connect(_on_play_pressed)
	btn_box.add_child(_play_btn)

	var world_row := HBoxContainer.new()
	world_row.add_theme_constant_override("separation", 8)
	btn_box.add_child(world_row)

	var select_btn := Button.new()
	select_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	select_btn.text = "WORLD SELECT"
	MenuTheme.style_button(select_btn, MenuTheme.BG_CARD, MenuTheme.BORDER_SUBTLE, 15, 44)
	select_btn.pressed.connect(_on_world_select_pressed)
	world_row.add_child(select_btn)

	var create_btn := Button.new()
	create_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	create_btn.text = "CREATE WORLD"
	MenuTheme.style_button(create_btn, Color(0.10, 0.22, 0.18, 0.92), Color(0.46, 0.78, 0.56, 0.88), 15, 44)
	create_btn.pressed.connect(_on_create_world_pressed)
	world_row.add_child(create_btn)

	var char_btn := Button.new()
	char_btn.text = "CHARACTER CUSTOMIZATION"
	MenuTheme.style_button(char_btn, MenuTheme.BG_CARD, MenuTheme.BORDER_SUBTLE, 16, 44)
	char_btn.pressed.connect(_open_character_panel)
	btn_box.add_child(char_btn)

	var settings_btn := Button.new()
	settings_btn.text = "SETTINGS"
	MenuTheme.style_button(settings_btn, MenuTheme.BG_CARD, MenuTheme.BORDER_SUBTLE, 16, 44)
	settings_btn.pressed.connect(_on_settings_pressed)
	btn_box.add_child(settings_btn)

	var foot_row := HBoxContainer.new()
	foot_row.add_theme_constant_override("separation", 8)
	btn_box.add_child(foot_row)

	var credits_btn := Button.new()
	credits_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	credits_btn.text = "CREDITS"
	MenuTheme.style_button(credits_btn, MenuTheme.BG_CARD, MenuTheme.BORDER_SUBTLE, 15, 42)
	credits_btn.pressed.connect(_open_credits)
	foot_row.add_child(credits_btn)

	var exit_btn := Button.new()
	exit_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	exit_btn.text = "EXIT GAME"
	MenuTheme.style_danger_button(exit_btn, 15, 42)
	exit_btn.pressed.connect(_on_exit_pressed)
	foot_row.add_child(exit_btn)

	# Right spacer + subtle hero name badge at bottom-right over 3D preview
	var right_spacer := Control.new()
	right_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(right_spacer)

	var hero_tag_panel := PanelContainer.new()
	hero_tag_panel.anchor_left = 1.0
	hero_tag_panel.anchor_right = 1.0
	hero_tag_panel.anchor_top = 1.0
	hero_tag_panel.anchor_bottom = 1.0
	hero_tag_panel.offset_left = -260
	hero_tag_panel.offset_right = -18
	hero_tag_panel.offset_top = -54
	hero_tag_panel.offset_bottom = -14
	hero_tag_panel.add_theme_stylebox_override("panel", MenuTheme.panel_box(Color(0.05, 0.09, 0.08, 0.74), MenuTheme.BORDER_SUBTLE, 10, 10, 5))
	hero_tag_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hero_tag_panel)

	_hero_badge = Label.new()
	_hero_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hero_badge.add_theme_font_size_override("font_size", 14)
	_hero_badge.add_theme_color_override("font_color", MenuTheme.TEXT_TITLE)
	_hero_badge.text = "Adventurer: Hooded Assassin"
	hero_tag_panel.add_child(_hero_badge)

	_build_character_customizer(root)
	_build_credits_overlay(root)

	_fade_curtain = MenuTheme.create_fade_curtain(_ui_layer)

	if is_inside_tree() and get_viewport() != null and not get_viewport().size_changed.is_connected(_apply_safe_margins):
		get_viewport().size_changed.connect(_apply_safe_margins)


func _apply_safe_margins() -> void:
	if _safe_margin == null:
		return
	var vp := get_viewport() if is_inside_tree() else null
	var m := MenuTheme.compute_safe_margin(vp)
	_safe_margin.add_theme_constant_override("margin_left", int(m.x) + 14)
	_safe_margin.add_theme_constant_override("margin_top", int(m.y) + 8)
	_safe_margin.add_theme_constant_override("margin_right", int(m.z) + 14)
	_safe_margin.add_theme_constant_override("margin_bottom", int(m.w) + 8)


func _build_character_customizer(parent: Control) -> void:
	_char_panel = PanelContainer.new()
	_char_panel.anchor_left = 0.0
	_char_panel.anchor_right = 0.0
	_char_panel.anchor_top = 0.5
	_char_panel.anchor_bottom = 0.5
	_char_panel.offset_left = 28
	_char_panel.offset_right = 456
	_char_panel.offset_top = -255
	_char_panel.offset_bottom = 255
	_char_panel.add_theme_stylebox_override("panel", MenuTheme.panel_box(Color(0.05, 0.09, 0.09, 0.94), MenuTheme.BORDER_GOLD, 14, 18, 14))
	_char_panel.visible = false
	parent.add_child(_char_panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	_char_panel.add_child(v)

	var title := Label.new()
	title.text = "CHARACTER CUSTOMIZATION"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", MenuTheme.TEXT_TITLE)
	v.add_child(title)

	_char_info_lbl = Label.new()
	_char_info_lbl.text = "Select your Adventurer for 3D Preview & New Worlds"
	_char_info_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_char_info_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_char_info_lbl.add_theme_font_size_override("font_size", 13)
	_char_info_lbl.add_theme_color_override("font_color", MenuTheme.TEXT_MUTED)
	v.add_child(_char_info_lbl)

	_char_grid = GridContainer.new()
	_char_grid.columns = 2
	_char_grid.add_theme_constant_override("h_separation", 8)
	_char_grid.add_theme_constant_override("v_separation", 8)
	_char_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_char_grid)

	var hero_order: Array = ["Assassin", "Knight", "Ranger", "Barbarian", "Mage", "Rogue", "Rogue_Hooded"]
	var gc := get_node_or_null("/root/GameConfig")
	var heroes_dict: Dictionary = (gc.HEROES as Dictionary) if gc != null else {}

	_char_btns.clear()
	for hid_v in hero_order:
		var hid: String = String(hid_v)
		var hcfg: Dictionary = heroes_dict.get(hid, {}) as Dictionary
		var dname: String = String(hcfg.get("display_name", hid))
		var role: String = String(hcfg.get("role", "Survivor"))
		var hb := Button.new()
		hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.text = "%s\n%s" % [dname, role]
		MenuTheme.style_button(hb, MenuTheme.BG_CARD, MenuTheme.BORDER_SUBTLE, 14, 64)
		hb.pressed.connect(func(): _select_hero(hid))
		_char_grid.add_child(hb)
		_char_btns[hid] = hb

	var rot_row := HBoxContainer.new()
	rot_row.add_theme_constant_override("separation", 8)
	v.add_child(rot_row)

	var rot_l := Button.new()
	rot_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rot_l.text = "◀ ROTATE LEFT"
	MenuTheme.style_button(rot_l, MenuTheme.BG_CARD, MenuTheme.BORDER_SUBTLE, 13, 38)
	rot_l.pressed.connect(func(): background_3d.rotate_preview_hero(-0.65))
	rot_row.add_child(rot_l)

	var rot_r := Button.new()
	rot_r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rot_r.text = "ROTATE RIGHT ▶"
	MenuTheme.style_button(rot_r, MenuTheme.BG_CARD, MenuTheme.BORDER_SUBTLE, 13, 38)
	rot_r.pressed.connect(func(): background_3d.rotate_preview_hero(0.65))
	rot_row.add_child(rot_r)

	var done_btn := Button.new()
	done_btn.text = "SAVE & BACK"
	MenuTheme.style_primary_button(done_btn, 17, 46)
	done_btn.pressed.connect(_close_character_panel)
	v.add_child(done_btn)


func _build_credits_overlay(parent: Control) -> void:
	_credits_overlay = ColorRect.new()
	_credits_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_credits_overlay.color = Color(0.02, 0.04, 0.04, 0.84)
	_credits_overlay.visible = false
	parent.add_child(_credits_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_credits_overlay.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(620, 460)
	panel.add_theme_stylebox_override("panel", MenuTheme.panel_box(Color(0.06, 0.10, 0.10, 0.98), MenuTheme.BORDER_GOLD, 14, 22, 18))
	center.add_child(panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)

	var title := Label.new()
	title.text = "BONEFALLGROVE — CREDITS"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", MenuTheme.TEXT_TITLE)
	v.add_child(title)

	var body := RichTextLabel.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.bbcode_enabled = true
	body.fit_content = false
	body.add_theme_font_size_override("normal_font_size", 14)
	body.text = """[color=#fae98a][b]BonefallGrove — Open World Survival[/b][/color]
Built with Godot Engine 4.x (Android & Windows PC)

[color=#9fe2b8][b]3D Models & Animations (CC0 1.0 Public Domain)[/b][/color]
• KayKit Adventurers 2.0 FREE — Kay Lousberg
• KayKit Skeletons 1.1 FREE — Kay Lousberg
• KayKit Character Animations 1.1 — Kay Lousberg
• KayKit Fantasy Weapons Bits 1.0 FREE — Kay Lousberg
• Stylized Nature MegaKit [Standard] — Quaternius

[color=#9fe2b8][b]Audio & Soundtrack (CC0 1.0 Public Domain)[/b][/color]
• Action Game SFX Starter — sfxmint
• Pocket Arcade SFX — not_xanz
• Dark Shrine Loop (BGM) — qubodup (remix of yd's Shrine)
• Procedural Surface Foley & Environmental Ambience — BonefallGrove Audio Engine"""
	v.add_child(body)

	var close_btn := Button.new()
	close_btn.text = "CLOSE"
	MenuTheme.style_primary_button(close_btn, 16, 44)
	close_btn.pressed.connect(_close_credits)
	v.add_child(close_btn)


func _refresh_menu_state() -> void:
	var sess := get_node_or_null("/root/GameSession")
	var hero_id := "Assassin"
	var selected_world: Dictionary = {}
	if sess != null:
		if sess.game_settings != null:
			hero_id = sess.game_settings.selected_hero_id
		if sess.has_method("get_selected_world"):
			selected_world = sess.call("get_selected_world") as Dictionary

	if background_3d != null:
		background_3d.set_preview_hero(hero_id)

	if _hero_badge != null:
		var hname := hero_id
		var gc := get_node_or_null("/root/GameConfig")
		if gc != null and (gc.HEROES as Dictionary).has(hero_id):
			hname = String(((gc.HEROES as Dictionary)[hero_id] as Dictionary).get("display_name", hero_id))
		_hero_badge.text = "Adventurer: " + hname

	if _world_badge != null and _play_btn != null:
		if selected_world.is_empty():
			_world_badge.text = "No Saved Worlds — Create a World to Begin"
			_play_btn.text = "PLAY (CREATE WORLD)"
		else:
			var wname := String(selected_world.get("name", "Survival World"))
			var wday := int(selected_world.get("day_count", 1))
			_world_badge.text = "Selected: %s  •  Day %d" % [wname, wday]
			_play_btn.text = "PLAY  •  " + wname.left(18)

	_refresh_hero_buttons(hero_id)


func _refresh_hero_buttons(active_hid: String) -> void:
	for hid_k in _char_btns.keys():
		var hid := String(hid_k)
		var btn: Button = _char_btns[hid] as Button
		var is_sel := (hid == active_hid)
		if is_sel:
			MenuTheme.style_button(btn, MenuTheme.BG_CARD_ACTIVE, MenuTheme.BORDER_GOLD, 14, 64)
		else:
			MenuTheme.style_button(btn, MenuTheme.BG_CARD, MenuTheme.BORDER_SUBTLE, 14, 64)

	var gc := get_node_or_null("/root/GameConfig")
	if _char_info_lbl != null and gc != null and (gc.HEROES as Dictionary).has(active_hid):
		var hcfg: Dictionary = (gc.HEROES as Dictionary)[active_hid] as Dictionary
		_char_info_lbl.text = "%s (%s) — %s" % [
			String(hcfg.get("display_name", active_hid)),
			String(hcfg.get("role", "Survivor")),
			String(hcfg.get("skill_desc", "Ready for Survival")),
		]


func _select_hero(hid: String) -> void:
	var sess := get_node_or_null("/root/GameSession")
	if sess != null and sess.game_settings != null:
		sess.game_settings.set_selected_hero_id(hid)
		sess.game_settings.save_settings()
	if background_3d != null:
		background_3d.set_preview_hero(hid)
	_refresh_menu_state()


func _open_character_panel() -> void:
	if _main_panel != null:
		_main_panel.visible = false
	if _char_panel != null:
		_char_panel.visible = true
	if background_3d != null:
		background_3d.set_camera_focus_character(true)
	_refresh_menu_state()


func _close_character_panel() -> void:
	if _char_panel != null:
		_char_panel.visible = false
	if _main_panel != null:
		_main_panel.visible = true
	if background_3d != null:
		background_3d.set_camera_focus_character(false)


func _open_credits() -> void:
	if _credits_overlay != null:
		_credits_overlay.visible = true


func _close_credits() -> void:
	if _credits_overlay != null:
		_credits_overlay.visible = false


func _on_play_pressed() -> void:
	if _transitioning:
		return
	var sess := get_node_or_null("/root/GameSession")
	if sess == null:
		return
	var selected: Dictionary = sess.call("get_selected_world") as Dictionary
	# Never silently create a new world on Play/Continue! If none exist, route explicitly to Create World.
	if selected.is_empty():
		_transition_to_scene("res://scenes/CreateWorld.tscn")
		return
	_transitioning = true
	MenuTheme.fade_out_and_call(self, _fade_curtain, func():
		sess.call("launch_world", String(selected.get("id", "")))
	)


func _on_world_select_pressed() -> void:
	_transition_to_scene("res://scenes/WorldSelect.tscn")


func _on_create_world_pressed() -> void:
	_transition_to_scene("res://scenes/CreateWorld.tscn")


func _on_settings_pressed() -> void:
	var sess := get_node_or_null("/root/GameSession")
	if sess != null:
		sess.settings_return_scene = "res://scenes/MainMenu.tscn"
	_transition_to_scene("res://scenes/Settings.tscn")


func _on_exit_pressed() -> void:
	if _transitioning:
		return
	_transitioning = true
	MenuTheme.fade_out_and_call(self, _fade_curtain, func():
		if is_inside_tree() and get_tree() != null:
			get_tree().quit()
	, 0.22)


func _transition_to_scene(scene_path: String) -> void:
	if _transitioning:
		return
	_transitioning = true
	var sess := get_node_or_null("/root/GameSession")
	MenuTheme.fade_out_and_call(self, _fade_curtain, func():
		if sess != null:
			sess.call("open_scene", scene_path)
		elif is_inside_tree() and get_tree() != null:
			get_tree().change_scene_to_file(scene_path)
	)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var kev := event as InputEventKey
		if kev.pressed and not kev.echo and kev.keycode == KEY_ESCAPE:
			if _credits_overlay != null and _credits_overlay.visible:
				_close_credits()
			elif _char_panel != null and _char_panel.visible:
				_close_character_panel()
