class_name MainMenu
extends Node

var background_3d: MenuBackground3D = null

var _ui_layer: CanvasLayer = null
var _safe_margin: MarginContainer = null
var _main_panel: Control = null
var _continue_btn: Button = null
var _new_game_btn: Button = null
var _load_btn: Button = null
var _save_badge: Label = null
var _hero_badge: Label = null

var _confirm_overlay: ColorRect = null
var _load_overlay: ColorRect = null
var _load_info_lbl: Label = null
var _load_start_btn: Button = null
var _fade_curtain: ColorRect = null
var _startup_loader: StartupLoadingOverlay = null
var _has_save: bool = false
var _built: bool = false
var _transitioning: bool = false


func _ready() -> void:
	ensure_built()
	if not (OS.has_feature("android") or OS.has_feature("ios") or OS.has_feature("mobile")) and DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	var sess := get_node_or_null("/root/GameSession") if is_inside_tree() else null
	if sess != null and sess.has_method("ensure_initialized"):
		sess.call("ensure_initialized")
		sess.call("apply_global_settings")
	_refresh_menu_state()
	var should_show_startup := (sess == null or not bool(sess.get("startup_loading_completed")))
	if should_show_startup:
		if _fade_curtain != null:
			_fade_curtain.modulate.a = 0.0
			_fade_curtain.visible = false
		_startup_loader = StartupLoadingOverlay.new()
		_startup_loader.name = "StartupLoadingOverlay"
		add_child(_startup_loader)
	else:
		MenuTheme.fade_in(self, _fade_curtain, 0.42)


func ensure_built() -> void:
	if _built:
		return
	_built = true

	background_3d = MenuBackground3D.new()
	background_3d.name = "MenuBackground3D"
	add_child(background_3d)
	background_3d.ensure_built()
	background_3d.set_preview_hero("Assassin")

	_ui_layer = CanvasLayer.new()
	_ui_layer.name = "MainMenuUI"
	_ui_layer.layer = 5
	add_child(_ui_layer)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_layer.add_child(root)

	# Left gradient backdrop so dark fantasy typography pops while 3D valley & Assassin shine on right
	var left_vignette := ColorRect.new()
	left_vignette.anchor_left = 0.0
	left_vignette.anchor_right = 0.44
	left_vignette.anchor_top = 0.0
	left_vignette.anchor_bottom = 1.0
	left_vignette.color = Color(0.02, 0.03, 0.04, 0.50)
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

	# Left column: Logo + Soulslike Menu Stack (Continue / New Game / Settings / Exit)
	var left_col := VBoxContainer.new()
	left_col.custom_minimum_size = Vector2(390, 0)
	left_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_col.alignment = BoxContainer.ALIGNMENT_CENTER
	left_col.add_theme_constant_override("separation", 14)
	hbox.add_child(left_col)
	_main_panel = left_col

	var logo_card := PanelContainer.new()
	logo_card.add_theme_stylebox_override("panel", MenuTheme.panel_texture_box("panel_dark_gold", 20, 14))
	left_col.add_child(logo_card)

	var logo_v := VBoxContainer.new()
	logo_v.add_theme_constant_override("separation", 6)
	logo_v.alignment = BoxContainer.ALIGNMENT_CENTER
	logo_card.add_child(logo_v)

	var logo_tex := MenuTheme.load_ui_texture("res://assets/branding/game_logo.png")
	if logo_tex != null:
		var logo_rect := TextureRect.new()
		logo_rect.texture = logo_tex
		logo_rect.custom_minimum_size = Vector2(210, 210)
		logo_rect.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		logo_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		logo_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		logo_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		logo_v.add_child(logo_rect)
	else:
		var title := Label.new()
		title.text = "ETERNAL RUIN"
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.add_theme_font_size_override("font_size", 36)
		title.add_theme_color_override("font_color", MenuTheme.TEXT_TITLE)
		title.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.03, 0.98))
		title.add_theme_constant_override("outline_size", 7)
		logo_v.add_child(title)

		var subtitle := Label.new()
		subtitle.text = "THE LAST AGE • DARK FANTASY ACTION RPG"
		subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		subtitle.add_theme_font_size_override("font_size", 11)
		subtitle.add_theme_color_override("font_color", MenuTheme.TEXT_MUTED)
		logo_v.add_child(subtitle)

	_save_badge = Label.new()
	_save_badge.text = "Embark on the Eternal Ruin Prologue"
	_save_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_save_badge.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_save_badge.add_theme_font_size_override("font_size", 13)
	_save_badge.add_theme_color_override("font_color", MenuTheme.TEXT_TITLE)
	logo_v.add_child(_save_badge)

	var btn_box := VBoxContainer.new()
	btn_box.add_theme_constant_override("separation", 9)
	left_col.add_child(btn_box)

	_continue_btn = Button.new()
	_continue_btn.text = "CONTINUE"
	MenuTheme.style_primary_button(_continue_btn, 19, 50, "sword")
	_continue_btn.pressed.connect(_on_continue_pressed)
	btn_box.add_child(_continue_btn)

	_new_game_btn = Button.new()
	_new_game_btn.text = "NEW GAME"
	MenuTheme.style_button(_new_game_btn, MenuTheme.BG_CARD, MenuTheme.BORDER_SUBTLE, 18, 46, "attack")
	_new_game_btn.pressed.connect(_on_new_game_pressed)
	btn_box.add_child(_new_game_btn)

	_load_btn = Button.new()
	_load_btn.text = "LOAD GAME"
	MenuTheme.style_button(_load_btn, MenuTheme.BG_CARD, MenuTheme.BORDER_SUBTLE, 17, 44, "inventory")
	_load_btn.pressed.connect(_on_load_game_pressed)
	btn_box.add_child(_load_btn)

	var settings_btn := Button.new()
	settings_btn.text = "SETTINGS"
	MenuTheme.style_button(settings_btn, MenuTheme.BG_CARD, MenuTheme.BORDER_SUBTLE, 17, 44, "settings")
	settings_btn.pressed.connect(_on_settings_pressed)
	btn_box.add_child(settings_btn)

	var exit_btn := Button.new()
	exit_btn.text = "EXIT"
	MenuTheme.style_danger_button(exit_btn, 17, 44, "exit")
	exit_btn.pressed.connect(_on_exit_pressed)
	btn_box.add_child(exit_btn)

	var right_spacer := Control.new()
	right_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(right_spacer)

	var hero_tag_panel := PanelContainer.new()
	hero_tag_panel.anchor_left = 1.0
	hero_tag_panel.anchor_right = 1.0
	hero_tag_panel.anchor_top = 1.0
	hero_tag_panel.anchor_bottom = 1.0
	hero_tag_panel.offset_left = -300
	hero_tag_panel.offset_right = -18
	hero_tag_panel.offset_top = -54
	hero_tag_panel.offset_bottom = -14
	hero_tag_panel.add_theme_stylebox_override("panel", MenuTheme.panel_texture_box("panel_wide", 12, 6, 16.0, Color(0.95, 0.90, 0.85, 0.92)))
	hero_tag_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hero_tag_panel)

	_hero_badge = Label.new()
	_hero_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hero_badge.add_theme_font_size_override("font_size", 14)
	_hero_badge.add_theme_color_override("font_color", MenuTheme.TEXT_TITLE)
	_hero_badge.text = "Hooded Rogue Assassin"
	hero_tag_panel.add_child(_hero_badge)

	_build_new_game_confirm_modal(root)
	_build_load_game_modal(root)
	_fade_curtain = MenuTheme.create_fade_curtain(_ui_layer)

	if is_inside_tree() and get_viewport() != null and not get_viewport().size_changed.is_connected(_apply_safe_margins):
		get_viewport().size_changed.connect(_apply_safe_margins)


func _apply_safe_margins() -> void:
	if _safe_margin == null:
		return
	var vp := get_viewport() if is_inside_tree() else null
	var m := MenuTheme.compute_safe_margin(vp)
	_safe_margin.add_theme_constant_override("margin_left", int(m.x) + 18)
	_safe_margin.add_theme_constant_override("margin_top", int(m.y) + 8)
	_safe_margin.add_theme_constant_override("margin_right", int(m.z) + 18)
	_safe_margin.add_theme_constant_override("margin_bottom", int(m.w) + 8)


func _build_new_game_confirm_modal(parent: Control) -> void:
	_confirm_overlay = ColorRect.new()
	_confirm_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_confirm_overlay.color = Color(0.02, 0.03, 0.04, 0.84)
	_confirm_overlay.visible = false
	parent.add_child(_confirm_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_confirm_overlay.add_child(center)

	var box := PanelContainer.new()
	box.custom_minimum_size = Vector2(460, 210)
	box.add_theme_stylebox_override("panel", MenuTheme.panel_texture_box("panel_dark_gold", 24, 18))
	center.add_child(box)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	box.add_child(v)

	var title := Label.new()
	title.text = "BEGIN NEW PROLOGUE?"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 21)
	title.add_theme_color_override("font_color", MenuTheme.TEXT_TITLE)
	v.add_child(title)

	var msg := Label.new()
	msg.text = "Starting a New Game will begin a fresh Eternal Ruin prologue and overwrite your current saved journey."
	msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	msg.add_theme_font_size_override("font_size", 14)
	msg.add_theme_color_override("font_color", MenuTheme.TEXT_MAIN)
	v.add_child(msg)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)

	var cancel_btn := Button.new()
	cancel_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cancel_btn.text = "CANCEL"
	MenuTheme.style_button(cancel_btn, MenuTheme.BG_CARD, MenuTheme.BORDER_SUBTLE, 15, 44)
	cancel_btn.pressed.connect(func(): _confirm_overlay.visible = false)
	row.add_child(cancel_btn)

	var yes_btn := Button.new()
	yes_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	yes_btn.text = "START PROLOGUE"
	MenuTheme.style_primary_button(yes_btn, 15, 44, "attack")
	yes_btn.pressed.connect(func():
		_confirm_overlay.visible = false
		_start_new_game_direct()
	)
	row.add_child(yes_btn)


func _build_load_game_modal(parent: Control) -> void:
	_load_overlay = ColorRect.new()
	_load_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_load_overlay.color = Color(0.02, 0.03, 0.04, 0.86)
	_load_overlay.visible = false
	parent.add_child(_load_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_load_overlay.add_child(center)

	var box := PanelContainer.new()
	box.custom_minimum_size = Vector2(490, 240)
	box.add_theme_stylebox_override("panel", MenuTheme.panel_texture_box("panel_dark_gold", 24, 18))
	center.add_child(box)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	box.add_child(v)

	var hdr := HBoxContainer.new()
	hdr.alignment = BoxContainer.ALIGNMENT_CENTER
	hdr.add_theme_constant_override("separation", 8)
	v.add_child(hdr)
	var icon_r := MenuTheme.make_icon_rect("inventory", Vector2(22, 22), MenuTheme.TEXT_TITLE)
	if icon_r != null:
		hdr.add_child(icon_r)
	var title := Label.new()
	title.text = "LOAD SAVED JOURNEY"
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", MenuTheme.TEXT_TITLE)
	hdr.add_child(title)

	_load_info_lbl = Label.new()
	_load_info_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_load_info_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_load_info_lbl.add_theme_font_size_override("font_size", 14)
	_load_info_lbl.add_theme_color_override("font_color", MenuTheme.TEXT_MAIN)
	v.add_child(_load_info_lbl)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)

	var back_btn := Button.new()
	back_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	back_btn.text = "CLOSE"
	MenuTheme.style_button(back_btn, MenuTheme.BG_CARD, MenuTheme.BORDER_SUBTLE, 15, 44)
	back_btn.pressed.connect(func(): _load_overlay.visible = false)
	row.add_child(back_btn)

	_load_start_btn = Button.new()
	_load_start_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_load_start_btn.text = "LOAD CHECKPOINT"
	MenuTheme.style_primary_button(_load_start_btn, 15, 44, "sword")
	_load_start_btn.pressed.connect(func():
		_load_overlay.visible = false
		_on_continue_pressed()
	)
	row.add_child(_load_start_btn)


func _refresh_menu_state() -> void:
	var sess: Node = get_node_or_null("/root/GameSession") if is_inside_tree() else null
	var summary: Dictionary = {"exists": false}
	if sess != null and sess.has_method("get_continue_summary"):
		summary = sess.call("get_continue_summary") as Dictionary
	_has_save = bool(summary.get("exists", false))

	if background_3d != null:
		background_3d.set_preview_hero("Assassin")

	if _continue_btn != null:
		_continue_btn.disabled = not _has_save
		if _has_save:
			MenuTheme.style_primary_button(_continue_btn, 19, 50, "sword")
			MenuTheme.style_button(_new_game_btn, MenuTheme.BG_CARD, MenuTheme.BORDER_SUBTLE, 18, 46, "attack")
		else:
			MenuTheme.style_button(_continue_btn, Color(0.08, 0.10, 0.10, 0.65), MenuTheme.BORDER_SUBTLE, 18, 46, "sword")
			MenuTheme.style_primary_button(_new_game_btn, 19, 50, "attack")

	if _load_btn != null:
		_load_btn.disabled = not _has_save

	if _load_info_lbl != null:
		if _has_save:
			_load_info_lbl.text = "Checkpoint Found\nLevel %d • %s\nSanctuary: %s" % [
				int(summary.get("level", 1)),
				String(summary.get("chapter", "Adventure")),
				String(summary.get("waystone_name", "Sanctuary Hearth"))
			]
		else:
			_load_info_lbl.text = "No saved checkpoint found yet.\nBegin a New Game to forge your first save."
	if _load_start_btn != null:
		_load_start_btn.disabled = not _has_save

	if _save_badge != null:
		if _has_save:
			_save_badge.text = "Saved Run: Lv.%d • %s • %s" % [
				int(summary.get("level", 1)),
				String(summary.get("chapter", "Adventure")),
				String(summary.get("waystone_name", "Sanctuary Hearth"))
			]
		else:
			_save_badge.text = "New Pilgrimage Awaits in Eternal Ruin"


func _on_load_game_pressed() -> void:
	if _transitioning:
		return
	_refresh_menu_state()
	if _load_overlay != null:
		_load_overlay.visible = true


func _on_continue_pressed() -> void:
	if _transitioning or not _has_save:
		return
	var sess := get_node_or_null("/root/GameSession")
	if sess == null:
		return
	_transitioning = true
	MenuTheme.fade_out_and_call(self, _fade_curtain, func():
		sess.call("continue_adventure")
	)


func _on_new_game_pressed() -> void:
	if _transitioning:
		return
	if _has_save and _confirm_overlay != null:
		_confirm_overlay.visible = true
		return
	_start_new_game_direct()


func _start_new_game_direct() -> void:
	if _transitioning:
		return
	var sess := get_node_or_null("/root/GameSession")
	if sess == null:
		return
	_transitioning = true
	MenuTheme.fade_out_and_call(self, _fade_curtain, func():
		sess.call("start_new_adventure")
	)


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
			if _load_overlay != null and _load_overlay.visible:
				_load_overlay.visible = false
			elif _confirm_overlay != null and _confirm_overlay.visible:
				_confirm_overlay.visible = false
