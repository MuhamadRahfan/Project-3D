class_name SurvivalHUD
extends CanvasLayer

signal attack_pressed
signal interact_pressed
signal jump_pressed
signal camera_toggle_pressed
signal swap_weapon_pressed
signal hotbar_slot_selected(index: int)
signal hotbar_item_assigned(slot_index: int, item_id: String)
signal eat_pressed
signal build_campfire_pressed
signal build_shelter_pressed
signal save_requested
signal load_requested
signal new_seed_requested(new_seed: int)
signal preset_selected(preset_name: String)
signal weather_cycle_requested

var joystick: TouchJoystick = null

var _hp_bar: ProgressBar = null
var _stamina_bar: ProgressBar = null
var _hunger_bar: ProgressBar = null
var _target_hp: float = 100.0
var _target_stamina: float = 100.0
var _target_hunger: float = 100.0
var _stats_initialized: bool = false
var _weapon_row: HBoxContainer = null
var _weapon_label: Label = null
var _swap_btn: Button = null

var _hotbar_panel: PanelContainer = null
var _hotbar_slots: Array[Dictionary] = []
var _hotbar_tooltip: Label = null
var _hotbar_tooltip_timer: float = 0.0
var _hotbar_active_idx: int = -1
var _last_hotbar_state: Array = []
var _attack_btn: Button = null

var _inv_overlay: ColorRect = null
var _inv_panel: PanelContainer = null
var _inv_tween: Tween = null
var _inv_target_slot: int = 0
var _inv_target_label: Label = null
var _inv_slot_btns: Array[Button] = []
var _inv_grid: GridContainer = null

var _biome_label: Label = null
var _env_label: Label = null
var _coords_label: Label = null
var _res_panel: PanelContainer = null
var _res_label: Label = null
var _last_res_total: int = -1
var _cam_btn: Button = null
var _toast_label: Label = null
var _toast_timer: float = 0.0
var _pickup_panel: PanelContainer = null
var _pickup_label: Label = null
var _pickup_timer: float = 0.0
var _pickup_base_y: float = 154.0
var _crosshair: ColorRect = null
var _hit_flash_timer: float = 0.0
var _damage_vignette: ColorRect = null
var _damage_flash_timer: float = 0.0
var _underwater_overlay: ColorRect = null
var _target_underwater_alpha: float = 0.0
var _underwater_phase: float = 0.0

var _menu_overlay: ColorRect = null
var _menu_panel: PanelContainer = null
var _menu_tween: Tween = null
var _seed_input: LineEdit = null
var _preset_label: Label = null
var _weather_btn: Button = null
var _mute_btn: Button = null
var _world_ref: Node = null
var _ui_built: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	ensure_built()


func ensure_built() -> void:
	if _ui_built:
		return
	_ui_built = true
	_build_hud()
	_build_inventory_modal()
	_build_pause_menu()


func bind_world(world: Node) -> void:
	_world_ref = world
	if _seed_input != null and world != null and world.save_system != null:
		_seed_input.text = str(world.save_system.world_seed)
	if _preset_label != null and world != null and world.performance_manager != null:
		_preset_label.text = "Graphics Preset: " + world.performance_manager.get_preset_name()


func _build_hud() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# Fullscreen underwater immersion tint overlay (fades in smoothly when camera dips below sea level)
	_underwater_overlay = ColorRect.new()
	_underwater_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_underwater_overlay.color = Color(0.05, 0.34, 0.44, 0.0)
	_underwater_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_underwater_overlay)

	# Fullscreen damage flash overlay (subtle red tint on hit)
	_damage_vignette = ColorRect.new()
	_damage_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_damage_vignette.color = Color(0.88, 0.12, 0.10, 0.0)
	_damage_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_damage_vignette)

	# Center FPP/TPP Crosshair dot (flashes gold on manual hit!)
	_crosshair = ColorRect.new()
	_crosshair.anchor_left = 0.5
	_crosshair.anchor_right = 0.5
	_crosshair.anchor_top = 0.5
	_crosshair.anchor_bottom = 0.5
	_crosshair.offset_left = -3
	_crosshair.offset_right = 3
	_crosshair.offset_top = -3
	_crosshair.offset_bottom = 3
	_crosshair.color = Color(1.0, 1.0, 1.0, 0.85)
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_crosshair)

	# Top-left: Survival Vitals + Active Tool/Weapon + Swap (Original HUD Preserved!)
	var tl_panel := PanelContainer.new()
	tl_panel.position = Vector2(16, 14)
	tl_panel.custom_minimum_size = Vector2(280, 124)
	tl_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.06, 0.09, 0.08, 0.78), Color(0.32, 0.50, 0.38, 0.82)))
	root.add_child(tl_panel)

	var tl_v := VBoxContainer.new()
	tl_v.add_theme_constant_override("separation", 5)
	tl_panel.add_child(tl_v)

	_hp_bar = _make_bar(Color(0.86, 0.26, 0.26), 16)
	tl_v.add_child(_make_labeled_bar("HP", _hp_bar))

	_stamina_bar = _make_bar(Color(0.28, 0.78, 0.44), 13)
	tl_v.add_child(_make_labeled_bar("STM", _stamina_bar))

	_hunger_bar = _make_bar(Color(0.92, 0.64, 0.22), 13)
	tl_v.add_child(_make_labeled_bar("FOOD", _hunger_bar))

	_weapon_row = HBoxContainer.new()
	_weapon_row.add_theme_constant_override("separation", 8)
	tl_v.add_child(_weapon_row)

	_weapon_label = Label.new()
	_weapon_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_weapon_label.add_theme_font_size_override("font_size", 14)
	_weapon_label.add_theme_color_override("font_color", Color(0.92, 0.94, 0.78))
	_weapon_label.text = "Tool: Berserker Axe"
	_weapon_row.add_child(_weapon_label)

	_swap_btn = Button.new()
	_swap_btn.custom_minimum_size = Vector2(72, 26)
	_swap_btn.text = "SWAP"
	_swap_btn.add_theme_font_size_override("font_size", 13)
	_swap_btn.pressed.connect(func(): swap_weapon_pressed.emit())
	_attach_button_anim(_swap_btn)
	_weapon_row.add_child(_swap_btn)

	# Top-center: Biome, Day/Time, Weather & Coordinates
	var tc_panel := PanelContainer.new()
	tc_panel.anchor_left = 0.5
	tc_panel.anchor_right = 0.5
	tc_panel.offset_left = -205
	tc_panel.offset_right = 205
	tc_panel.offset_top = 14
	tc_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.06, 0.09, 0.08, 0.76), Color(0.45, 0.58, 0.46, 0.80)))
	root.add_child(tc_panel)

	var tc_v := VBoxContainer.new()
	tc_v.add_theme_constant_override("separation", 2)
	tc_panel.add_child(tc_v)

	_biome_label = Label.new()
	_biome_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_biome_label.add_theme_font_size_override("font_size", 19)
	_biome_label.add_theme_color_override("font_color", Color(0.96, 0.92, 0.58))
	_biome_label.text = "Grassland"
	tc_v.add_child(_biome_label)

	_env_label = Label.new()
	_env_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_env_label.add_theme_font_size_override("font_size", 14)
	_env_label.add_theme_color_override("font_color", Color(0.76, 0.90, 0.92))
	_env_label.text = "Day 1 • Day • Clear"
	tc_v.add_child(_env_label)

	_coords_label = Label.new()
	_coords_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_coords_label.add_theme_font_size_override("font_size", 12)
	_coords_label.add_theme_color_override("font_color", Color(0.72, 0.80, 0.76))
	_coords_label.text = "X: 0  Z: 0  •  Chunks: 0"
	tc_v.add_child(_coords_label)

	# Top-right: Resources + Camera Toggle + Inventory + Pause/Settings Menu
	var tr_v := VBoxContainer.new()
	tr_v.anchor_left = 1.0
	tr_v.anchor_right = 1.0
	tr_v.offset_left = -252
	tr_v.offset_right = -16
	tr_v.offset_top = 14
	tr_v.add_theme_constant_override("separation", 6)
	root.add_child(tr_v)

	_res_panel = PanelContainer.new()
	_res_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.06, 0.09, 0.08, 0.78), Color(0.46, 0.42, 0.28, 0.80)))
	tr_v.add_child(_res_panel)

	_res_label = Label.new()
	_res_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_res_label.add_theme_font_size_override("font_size", 14)
	_res_label.add_theme_color_override("font_color", Color(0.95, 0.88, 0.62))
	_res_label.text = "Wood: 6  Stone: 4\nOre: 0  Berries: 3"
	_res_panel.add_child(_res_label)

	var top_btns := HBoxContainer.new()
	top_btns.add_theme_constant_override("separation", 6)
	tr_v.add_child(top_btns)

	_cam_btn = Button.new()
	_cam_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cam_btn.custom_minimum_size = Vector2(0, 38)
	_cam_btn.text = "CAM: FPP"
	_cam_btn.add_theme_font_size_override("font_size", 13)
	_cam_btn.pressed.connect(func(): camera_toggle_pressed.emit())
	_attach_button_anim(_cam_btn)
	top_btns.add_child(_cam_btn)

	var inv_btn := Button.new()
	inv_btn.custom_minimum_size = Vector2(58, 38)
	inv_btn.text = "INV"
	inv_btn.add_theme_font_size_override("font_size", 13)
	inv_btn.pressed.connect(toggle_inventory)
	_attach_button_anim(inv_btn)
	top_btns.add_child(inv_btn)

	var menu_btn := Button.new()
	menu_btn.custom_minimum_size = Vector2(68, 38)
	menu_btn.text = "MENU"
	menu_btn.add_theme_font_size_override("font_size", 13)
	menu_btn.pressed.connect(open_menu)
	_attach_button_anim(menu_btn)
	top_btns.add_child(menu_btn)

	# Floating animated item pickup notification banner (top-right below HUD buttons)
	_pickup_panel = PanelContainer.new()
	_pickup_panel.anchor_left = 1.0
	_pickup_panel.anchor_right = 1.0
	_pickup_panel.offset_left = -252
	_pickup_panel.offset_right = -16
	_pickup_panel.offset_top = _pickup_base_y
	_pickup_panel.offset_bottom = _pickup_base_y + 34.0
	_pickup_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.10, 0.22, 0.14, 0.88), Color(0.92, 0.82, 0.34, 0.92)))
	_pickup_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pickup_panel.visible = false
	root.add_child(_pickup_panel)

	_pickup_label = Label.new()
	_pickup_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pickup_label.add_theme_font_size_override("font_size", 15)
	_pickup_label.add_theme_color_override("font_color", Color(1.0, 0.95, 0.56))
	_pickup_label.text = "+2 Wood"
	_pickup_panel.add_child(_pickup_label)

	# Transient notification toast
	_toast_label = Label.new()
	_toast_label.anchor_left = 0.5
	_toast_label.anchor_right = 0.5
	_toast_label.anchor_top = 0.20
	_toast_label.offset_left = -320
	_toast_label.offset_right = 320
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.add_theme_font_size_override("font_size", 24)
	_toast_label.add_theme_color_override("font_color", Color(1.0, 0.94, 0.52))
	_toast_label.visible = false
	root.add_child(_toast_label)

	# Bottom-left: Virtual Joystick (for Android touch)
	joystick = TouchJoystick.new()
	joystick.anchor_top = 1.0
	joystick.anchor_bottom = 1.0
	joystick.offset_left = 20
	joystick.offset_top = -270
	joystick.offset_right = 270
	joystick.offset_bottom = -20
	root.add_child(joystick)

	# Bottom-center: 9-Slot Quick Access Toolbar (Hotbar) — non-overlapping with Joystick & Action Buttons
	_hotbar_tooltip = Label.new()
	_hotbar_tooltip.anchor_left = 0.5
	_hotbar_tooltip.anchor_right = 0.5
	_hotbar_tooltip.anchor_top = 1.0
	_hotbar_tooltip.anchor_bottom = 1.0
	_hotbar_tooltip.offset_left = -260
	_hotbar_tooltip.offset_right = 240
	_hotbar_tooltip.offset_top = -114
	_hotbar_tooltip.offset_bottom = -88
	_hotbar_tooltip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hotbar_tooltip.add_theme_font_size_override("font_size", 14)
	_hotbar_tooltip.add_theme_color_override("font_color", Color(0.98, 0.94, 0.72))
	_hotbar_tooltip.add_theme_color_override("font_outline_color", Color(0.04, 0.06, 0.06, 0.92))
	_hotbar_tooltip.add_theme_constant_override("outline_size", 4)
	_hotbar_tooltip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hotbar_tooltip.visible = false
	root.add_child(_hotbar_tooltip)

	_hotbar_panel = PanelContainer.new()
	_hotbar_panel.anchor_left = 0.5
	_hotbar_panel.anchor_right = 0.5
	_hotbar_panel.anchor_top = 1.0
	_hotbar_panel.anchor_bottom = 1.0
	_hotbar_panel.offset_left = -278
	_hotbar_panel.offset_right = 254
	_hotbar_panel.offset_top = -84
	_hotbar_panel.offset_bottom = -14
	var hb_panel_sb := _panel_style(Color(0.05, 0.08, 0.08, 0.82), Color(0.38, 0.52, 0.42, 0.85))
	hb_panel_sb.content_margin_left = 7
	hb_panel_sb.content_margin_right = 7
	hb_panel_sb.content_margin_top = 5
	hb_panel_sb.content_margin_bottom = 5
	_hotbar_panel.add_theme_stylebox_override("panel", hb_panel_sb)
	root.add_child(_hotbar_panel)

	var hb_row := HBoxContainer.new()
	hb_row.alignment = BoxContainer.ALIGNMENT_CENTER
	hb_row.add_theme_constant_override("separation", 4)
	_hotbar_panel.add_child(hb_row)

	_hotbar_slots.clear()
	for i in range(9):
		var slot_idx := i
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(54, 56)
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_stylebox_override("normal", _hotbar_slot_style(false, Color(0.45, 0.55, 0.48), false))
		btn.add_theme_stylebox_override("hover", _hotbar_slot_style(false, Color(0.65, 0.76, 0.68), false))
		btn.add_theme_stylebox_override("pressed", _hotbar_slot_style(true, Color(0.96, 0.82, 0.34), false))
		btn.pressed.connect(func(): hotbar_slot_selected.emit(slot_idx))
		_attach_button_anim(btn)
		hb_row.add_child(btn)

		var icon := HotbarSlotIcon.new()
		icon.set_anchors_preset(Control.PRESET_FULL_RECT)
		icon.offset_left = 5
		icon.offset_top = 6
		icon.offset_right = -5
		icon.offset_bottom = -7
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(icon)

		var key_lbl := Label.new()
		key_lbl.position = Vector2(4, 1)
		key_lbl.text = str(i + 1)
		key_lbl.add_theme_font_size_override("font_size", 10)
		key_lbl.add_theme_color_override("font_color", Color(0.76, 0.86, 0.80, 0.86))
		key_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(key_lbl)

		var count_lbl := Label.new()
		count_lbl.anchor_left = 0.0
		count_lbl.anchor_right = 1.0
		count_lbl.anchor_top = 1.0
		count_lbl.anchor_bottom = 1.0
		count_lbl.offset_left = 2
		count_lbl.offset_right = -4
		count_lbl.offset_top = -17
		count_lbl.offset_bottom = -1
		count_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		count_lbl.add_theme_font_size_override("font_size", 11)
		count_lbl.add_theme_color_override("font_color", Color(1.0, 0.96, 0.72))
		count_lbl.add_theme_color_override("font_outline_color", Color(0.04, 0.05, 0.05, 0.95))
		count_lbl.add_theme_constant_override("outline_size", 3)
		count_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(count_lbl)

		_hotbar_slots.append({
			"btn": btn,
			"icon": icon,
			"key_lbl": key_lbl,
			"count_lbl": count_lbl,
		})

	# Bottom-right: Original Manual Action Buttons (EAT/FIRE/WALL + USE/JUMP/ATTACK Preserved!)
	var br_v := VBoxContainer.new()
	br_v.anchor_left = 1.0
	br_v.anchor_right = 1.0
	br_v.anchor_top = 1.0
	br_v.anchor_bottom = 1.0
	br_v.offset_left = -362
	br_v.offset_right = -16
	br_v.offset_top = -222
	br_v.offset_bottom = -16
	br_v.alignment = BoxContainer.ALIGNMENT_END
	br_v.add_theme_constant_override("separation", 8)
	br_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(br_v)

	var util_row := HBoxContainer.new()
	util_row.alignment = BoxContainer.ALIGNMENT_END
	util_row.add_theme_constant_override("separation", 6)
	br_v.add_child(util_row)

	var eat_btn := _make_small_btn("EAT", Color(0.24, 0.52, 0.30, 0.90))
	eat_btn.pressed.connect(func(): eat_pressed.emit())
	util_row.add_child(eat_btn)

	var fire_btn := _make_small_btn("FIRE", Color(0.72, 0.38, 0.14, 0.90))
	fire_btn.pressed.connect(func(): build_campfire_pressed.emit())
	util_row.add_child(fire_btn)

	var shelter_btn := _make_small_btn("WALL", Color(0.46, 0.34, 0.22, 0.90))
	shelter_btn.pressed.connect(func(): build_shelter_pressed.emit())
	util_row.add_child(shelter_btn)

	var main_row := HBoxContainer.new()
	main_row.alignment = BoxContainer.ALIGNMENT_END
	main_row.add_theme_constant_override("separation", 10)
	br_v.add_child(main_row)

	var interact_btn := _make_circle_btn("USE", 86, Color(0.24, 0.44, 0.54, 0.88))
	interact_btn.pressed.connect(func(): interact_pressed.emit())
	main_row.add_child(interact_btn)

	var jump_btn := _make_circle_btn("JUMP", 90, Color(0.24, 0.52, 0.38, 0.88))
	jump_btn.pressed.connect(func(): jump_pressed.emit())
	main_row.add_child(jump_btn)

	_attack_btn = _make_circle_btn("ATTACK", 112, Color(0.76, 0.24, 0.20, 0.94))
	_attack_btn.pressed.connect(func(): attack_pressed.emit())
	main_row.add_child(_attack_btn)


func _build_inventory_modal() -> void:
	_inv_overlay = ColorRect.new()
	_inv_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_inv_overlay.color = Color(0.03, 0.05, 0.06, 0.84)
	_inv_overlay.visible = false
	_inv_overlay.modulate.a = 0.0
	add_child(_inv_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_inv_overlay.add_child(center)

	_inv_panel = PanelContainer.new()
	_inv_panel.custom_minimum_size = Vector2(680, 440)
	_inv_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.07, 0.11, 0.10, 0.98), Color(0.46, 0.66, 0.48, 0.90)))
	center.add_child(_inv_panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	_inv_panel.add_child(v)

	var title := Label.new()
	title.text = "SURVIVAL INVENTORY & HOTBAR ASSIGN"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(0.98, 0.90, 0.48))
	v.add_child(title)

	_inv_target_label = Label.new()
	_inv_target_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_inv_target_label.add_theme_font_size_override("font_size", 14)
	_inv_target_label.add_theme_color_override("font_color", Color(0.78, 0.92, 0.86))
	_inv_target_label.text = "Select a Hotbar Slot (1-9) below, then tap an Item to assign:"
	v.add_child(_inv_target_label)

	var slot_row := HBoxContainer.new()
	slot_row.alignment = BoxContainer.ALIGNMENT_CENTER
	slot_row.add_theme_constant_override("separation", 6)
	v.add_child(slot_row)

	_inv_slot_btns.clear()
	for i in range(9):
		var idx := i
		var sb := Button.new()
		sb.custom_minimum_size = Vector2(56, 36)
		sb.text = "Slot %d" % (i + 1)
		sb.add_theme_font_size_override("font_size", 12)
		sb.pressed.connect(func():
			_inv_target_slot = idx
			_refresh_inventory_modal()
		)
		_attach_button_anim(sb)
		slot_row.add_child(sb)
		_inv_slot_btns.append(sb)

	_inv_grid = GridContainer.new()
	_inv_grid.columns = 4
	_inv_grid.add_theme_constant_override("h_separation", 8)
	_inv_grid.add_theme_constant_override("v_separation", 8)
	_inv_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_inv_grid)

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 12)
	v.add_child(foot)

	var clear_btn := Button.new()
	clear_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clear_btn.custom_minimum_size = Vector2(0, 42)
	clear_btn.text = "CLEAR SELECTED SLOT (EMPTY)"
	clear_btn.add_theme_font_size_override("font_size", 15)
	clear_btn.pressed.connect(func():
		hotbar_item_assigned.emit(_inv_target_slot, "")
		_refresh_inventory_modal()
	)
	_attach_button_anim(clear_btn)
	foot.add_child(clear_btn)

	var close_btn := Button.new()
	close_btn.custom_minimum_size = Vector2(180, 42)
	close_btn.text = "CLOSE [I]"
	close_btn.add_theme_font_size_override("font_size", 16)
	close_btn.pressed.connect(close_inventory)
	_attach_button_anim(close_btn)
	foot.add_child(close_btn)


func _refresh_inventory_modal() -> void:
	if _inv_grid == null:
		return
	for i in _inv_slot_btns.size():
		var sb: Button = _inv_slot_btns[i]
		var is_sel := (i == _inv_target_slot)
		sb.add_theme_stylebox_override("normal", _hotbar_slot_style(is_sel, Color(0.96, 0.82, 0.34) if is_sel else Color(0.45, 0.56, 0.50), false))
	if _inv_target_label != null:
		_inv_target_label.text = "Assigning to Hotbar Slot [%d] — Tap any item below:" % (_inv_target_slot + 1)

	for ch in _inv_grid.get_children():
		ch.queue_free()

	var catalog: Array = []
	if _world_ref != null and _world_ref.player != null and _world_ref.player.has_method("get_inventory_catalog_state"):
		catalog = _world_ref.player.get_inventory_catalog_state()
	elif not _last_hotbar_state.is_empty():
		catalog = _last_hotbar_state

	for entry_v in catalog:
		var entry: Dictionary = entry_v as Dictionary
		var item_id: String = String(entry.get("id", ""))
		if item_id == "":
			continue
		var card := Button.new()
		card.custom_minimum_size = Vector2(154, 62)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var cnt: int = int(entry.get("count", -1))
		var avail: bool = bool(entry.get("available", true))
		var accent: Color = entry.get("accent", Color(0.75, 0.82, 0.85)) as Color
		card.add_theme_stylebox_override("normal", _hotbar_slot_style(false, accent, not avail))
		card.pressed.connect(func():
			hotbar_item_assigned.emit(_inv_target_slot, item_id)
			show_toast("Assigned %s -> Slot %d" % [String(entry.get("name", item_id)), _inv_target_slot + 1])
			_refresh_inventory_modal()
		)
		_attach_button_anim(card)
		_inv_grid.add_child(card)

		var hb := HBoxContainer.new()
		hb.set_anchors_preset(Control.PRESET_FULL_RECT)
		hb.offset_left = 6
		hb.offset_right = -6
		hb.offset_top = 4
		hb.offset_bottom = -4
		hb.add_theme_constant_override("separation", 6)
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(hb)

		var ic := HotbarSlotIcon.new()
		ic.custom_minimum_size = Vector2(40, 40)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ic.set_icon(String(entry.get("icon", "")), accent, not avail)
		hb.add_child(ic)

		var txt_v := VBoxContainer.new()
		txt_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		txt_v.alignment = BoxContainer.ALIGNMENT_CENTER
		txt_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(txt_v)

		var n_lbl := Label.new()
		n_lbl.text = String(entry.get("short_name", item_id))
		n_lbl.add_theme_font_size_override("font_size", 14)
		n_lbl.add_theme_color_override("font_color", Color(0.96, 0.96, 0.88) if avail else Color(0.62, 0.65, 0.65))
		n_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		txt_v.add_child(n_lbl)

		var c_lbl := Label.new()
		c_lbl.text = ("Qty: %d" % cnt) if cnt >= 0 else "Equipped Tool"
		c_lbl.add_theme_font_size_override("font_size", 11)
		c_lbl.add_theme_color_override("font_color", Color(0.74, 0.88, 0.78))
		c_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		txt_v.add_child(c_lbl)


func open_inventory() -> void:
	if _inv_overlay == null:
		return
	if is_menu_open():
		close_menu()
	if _inv_tween != null and _inv_tween.is_valid():
		_inv_tween.kill()
	_inv_target_slot = clampi(_hotbar_active_idx if _hotbar_active_idx >= 0 else 0, 0, 8)
	_refresh_inventory_modal()
	_inv_overlay.visible = true
	_inv_overlay.modulate.a = 0.0
	if _inv_panel != null:
		_inv_panel.pivot_offset = _inv_panel.size * 0.5
		_inv_panel.scale = Vector2(0.93, 0.93)
	get_tree().paused = true
	if not (OS.has_feature("android") or OS.has_feature("ios")) and DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_inv_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_parallel(true)
	_inv_tween.tween_property(_inv_overlay, "modulate:a", 1.0, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if _inv_panel != null:
		_inv_tween.tween_property(_inv_panel, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func close_inventory() -> void:
	if _inv_overlay == null or not _inv_overlay.visible:
		return
	if _inv_tween != null and _inv_tween.is_valid():
		_inv_tween.kill()
	get_tree().paused = false
	if not (OS.has_feature("android") or OS.has_feature("ios")) and DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	_inv_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_parallel(true)
	_inv_tween.tween_property(_inv_overlay, "modulate:a", 0.0, 0.13).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	if _inv_panel != null:
		_inv_tween.tween_property(_inv_panel, "scale", Vector2(0.95, 0.95), 0.13)
	_inv_tween.chain().tween_callback(func():
		if _inv_overlay != null:
			_inv_overlay.visible = false
	)


func toggle_inventory() -> void:
	if is_inventory_open():
		close_inventory()
	else:
		open_inventory()


func is_inventory_open() -> bool:
	return _inv_overlay != null and _inv_overlay.visible


func _build_pause_menu() -> void:
	_menu_overlay = ColorRect.new()
	_menu_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu_overlay.color = Color(0.04, 0.06, 0.06, 0.86)
	_menu_overlay.visible = false
	_menu_overlay.modulate.a = 0.0
	add_child(_menu_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu_overlay.add_child(center)

	_menu_panel = PanelContainer.new()
	_menu_panel.custom_minimum_size = Vector2(560, 490)
	_menu_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.08, 0.12, 0.11, 0.98), Color(0.36, 0.56, 0.42, 0.90)))
	center.add_child(_menu_panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	_menu_panel.add_child(v)

	var title := Label.new()
	title.text = "OPEN WORLD SURVIVAL — MENU"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color(0.98, 0.90, 0.48))
	v.add_child(title)

	var hint := Label.new()
	hint.text = "PC: WASD Move • Mouse Look • 1-9 / Scroll Hotbar • I Inventory • LMB Use • E Forage • V Cam\nAndroid: Left Joystick • Right Drag Look • Tap Hotbar 1-9 • INV & Action Buttons"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 13)
	hint.add_theme_color_override("font_color", Color(0.74, 0.84, 0.78))
	v.add_child(hint)

	# World Save / Load
	var sl_row := HBoxContainer.new()
	sl_row.add_theme_constant_override("separation", 12)
	v.add_child(sl_row)

	var save_btn := Button.new()
	save_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save_btn.custom_minimum_size = Vector2(0, 46)
	save_btn.text = "SAVE WORLD"
	save_btn.add_theme_font_size_override("font_size", 17)
	save_btn.pressed.connect(func(): save_requested.emit())
	_attach_button_anim(save_btn)
	sl_row.add_child(save_btn)

	var load_btn := Button.new()
	load_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	load_btn.custom_minimum_size = Vector2(0, 46)
	load_btn.text = "LOAD WORLD"
	load_btn.add_theme_font_size_override("font_size", 17)
	load_btn.pressed.connect(func():
		close_menu()
		load_requested.emit()
	)
	_attach_button_anim(load_btn)
	sl_row.add_child(load_btn)

	# Seed selector
	var seed_row := HBoxContainer.new()
	seed_row.add_theme_constant_override("separation", 10)
	v.add_child(seed_row)

	var seed_lbl := Label.new()
	seed_lbl.text = "World Seed:"
	seed_lbl.add_theme_font_size_override("font_size", 16)
	seed_row.add_child(seed_lbl)

	_seed_input = LineEdit.new()
	_seed_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_seed_input.text = "20261203"
	seed_row.add_child(_seed_input)

	var new_w_btn := Button.new()
	new_w_btn.custom_minimum_size = Vector2(150, 40)
	new_w_btn.text = "NEW WORLD"
	new_w_btn.pressed.connect(func():
		var parsed := int(_seed_input.text.strip_edges())
		if parsed == 0:
			parsed = randi()
			_seed_input.text = str(parsed)
		close_menu()
		new_seed_requested.emit(parsed)
	)
	_attach_button_anim(new_w_btn)
	seed_row.add_child(new_w_btn)

	# Performance Preset Selector (Low / Medium / High / Ultra)
	_preset_label = Label.new()
	_preset_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_preset_label.add_theme_font_size_override("font_size", 16)
	_preset_label.text = "Graphics Preset: Medium"
	v.add_child(_preset_label)

	var p_row := HBoxContainer.new()
	p_row.add_theme_constant_override("separation", 8)
	v.add_child(p_row)
	for pname in PerformanceManager.PRESET_NAMES:
		var pb := Button.new()
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pb.custom_minimum_size = Vector2(0, 40)
		pb.text = pname
		pb.pressed.connect(func():
			_preset_label.text = "Graphics Preset: " + pname
			preset_selected.emit(pname)
		)
		_attach_button_anim(pb)
		p_row.add_child(pb)

	# Weather & Audio toggles
	var misc_row := HBoxContainer.new()
	misc_row.add_theme_constant_override("separation", 12)
	v.add_child(misc_row)

	_weather_btn = Button.new()
	_weather_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_weather_btn.custom_minimum_size = Vector2(0, 42)
	_weather_btn.text = "CYCLE WEATHER"
	_weather_btn.pressed.connect(func(): weather_cycle_requested.emit())
	_attach_button_anim(_weather_btn)
	misc_row.add_child(_weather_btn)

	_mute_btn = Button.new()
	_mute_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mute_btn.custom_minimum_size = Vector2(0, 42)
	_mute_btn.text = "AUDIO: ON"
	_mute_btn.pressed.connect(func():
		var am := get_node_or_null("/root/AudioManager")
		if am != null:
			am.set_muted(not bool(am.muted))
			_mute_btn.text = "AUDIO: OFF" if bool(am.muted) else "AUDIO: ON"
	)
	_attach_button_anim(_mute_btn)
	misc_row.add_child(_mute_btn)

	var resume_btn := Button.new()
	resume_btn.custom_minimum_size = Vector2(0, 52)
	resume_btn.text = "RESUME SURVIVAL"
	resume_btn.add_theme_font_size_override("font_size", 20)
	resume_btn.pressed.connect(close_menu)
	_attach_button_anim(resume_btn)
	v.add_child(resume_btn)


func open_menu() -> void:
	if _menu_overlay == null:
		return
	if is_inventory_open():
		close_inventory()
	if _menu_tween != null and _menu_tween.is_valid():
		_menu_tween.kill()
	_menu_overlay.visible = true
	_menu_overlay.modulate.a = 0.0
	if _menu_panel != null:
		_menu_panel.pivot_offset = _menu_panel.size * 0.5
		_menu_panel.scale = Vector2(0.92, 0.92)
	get_tree().paused = true
	if not (OS.has_feature("android") or OS.has_feature("ios")) and DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_menu_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_parallel(true)
	_menu_tween.tween_property(_menu_overlay, "modulate:a", 1.0, 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if _menu_panel != null:
		_menu_tween.tween_property(_menu_panel, "scale", Vector2.ONE, 0.20).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func close_menu() -> void:
	if _menu_overlay == null:
		return
	if _menu_tween != null and _menu_tween.is_valid():
		_menu_tween.kill()
	get_tree().paused = false
	if not (OS.has_feature("android") or OS.has_feature("ios")) and DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	_menu_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_parallel(true)
	_menu_tween.tween_property(_menu_overlay, "modulate:a", 0.0, 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	if _menu_panel != null:
		_menu_tween.tween_property(_menu_panel, "scale", Vector2(0.95, 0.95), 0.14)
	_menu_tween.chain().tween_callback(func():
		if _menu_overlay != null:
			_menu_overlay.visible = false
	)


func is_menu_open() -> bool:
	return _menu_overlay != null and _menu_overlay.visible


func set_stats(hp: float, max_hp: float, stam: float, max_stam: float, hung: float) -> void:
	_hp_bar.max_value = maxf(1.0, max_hp)
	_stamina_bar.max_value = maxf(1.0, max_stam)
	_hunger_bar.max_value = 100.0
	_target_hp = clampf(hp, 0.0, _hp_bar.max_value)
	_target_stamina = clampf(stam, 0.0, _stamina_bar.max_value)
	_target_hunger = clampf(hung, 0.0, 100.0)
	if not _stats_initialized:
		_stats_initialized = true
		_hp_bar.value = _target_hp
		_stamina_bar.value = _target_stamina
		_hunger_bar.value = _target_hunger


func set_inventory(w: int, s: int, o: int, b: int) -> void:
	_res_label.text = "Wood: %d  Stone: %d\nOre: %d  Berries: %d" % [w, s, o, b]
	var total := w + s + o + b
	if _last_res_total >= 0 and total != _last_res_total and _res_panel != null and is_inside_tree():
		_res_panel.pivot_offset = _res_panel.size * 0.5
		var tw := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_property(_res_panel, "scale", Vector2(1.09, 1.09), 0.09).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(_res_panel, "modulate", Color(1.22, 1.15, 0.85, 1.0), 0.09)
		tw.tween_property(_res_panel, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_SINE)
		tw.parallel().tween_property(_res_panel, "modulate", Color.WHITE, 0.16)
	_last_res_total = total


func set_loadout(active_name: String, backup_name: String) -> void:
	if _weapon_label != null:
		_weapon_label.text = "Item: " + active_name
	if _swap_btn != null:
		_swap_btn.text = "SWAP" if backup_name == "" else backup_name.left(6).to_upper()
	if _weapon_row != null and is_inside_tree():
		_weapon_row.modulate = Color(1.0, 1.0, 1.0, 0.45)
		var tw := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_property(_weapon_row, "modulate", Color.WHITE, 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func set_hotbar_state(active_index: int, slots_state: Array) -> void:
	_last_hotbar_state = slots_state
	var slot_changed := (active_index != _hotbar_active_idx)
	_hotbar_active_idx = active_index

	for i in mini(_hotbar_slots.size(), slots_state.size()):
		var ui: Dictionary = _hotbar_slots[i]
		var entry: Dictionary = slots_state[i] as Dictionary
		var btn: Button = ui["btn"]
		var icon: HotbarSlotIcon = ui["icon"]
		var count_lbl: Label = ui["count_lbl"]
		var key_lbl: Label = ui["key_lbl"]

		var is_active := (i == active_index)
		var is_empty := (String(entry.get("kind", "empty")) == "empty")
		var avail: bool = bool(entry.get("available", true))
		var accent: Color = entry.get("accent", Color(0.60, 0.72, 0.64)) as Color
		var cnt: int = int(entry.get("count", -1))

		icon.set_icon(String(entry.get("icon", "")), accent, (not avail) or is_empty)
		if cnt >= 0:
			count_lbl.text = str(cnt)
			count_lbl.add_theme_color_override("font_color", Color(1.0, 0.96, 0.72) if cnt > 0 else Color(0.65, 0.44, 0.44))
		else:
			count_lbl.text = ""

		key_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.42) if is_active else Color(0.72, 0.82, 0.76, 0.80))
		btn.add_theme_stylebox_override("normal", _hotbar_slot_style(is_active, accent, (not avail) or is_empty))
		btn.add_theme_stylebox_override("hover", _hotbar_slot_style(is_active, accent.lightened(0.15), (not avail) or is_empty))

		if slot_changed and is_active and is_inside_tree():
			btn.pivot_offset = btn.size * 0.5
			var tw := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
			tw.tween_property(btn, "scale", Vector2(1.13, 1.13), 0.09).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_property(btn, "scale", Vector2(1.05, 1.05), 0.12).set_trans(Tween.TRANS_SINE)
		elif not is_active:
			btn.scale = Vector2.ONE

	if active_index >= 0 and active_index < slots_state.size():
		var active_entry: Dictionary = slots_state[active_index] as Dictionary
		if _attack_btn != null:
			_attack_btn.text = String(active_entry.get("action_label", "ATTACK"))
		if slot_changed and _hotbar_tooltip != null:
			var nm: String = String(active_entry.get("name", "Empty Slot"))
			var desc: String = String(active_entry.get("desc", ""))
			_hotbar_tooltip.text = "%s  •  %s" % [nm, desc] if desc != "" else nm
			_hotbar_tooltip.visible = true
			_hotbar_tooltip.modulate.a = 1.0
			_hotbar_tooltip_timer = 2.2


func set_underwater_depth(depth: float) -> void:
	if depth > 0.0:
		_target_underwater_alpha = clampf(0.24 + depth * 0.14, 0.24, 0.48)
	else:
		_target_underwater_alpha = 0.0


func set_camera_mode(m_name: String) -> void:
	_cam_btn.text = "CAM: " + m_name


func set_biome(b_name: String) -> void:
	_biome_label.text = b_name


func show_toast(msg: String) -> void:
	_toast_label.text = msg
	_toast_label.visible = true
	_toast_label.modulate.a = 1.0
	_toast_timer = 2.6


func show_pickup_notice(item_text: String) -> void:
	if _pickup_panel == null or _pickup_label == null:
		return
	_pickup_label.text = "✦ " + item_text
	_pickup_panel.visible = true
	_pickup_panel.modulate.a = 1.0
	_pickup_panel.offset_top = _pickup_base_y + 14.0
	_pickup_panel.offset_bottom = _pickup_base_y + 48.0
	_pickup_timer = 1.85
	if is_inside_tree():
		_pickup_panel.pivot_offset = _pickup_panel.size * 0.5
		_pickup_panel.scale = Vector2(0.88, 0.88)
		var tw := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_parallel(true)
		tw.tween_property(_pickup_panel, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(_pickup_panel, "offset_top", _pickup_base_y, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(_pickup_panel, "offset_bottom", _pickup_base_y + 34.0, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func flash_hitmarker(heavy: bool = false) -> void:
	_hit_flash_timer = 0.22 if heavy else 0.14
	if _crosshair != null:
		var r := 6 if heavy else 5
		_crosshair.offset_left = -r
		_crosshair.offset_right = r
		_crosshair.offset_top = -r
		_crosshair.offset_bottom = r
		_crosshair.color = Color(1.0, 0.78, 0.20, 1.0) if heavy else Color(1.0, 0.94, 0.45, 0.96)


func flash_damage() -> void:
	_damage_flash_timer = 0.36
	if _damage_vignette != null:
		_damage_vignette.color.a = 0.34


func _process(delta: float) -> void:
	# Smooth animated transitions for HP, Stamina, and Food bars
	var bar_t := minf(1.0, delta * 9.0)
	if _hp_bar != null:
		_hp_bar.value = lerpf(_hp_bar.value, _target_hp, bar_t)
	if _stamina_bar != null:
		_stamina_bar.value = lerpf(_stamina_bar.value, _target_stamina, bar_t)
	if _hunger_bar != null:
		_hunger_bar.value = lerpf(_hunger_bar.value, _target_hunger, bar_t)

	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer < 0.45 and _toast_label != null:
			_toast_label.modulate.a = clampf(_toast_timer / 0.45, 0.0, 1.0)
		if _toast_timer <= 0.0:
			_toast_label.visible = false

	if _hotbar_tooltip_timer > 0.0:
		_hotbar_tooltip_timer -= delta
		if _hotbar_tooltip_timer < 0.45 and _hotbar_tooltip != null:
			_hotbar_tooltip.modulate.a = clampf(_hotbar_tooltip_timer / 0.45, 0.0, 1.0)
		if _hotbar_tooltip_timer <= 0.0 and _hotbar_tooltip != null:
			_hotbar_tooltip.visible = false

	if _pickup_timer > 0.0:
		_pickup_timer -= delta
		if _pickup_timer < 0.40 and _pickup_panel != null:
			_pickup_panel.modulate.a = clampf(_pickup_timer / 0.40, 0.0, 1.0)
		if _pickup_timer <= 0.0 and _pickup_panel != null:
			_pickup_panel.visible = false

	if _hit_flash_timer > 0.0:
		_hit_flash_timer -= delta
		if _hit_flash_timer <= 0.0 and _crosshair != null:
			_crosshair.offset_left = -3
			_crosshair.offset_right = 3
			_crosshair.offset_top = -3
			_crosshair.offset_bottom = 3
			_crosshair.color = Color(1.0, 1.0, 1.0, 0.85)

	if _damage_flash_timer > 0.0:
		_damage_flash_timer = maxf(0.0, _damage_flash_timer - delta)
		if _damage_vignette != null:
			_damage_vignette.color.a = (_damage_flash_timer / 0.36) * 0.34

	if _underwater_overlay != null:
		_underwater_phase += delta * 2.2
		var pulse := sin(_underwater_phase) * 0.025 if _target_underwater_alpha > 0.01 else 0.0
		var next_a := lerpf(_underwater_overlay.color.a, maxf(0.0, _target_underwater_alpha + pulse), minf(1.0, delta * 7.5))
		_underwater_overlay.color.a = next_a

	if _world_ref != null and _world_ref.player != null:
		var p: Vector3 = _world_ref.player.global_position
		var chunks: int = int(_world_ref.chunk_manager.get_active_chunk_count()) if _world_ref.chunk_manager != null else 0
		_coords_label.text = "X: %d  Y: %d  Z: %d  •  Chunks: %d" % [roundi(p.x), roundi(p.y), roundi(p.z), chunks]
		if _world_ref.environment_manager != null:
			var em: EnvironmentManager = _world_ref.environment_manager as EnvironmentManager
			var wn: String = em.weather_manager.get_weather_name() if em.weather_manager != null else "Clear"
			_env_label.text = "Day %d  •  %s  •  %s" % [em.day_count, em.get_time_phase(), wn]


func _attach_button_anim(btn: Button) -> void:
	btn.button_down.connect(func():
		if not is_inside_tree():
			return
		btn.pivot_offset = btn.size * 0.5
		var tw := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_property(btn, "scale", Vector2(0.91, 0.91), 0.06).set_trans(Tween.TRANS_SINE)
	)
	btn.button_up.connect(func():
		if not is_inside_tree():
			return
		btn.pivot_offset = btn.size * 0.5
		var tw := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_property(btn, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	)


func _hotbar_slot_style(is_active: bool, accent: Color, dimmed: bool) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	if is_active:
		sb.bg_color = Color(0.14, 0.22, 0.18, 0.94)
		sb.border_color = Color(0.98, 0.84, 0.34, 0.98)
		sb.set_border_width_all(3)
	else:
		sb.bg_color = Color(0.08, 0.12, 0.11, 0.66 if dimmed else 0.86)
		sb.border_color = Color(accent.r * 0.65, accent.g * 0.65, accent.b * 0.65, 0.42 if dimmed else 0.72)
		sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	return sb


func _make_bar(col: Color, h: int) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.custom_minimum_size = Vector2(180, h)
	bar.show_percentage = false
	var fill := StyleBoxFlat.new()
	fill.bg_color = col
	fill.set_corner_radius_all(4)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.14, 0.15, 0.16, 0.90)
	bg.set_corner_radius_all(4)
	bar.add_theme_stylebox_override("fill", fill)
	bar.add_theme_stylebox_override("background", bg)
	return bar


func _make_labeled_bar(tag: String, bar: ProgressBar) -> HBoxContainer:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	var lbl := Label.new()
	lbl.custom_minimum_size = Vector2(44, 0)
	lbl.text = tag
	lbl.add_theme_font_size_override("font_size", 13)
	hb.add_child(lbl)
	hb.add_child(bar)
	return hb


func _make_circle_btn(label_txt: String, sz: int, col: Color) -> Button:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(sz, sz)
	btn.text = label_txt
	btn.add_theme_font_size_override("font_size", 17 if sz >= 105 else 15)
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.border_color = Color(0.92, 0.96, 0.92, 0.65)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(sz / 2)
	btn.add_theme_stylebox_override("normal", sb)
	var sbp := sb.duplicate() as StyleBoxFlat
	sbp.bg_color = col.lightened(0.18)
	btn.add_theme_stylebox_override("pressed", sbp)
	_attach_button_anim(btn)
	return btn


func _make_small_btn(label_txt: String, col: Color) -> Button:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(72, 36)
	btn.text = label_txt
	btn.add_theme_font_size_override("font_size", 13)
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.border_color = Color(0.92, 0.96, 0.90, 0.60)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	btn.add_theme_stylebox_override("normal", sb)
	_attach_button_anim(btn)
	return btn


func _panel_style(bg_col: Color, border_col: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.border_color = border_col
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb
