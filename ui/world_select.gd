class_name WorldSelectMenu
extends Node

var _bg: MenuBackground3D = null
var _ui_layer: CanvasLayer = null
var _list_box: VBoxContainer = null
var _play_btn: Button = null
var _delete_btn: Button = null
var _empty_lbl: Label = null
var _confirm_overlay: ColorRect = null
var _confirm_lbl: Label = null
var _fade_curtain: ColorRect = null

var _selected_id: String = ""
var _built: bool = false
var _transitioning: bool = false


func _ready() -> void:
	ensure_built()
	var sess := get_node_or_null("/root/GameSession")
	if sess != null and sess.has_method("ensure_initialized"):
		sess.call("ensure_initialized")
	refresh_list()
	MenuTheme.fade_in(self, _fade_curtain, 0.30)


func ensure_built() -> void:
	if _built:
		return
	_built = true

	_bg = MenuBackground3D.new()
	_bg.name = "MenuBackground3D"
	add_child(_bg)
	_bg.ensure_built()

	_ui_layer = CanvasLayer.new()
	_ui_layer.layer = 5
	add_child(_ui_layer)

	var backdrop := ColorRect.new()
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.02, 0.04, 0.04, 0.62)
	_ui_layer.add_child(backdrop)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	var sm := MenuTheme.compute_safe_margin(get_viewport() if is_inside_tree() else null)
	margin.add_theme_constant_override("margin_left", int(sm.x) + 32)
	margin.add_theme_constant_override("margin_top", int(sm.y) + 18)
	margin.add_theme_constant_override("margin_right", int(sm.z) + 32)
	margin.add_theme_constant_override("margin_bottom", int(sm.w) + 18)
	_ui_layer.add_child(margin)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", MenuTheme.panel_box(Color(0.05, 0.09, 0.09, 0.94), MenuTheme.BORDER_GOLD, 14, 22, 16))
	margin.add_child(panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)

	var title := Label.new()
	title.text = "SELECT SURVIVAL WORLD"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", MenuTheme.TEXT_TITLE)
	v.add_child(title)

	var sub := Label.new()
	sub.text = "Choose an existing world to continue, or create a brand-new realm."
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 13)
	sub.add_theme_color_override("font_color", MenuTheme.TEXT_MUTED)
	v.add_child(sub)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)

	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 8)
	scroll.add_child(_list_box)

	_empty_lbl = Label.new()
	_empty_lbl.text = "No worlds created yet.\nTap CREATE NEW WORLD below to begin your survival journey!"
	_empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_empty_lbl.add_theme_font_size_override("font_size", 17)
	_empty_lbl.add_theme_color_override("font_color", MenuTheme.TEXT_MUTED)
	_empty_lbl.visible = false
	v.add_child(_empty_lbl)

	var row1 := HBoxContainer.new()
	row1.add_theme_constant_override("separation", 10)
	v.add_child(row1)

	_play_btn = Button.new()
	_play_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_play_btn.text = "PLAY SELECTED WORLD"
	MenuTheme.style_primary_button(_play_btn, 18, 50)
	_play_btn.pressed.connect(_on_play_selected)
	row1.add_child(_play_btn)

	var create_btn := Button.new()
	create_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	create_btn.text = "CREATE NEW WORLD"
	MenuTheme.style_button(create_btn, Color(0.11, 0.22, 0.24, 0.94), Color(0.45, 0.78, 0.90, 0.90), 17, 50)
	create_btn.pressed.connect(func(): _go_to("res://scenes/CreateWorld.tscn"))
	row1.add_child(create_btn)

	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 10)
	v.add_child(row2)

	_delete_btn = Button.new()
	_delete_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_delete_btn.text = "DELETE WORLD"
	MenuTheme.style_danger_button(_delete_btn, 15, 42)
	_delete_btn.pressed.connect(_open_delete_confirm)
	row2.add_child(_delete_btn)

	var back_btn := Button.new()
	back_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	back_btn.text = "BACK TO MAIN MENU"
	MenuTheme.style_button(back_btn, MenuTheme.BG_CARD, MenuTheme.BORDER_SUBTLE, 15, 42)
	back_btn.pressed.connect(func(): _go_to("res://scenes/MainMenu.tscn"))
	row2.add_child(back_btn)

	_build_delete_confirm_modal()
	_fade_curtain = MenuTheme.create_fade_curtain(_ui_layer)


func _build_delete_confirm_modal() -> void:
	_confirm_overlay = ColorRect.new()
	_confirm_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_confirm_overlay.color = Color(0.02, 0.03, 0.03, 0.86)
	_confirm_overlay.visible = false
	_ui_layer.add_child(_confirm_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_confirm_overlay.add_child(center)

	var box := PanelContainer.new()
	box.custom_minimum_size = Vector2(460, 210)
	box.add_theme_stylebox_override("panel", MenuTheme.panel_box(Color(0.09, 0.07, 0.07, 0.98), Color(0.96, 0.36, 0.32, 0.95), 14, 22, 18))
	center.add_child(box)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	box.add_child(v)

	var title := Label.new()
	title.text = "CONFIRM DELETE WORLD"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 21)
	title.add_theme_color_override("font_color", Color(1.0, 0.50, 0.45))
	v.add_child(title)

	_confirm_lbl = Label.new()
	_confirm_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_confirm_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_confirm_lbl.add_theme_font_size_override("font_size", 14)
	_confirm_lbl.text = "Are you sure you want to permanently delete this world?"
	v.add_child(_confirm_lbl)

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
	yes_btn.text = "DELETE PERMANENTLY"
	MenuTheme.style_danger_button(yes_btn, 15, 44)
	yes_btn.pressed.connect(_confirm_delete_world)
	row.add_child(yes_btn)


func refresh_list() -> void:
	if _list_box == null:
		return
	for ch in _list_box.get_children():
		ch.queue_free()

	var sess := get_node_or_null("/root/GameSession")
	if sess == null or sess.world_registry == null:
		return
	var reg: WorldRegistry = sess.world_registry as WorldRegistry
	var worlds: Array[Dictionary] = reg.list_worlds()
	var current_sel: Dictionary = sess.call("get_selected_world") as Dictionary
	_selected_id = String(current_sel.get("id", ""))

	var has_any := not worlds.is_empty()
	_empty_lbl.visible = not has_any
	_play_btn.disabled = not has_any
	_delete_btn.disabled = not has_any

	for w in worlds:
		var wid: String = String(w.get("id", ""))
		var wname: String = String(w.get("name", "Survival World"))
		var wseed: int = int(w.get("seed", 0))
		var wday: int = int(w.get("day_count", 1))
		var whero: String = String(w.get("hero_id", "Assassin"))
		var wbuilt: int = int(w.get("structures_built", 0))
		var wlast: String = WorldRegistry.format_timestamp(int(w.get("last_played", 0)))
		var is_sel := (wid == _selected_id)

		var card := Button.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.alignment = HORIZONTAL_ALIGNMENT_LEFT
		card.text = "  %s%s\n  Seed: %d  •  Day %d  •  Hero: %s  •  Built: %d  •  Last Played: %s" % [
			"★ " if is_sel else "",
			wname, wseed, wday, whero, wbuilt, wlast
		]
		if is_sel:
			MenuTheme.style_button(card, MenuTheme.BG_CARD_ACTIVE, MenuTheme.BORDER_GOLD, 15, 72)
		else:
			MenuTheme.style_button(card, MenuTheme.BG_CARD, MenuTheme.BORDER_SUBTLE, 15, 72)
		card.pressed.connect(func():
			sess.call("select_world", wid)
			refresh_list()
		)
		_list_box.add_child(card)

	if _bg != null and not current_sel.is_empty():
		_bg.set_preview_hero(String(current_sel.get("hero_id", "Assassin")))


func _on_play_selected() -> void:
	if _transitioning or _selected_id == "":
		return
	var sess := get_node_or_null("/root/GameSession")
	if sess == null:
		return
	_transitioning = true
	MenuTheme.fade_out_and_call(self, _fade_curtain, func():
		sess.call("launch_world", _selected_id)
	)


func _open_delete_confirm() -> void:
	if _selected_id == "":
		return
	var sess := get_node_or_null("/root/GameSession")
	if sess == null or sess.world_registry == null:
		return
	var w: Dictionary = (sess.world_registry as WorldRegistry).get_world(_selected_id)
	if w.is_empty():
		return
	_confirm_lbl.text = "Delete \"%s\" (Seed %d) permanently?\nThis action cannot be undone." % [
		String(w.get("name", "World")),
		int(w.get("seed", 0))
	]
	_confirm_overlay.visible = true


func _confirm_delete_world() -> void:
	_confirm_overlay.visible = false
	var sess := get_node_or_null("/root/GameSession")
	if sess == null or sess.world_registry == null or _selected_id == "":
		return
	var reg: WorldRegistry = sess.world_registry as WorldRegistry
	reg.delete_world(_selected_id)
	sess.pending_world_id = reg.selected_world_id
	refresh_list()


func _go_to(scene_path: String) -> void:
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
			if _confirm_overlay != null and _confirm_overlay.visible:
				_confirm_overlay.visible = false
			else:
				_go_to("res://scenes/MainMenu.tscn")
