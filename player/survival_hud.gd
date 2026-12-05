class_name SurvivalHUD
extends CanvasLayer

signal attack_pressed
signal interact_pressed
signal jump_pressed
signal sprint_held_changed(is_held: bool)
signal touch_look_dragged(relative_delta: Vector2)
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
signal control_settings_changed(settings: ControlSettings)
signal return_to_menu_requested
signal skill_1_pressed
signal skill_2_pressed
signal skill_3_pressed
signal heavy_attack_pressed
signal lock_on_pressed
signal rpg_menu_requested

var joystick: TouchJoystick = null
var touch_look_pad: TouchLookPad = null
var control_settings: ControlSettings = null

var _root: Control = null
var _touch_layer: Control = null
var _touch_buttons: Dictionary = {} # control_id -> ModernTouchButton
var _attack_btn: ModernTouchButton = null
var _heavy_btn: ModernTouchButton = null
var _jump_btn: ModernTouchButton = null
var _interact_btn: ModernTouchButton = null
var _sprint_btn: ModernTouchButton = null
var _eat_btn: ModernTouchButton = null
var _fire_btn: ModernTouchButton = null
var _wall_btn: ModernTouchButton = null
var _lock_btn: ModernTouchButton = null
var _lock_reticle: PanelContainer = null
var _lock_label: Label = null

var _tl_panel: PanelContainer = null
var _tc_panel: PanelContainer = null
var _tr_v: VBoxContainer = null
var _quest_panel: PanelContainer = null
var _quest_title_lbl: Label = null
var _quest_detail_lbl: Label = null
var _boss_panel: PanelContainer = null
var _boss_name_lbl: Label = null
var _boss_bar: ProgressBar = null

var _hp_bar: ProgressBar = null
var _stamina_bar: ProgressBar = null
var _hunger_bar: ProgressBar = null
var _target_hp: float = 100.0
var _target_stamina: float = 100.0
var _target_hunger: float = 100.0
var _stats_initialized: bool = false
var _rpg_mode_bars: bool = false
var _rpg_level: int = 1
var _rpg_gold: int = 0
var _rpg_potions: int = 0
var _rpg_sp: int = 0
var _last_inv_counts: Vector4i = Vector4i(0, 0, 0, 0)
var _level_badge: Label = null
var _rpg_btn: Button = null
var _weapon_row: HBoxContainer = null
var _weapon_label: Label = null
var _swap_btn: Button = null

var _hotbar_panel: PanelContainer = null
var _hotbar_slots: Array[Dictionary] = []
var _hotbar_tooltip: Label = null
var _hotbar_tooltip_timer: float = 0.0
var _hotbar_active_idx: int = -1
var _last_hotbar_state: Array = []

var _inv_overlay: ColorRect = null
var _inv_panel: PanelContainer = null
var _inv_tween: Tween = null
var _inv_target_slot: int = 0
var _inv_target_label: Label = null
var _inv_slot_btns: Array[Button] = []
var _inv_grid: GridContainer = null

var _ctrl_overlay: ColorRect = null
var _ctrl_panel: PanelContainer = null
var _ctrl_tween: Tween = null
var _joy_sens_slider: HSlider = null
var _joy_sens_val: Label = null
var _cam_sens_slider: HSlider = null
var _cam_sens_val: Label = null
var _btn_size_slider: HSlider = null
var _btn_size_val: Label = null
var _btn_op_slider: HSlider = null
var _btn_op_val: Label = null
var _inv_y_btn: Button = null
var _inv_x_btn: Button = null
var _sprint_mode_btn: Button = null
var _touch_vis_btn: Button = null
var _syncing_ctrl_ui: bool = false

var _layout_editor_bar: PanelContainer = null
var _layout_safe_frame: ReferenceRect = null
var _is_layout_editing: bool = false
var _layout_backup: Dictionary = {}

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

var _safe_rect: Rect2 = Rect2(0.0, 0.0, 1280.0, 720.0)
var _ui_scale: float = 1.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if control_settings == null:
		control_settings = ControlSettings.new()
	ensure_built()
	if get_viewport() != null and not get_viewport().size_changed.is_connected(_on_viewport_resized):
		get_viewport().size_changed.connect(_on_viewport_resized)
	apply_control_settings(control_settings)


func ensure_built() -> void:
	if _ui_built:
		return
	_ui_built = true
	if control_settings == null:
		control_settings = ControlSettings.new()
	_build_hud()
	_build_inventory_modal()
	_build_pause_menu()
	_build_control_settings_modal()
	_build_layout_editor_ui()
	recompute_layout()


func bind_world(world: Node) -> void:
	_world_ref = world
	if _seed_input != null and world != null and world.save_system != null:
		_seed_input.text = str(world.save_system.world_seed)
	if _preset_label != null and world != null and world.performance_manager != null:
		_preset_label.text = "Graphics Preset: " + world.performance_manager.get_preset_name()


func bind_control_settings(settings: ControlSettings) -> void:
	if settings == null:
		return
	control_settings = settings
	ensure_built()
	apply_control_settings(control_settings)


func apply_control_settings(settings: ControlSettings = null) -> void:
	if settings != null:
		control_settings = settings
	if control_settings == null:
		return
	ensure_built()

	var show_touch := control_settings.should_show_touch_controls()
	if _touch_layer != null:
		_touch_layer.visible = show_touch or _is_layout_editing
	if touch_look_pad != null:
		touch_look_pad.enabled = show_touch and not _is_layout_editing
		touch_look_pad.visible = show_touch or _is_layout_editing

	var eff_btn_scale := control_settings.button_size * _ui_scale
	if joystick != null:
		joystick.set_appearance(eff_btn_scale, control_settings.button_opacity, control_settings.joystick_sensitivity)
		joystick.auto_sprint_enabled = (control_settings.sprint_mode == ControlSettings.SprintMode.AUTO_PUSH)

	var allow_mouse := (control_settings.touch_controls_mode == ControlSettings.TouchControlsMode.ALWAYS_SHOW)
	for cid in _touch_buttons.keys():
		var btn: ModernTouchButton = _touch_buttons[cid] as ModernTouchButton
		btn.set_appearance(eff_btn_scale, control_settings.button_opacity)
		btn.allow_mouse_click = allow_mouse

	recompute_layout()
	_sync_control_settings_widgets()


func _on_viewport_resized() -> void:
	recompute_layout()


func get_safe_rect() -> Rect2:
	return _safe_rect


func get_ui_scale() -> float:
	return _ui_scale


func get_touch_button(control_id: String) -> ModernTouchButton:
	if _touch_buttons.has(control_id):
		return _touch_buttons[control_id] as ModernTouchButton
	return null


func _compute_safe_area(vp_size: Vector2) -> Rect2:
	var pad_x := 10.0
	var pad_y := 8.0
	var safe := Rect2(pad_x, pad_y, maxf(320.0, vp_size.x - pad_x * 2.0), maxf(240.0, vp_size.y - pad_y * 2.0))
	if DisplayServer.get_name() == "headless":
		return safe
	var win_size := Vector2(DisplayServer.window_get_size())
	var raw_safe: Rect2i = DisplayServer.get_display_safe_area()
	if win_size.x > 10.0 and win_size.y > 10.0 and raw_safe.size.x > 10 and raw_safe.size.y > 10:
		var sx := vp_size.x / win_size.x
		var sy := vp_size.y / win_size.y
		var left := clampf(float(raw_safe.position.x) * sx, 0.0, vp_size.x * 0.14)
		var top := clampf(float(raw_safe.position.y) * sy, 0.0, vp_size.y * 0.14)
		var right := clampf(float(raw_safe.end.x) * sx, vp_size.x * 0.86, vp_size.x)
		var bottom := clampf(float(raw_safe.end.y) * sy, vp_size.y * 0.86, vp_size.y)
		safe = Rect2(
			maxf(pad_x, left + 6.0),
			maxf(pad_y, top + 6.0),
			maxf(320.0, right - left - 12.0),
			maxf(240.0, bottom - top - 12.0)
		)
	return safe


func recompute_layout(override_vp_size: Vector2 = Vector2.ZERO) -> void:
	if not _ui_built:
		return
	var vp_size := override_vp_size
	if vp_size.x <= 1.0 or vp_size.y <= 1.0:
		if is_inside_tree() and get_viewport() != null:
			vp_size = get_viewport().get_visible_rect().size
		if vp_size.x <= 1.0 or vp_size.y <= 1.0:
			vp_size = Vector2(1280.0, 720.0)

	_safe_rect = _compute_safe_area(vp_size)
	# Automatic responsive scaling across phone/tablet/desktop resolutions
	var scale_h := _safe_rect.size.y / 704.0
	var scale_w := _safe_rect.size.x / 1240.0
	_ui_scale = clampf(minf(scale_h, maxf(0.84, scale_w)), 0.78, 1.18)

	# Position top HUD panels strictly inside safe area (never clipped by notches/cutouts)
	if _tl_panel != null:
		_tl_panel.position = Vector2(_safe_rect.position.x + 6.0, _safe_rect.position.y + 6.0)
	if _quest_panel != null:
		_quest_panel.anchor_left = 0.0
		_quest_panel.anchor_right = 0.0
		_quest_panel.offset_left = _safe_rect.position.x + 6.0
		_quest_panel.offset_right = _safe_rect.position.x + 282.0
		_quest_panel.offset_top = _safe_rect.position.y + 134.0
	if _tc_panel != null:
		var tc_w := minf(390.0, _safe_rect.size.x * 0.34)
		_tc_panel.anchor_left = 0.0
		_tc_panel.anchor_right = 0.0
		_tc_panel.offset_left = _safe_rect.position.x + (_safe_rect.size.x - tc_w) * 0.5
		_tc_panel.offset_right = _tc_panel.offset_left + tc_w
		_tc_panel.offset_top = _safe_rect.position.y + 6.0
	if _boss_panel != null:
		var boss_w := minf(440.0, _safe_rect.size.x * 0.42)
		_boss_panel.anchor_left = 0.0
		_boss_panel.anchor_right = 0.0
		_boss_panel.offset_left = _safe_rect.position.x + (_safe_rect.size.x - boss_w) * 0.5
		_boss_panel.offset_right = _boss_panel.offset_left + boss_w
		_boss_panel.offset_top = _safe_rect.position.y + 92.0
	if _tr_v != null:
		var tr_w := 272.0
		_tr_v.anchor_left = 0.0
		_tr_v.anchor_right = 0.0
		_tr_v.offset_left = _safe_rect.end.x - tr_w - 6.0
		_tr_v.offset_right = _safe_rect.end.x - 6.0
		_tr_v.offset_top = _safe_rect.position.y + 6.0
	if _pickup_panel != null:
		var tr_w := 272.0
		_pickup_base_y = _safe_rect.position.y + 136.0
		_pickup_panel.anchor_left = 0.0
		_pickup_panel.anchor_right = 0.0
		_pickup_panel.offset_left = _safe_rect.end.x - tr_w - 6.0
		_pickup_panel.offset_right = _safe_rect.end.x - 6.0
		if _pickup_timer <= 0.0:
			_pickup_panel.offset_top = _pickup_base_y
			_pickup_panel.offset_bottom = _pickup_base_y + 34.0

	# Responsive 9-Slot Hotbar centered cleanly inside bottom safe area
	if _hotbar_panel != null:
		var max_hb_w := _safe_rect.size.x * 0.44
		var slot_w := clampf((max_hb_w - 46.0) / 9.0, 42.0, 54.0)
		var slot_h := clampf(slot_w * 1.04, 44.0, 56.0)
		for ui in _hotbar_slots:
			var b: Button = ui["btn"] as Button
			b.custom_minimum_size = Vector2(slot_w, slot_h)
		var total_w := slot_w * 9.0 + 4.0 * 8.0 + 16.0
		var total_h := slot_h + 12.0
		var hb_left := _safe_rect.position.x + (_safe_rect.size.x - total_w) * 0.5
		var hb_bottom := _safe_rect.end.y - 6.0
		_hotbar_panel.anchor_left = 0.0
		_hotbar_panel.anchor_right = 0.0
		_hotbar_panel.anchor_top = 0.0
		_hotbar_panel.anchor_bottom = 0.0
		_hotbar_panel.offset_left = hb_left
		_hotbar_panel.offset_right = hb_left + total_w
		_hotbar_panel.offset_top = hb_bottom - total_h
		_hotbar_panel.offset_bottom = hb_bottom

		if _hotbar_tooltip != null:
			_hotbar_tooltip.anchor_left = 0.0
			_hotbar_tooltip.anchor_right = 0.0
			_hotbar_tooltip.anchor_top = 0.0
			_hotbar_tooltip.anchor_bottom = 0.0
			_hotbar_tooltip.offset_left = hb_left - 20.0
			_hotbar_tooltip.offset_right = hb_left + total_w + 20.0
			_hotbar_tooltip.offset_top = hb_bottom - total_h - 30.0
			_hotbar_tooltip.offset_bottom = hb_bottom - total_h - 4.0

	# Position Joystick & Modern Touch Buttons using normalized safe-area coordinates
	var eff_btn_scale := (control_settings.button_size if control_settings != null else 1.0) * _ui_scale
	var top_vitals_guard := _safe_rect.position.y + 148.0

	if joystick != null and control_settings != null:
		joystick.set_appearance(eff_btn_scale, control_settings.button_opacity, control_settings.joystick_sensitivity)
		joystick.safe_rect_px = _safe_rect
		joystick.top_margin_px = top_vitals_guard
		var j_norm := control_settings.get_control_pos("joystick")
		var j_center := _norm_to_safe_point(j_norm, joystick.get_effective_radius() + 8.0, top_vitals_guard)
		joystick.set_center_position(j_center)

	if control_settings != null:
		for cid in _touch_buttons.keys():
			var btn: ModernTouchButton = _touch_buttons[cid] as ModernTouchButton
			btn.set_appearance(eff_btn_scale, control_settings.button_opacity)
			var norm := control_settings.get_control_pos(String(cid))
			var b_center := _norm_to_safe_point(norm, btn.get_radius() + 6.0, top_vitals_guard)
			btn.set_center_position(b_center)

	if touch_look_pad != null:
		touch_look_pad.top_margin_px = _safe_rect.position.y + 92.0

	if _layout_safe_frame != null:
		_layout_safe_frame.position = _safe_rect.position
		_layout_safe_frame.size = _safe_rect.size


func _norm_to_safe_point(norm: Vector2, margin: float, min_top_y: float) -> Vector2:
	var px := _safe_rect.position.x + norm.x * _safe_rect.size.x
	var py := _safe_rect.position.y + norm.y * _safe_rect.size.y
	var min_x := _safe_rect.position.x + margin
	var max_x := maxf(min_x, _safe_rect.end.x - margin)
	var min_y := maxf(_safe_rect.position.y + margin, min_top_y)
	var max_y := maxf(min_y, _safe_rect.end.y - margin)
	return Vector2(clampf(px, min_x, max_x), clampf(py, min_y, max_y))


func _screen_point_to_norm(pt: Vector2) -> Vector2:
	if _safe_rect.size.x <= 1.0 or _safe_rect.size.y <= 1.0:
		return Vector2(0.5, 0.5)
	var nx := clampf((pt.x - _safe_rect.position.x) / _safe_rect.size.x, 0.04, 0.96)
	var ny := clampf((pt.y - _safe_rect.position.y) / _safe_rect.size.y, 0.22, 0.94)
	return Vector2(nx, ny)


func _on_control_layout_dragged(control_id: String, new_center_screen: Vector2) -> void:
	if not _is_layout_editing or control_settings == null:
		return
	var norm := _screen_point_to_norm(new_center_screen)
	control_settings.set_control_pos(control_id, norm, false)
	recompute_layout()


func _build_hud() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	# Fullscreen underwater immersion tint overlay
	_underwater_overlay = ColorRect.new()
	_underwater_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_underwater_overlay.color = Color(0.05, 0.34, 0.44, 0.0)
	_underwater_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_underwater_overlay)

	# Fullscreen damage flash overlay
	_damage_vignette = ColorRect.new()
	_damage_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_damage_vignette.color = Color(0.88, 0.12, 0.10, 0.0)
	_damage_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_damage_vignette)

	# Dedicated Touch Controls Layer (behind top HUD panels & modals, isolated on PC)
	_touch_layer = Control.new()
	_touch_layer.name = "MobileTouchLayer"
	_touch_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_touch_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_touch_layer)

	# Right-side Camera Swipe Area
	touch_look_pad = TouchLookPad.new()
	touch_look_pad.name = "CameraLookPad"
	touch_look_pad.look_dragged.connect(func(rel: Vector2): touch_look_dragged.emit(rel))
	_touch_layer.add_child(touch_look_pad)

	# Left-side Modern Dynamic Virtual Joystick
	joystick = TouchJoystick.new()
	joystick.name = "VirtualJoystick"
	joystick.layout_dragged.connect(_on_control_layout_dragged)
	_touch_layer.add_child(joystick)

	# Left-side Sprint Circular Button
	_sprint_btn = _create_touch_button("sprint", "RUN", "sprint", Color(0.28, 0.78, 0.92), 66.0)
	_sprint_btn.held_changed.connect(func(held: bool): sprint_held_changed.emit(held))

	# Right-side Ergonomic Primary Circular Action Buttons
	_attack_btn = _create_touch_button("attack", "LIGHT", "attack", Color(0.90, 0.30, 0.24), 100.0)
	_attack_btn.pressed.connect(func(): attack_pressed.emit())

	_heavy_btn = _create_touch_button("heavy", "HEAVY", "attack", Color(0.76, 0.20, 0.16), 68.0)
	_heavy_btn.pressed.connect(func(): heavy_attack_pressed.emit())

	_jump_btn = _create_touch_button("jump", "JUMP", "jump", Color(0.28, 0.80, 0.52), 76.0)
	_jump_btn.pressed.connect(func(): jump_pressed.emit())

	_interact_btn = _create_touch_button("interact", "USE", "interact", Color(0.30, 0.68, 0.92), 74.0)
	_interact_btn.pressed.connect(func(): interact_pressed.emit())

	# Right-side Compact Circular Action RPG Skill & Potion Shortcuts (keep control_ids "eat"/"fire"/"wall" for saved layout compatibility!)
	_eat_btn = _create_touch_button("eat", "HEAL", "eat", Color(0.32, 0.82, 0.46), 56.0)
	_eat_btn.pressed.connect(func(): eat_pressed.emit())

	_fire_btn = _create_touch_button("fire", "CLEAVE", "attack", Color(0.95, 0.56, 0.22), 56.0)
	_fire_btn.pressed.connect(func(): skill_1_pressed.emit())

	_wall_btn = _create_touch_button("wall", "ROLL", "sprint", Color(0.34, 0.72, 0.96), 56.0)
	_wall_btn.pressed.connect(func(): skill_3_pressed.emit())

	_lock_btn = _create_touch_button("lock", "LOCK", "interact", Color(0.86, 0.72, 0.30), 52.0)
	_lock_btn.pressed.connect(func(): lock_on_pressed.emit())

	# Soulslike Lock-On Reticle Overlay (tracks locked target in 3D->2D screen space)
	_lock_reticle = PanelContainer.new()
	_lock_reticle.size = Vector2(30, 30)
	_lock_reticle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lock_reticle.visible = false
	var lsb := StyleBoxFlat.new()
	lsb.bg_color = Color(0.98, 0.84, 0.32, 0.22)
	lsb.border_color = Color(1.0, 0.90, 0.36, 0.96)
	lsb.set_border_width_all(3)
	lsb.set_corner_radius_all(15)
	_lock_reticle.add_theme_stylebox_override("panel", lsb)
	_root.add_child(_lock_reticle)

	_lock_label = Label.new()
	_lock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lock_label.position = Vector2(-65, -24)
	_lock_label.custom_minimum_size = Vector2(160, 20)
	_lock_label.add_theme_font_size_override("font_size", 12)
	_lock_label.add_theme_color_override("font_color", Color(1.0, 0.90, 0.42))
	_lock_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lock_reticle.add_child(_lock_label)

	# Center FPP/TPP Crosshair dot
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
	_root.add_child(_crosshair)

	# Top-left: Hero Vitals (HP, Stamina, EXP) + Level Badge + Active Weapon + Swap
	_tl_panel = PanelContainer.new()
	_tl_panel.position = Vector2(16, 14)
	_tl_panel.custom_minimum_size = Vector2(276, 122)
	_tl_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.06, 0.09, 0.08, 0.78), Color(0.38, 0.56, 0.42, 0.84)))
	_root.add_child(_tl_panel)

	var tl_v := VBoxContainer.new()
	tl_v.add_theme_constant_override("separation", 5)
	_tl_panel.add_child(tl_v)

	_hp_bar = _make_bar(Color(0.86, 0.26, 0.26), 16)
	tl_v.add_child(_make_labeled_bar("HP", _hp_bar))

	_stamina_bar = _make_bar(Color(0.28, 0.78, 0.44), 13)
	tl_v.add_child(_make_labeled_bar("STM", _stamina_bar))

	_hunger_bar = _make_bar(Color(0.76, 0.54, 0.96), 13)
	tl_v.add_child(_make_labeled_bar("EXP", _hunger_bar))

	_weapon_row = HBoxContainer.new()
	_weapon_row.add_theme_constant_override("separation", 6)
	tl_v.add_child(_weapon_row)

	_level_badge = Label.new()
	_level_badge.text = "Lv.1"
	_level_badge.add_theme_font_size_override("font_size", 14)
	_level_badge.add_theme_color_override("font_color", Color(0.98, 0.86, 0.40))
	_weapon_row.add_child(_level_badge)

	_weapon_label = Label.new()
	_weapon_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_weapon_label.clip_text = true
	_weapon_label.add_theme_font_size_override("font_size", 13)
	_weapon_label.add_theme_color_override("font_color", Color(0.92, 0.94, 0.78))
	_weapon_label.text = "Item: Bare Hands"
	_weapon_row.add_child(_weapon_label)

	_swap_btn = Button.new()
	_swap_btn.custom_minimum_size = Vector2(64, 26)
	_swap_btn.focus_mode = Control.FOCUS_NONE
	_swap_btn.text = "SWAP"
	_swap_btn.add_theme_font_size_override("font_size", 12)
	_swap_btn.pressed.connect(func(): swap_weapon_pressed.emit())
	_attach_button_anim(_swap_btn)
	_weapon_row.add_child(_swap_btn)

	# Compact Active Quest Tracker (positioned directly beneath _tl_panel)
	_quest_panel = PanelContainer.new()
	_quest_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.05, 0.08, 0.09, 0.72), Color(0.84, 0.70, 0.34, 0.76)))
	_quest_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_quest_panel)

	var qv := VBoxContainer.new()
	qv.add_theme_constant_override("separation", 2)
	qv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_quest_panel.add_child(qv)

	_quest_title_lbl = Label.new()
	_quest_title_lbl.add_theme_font_size_override("font_size", 13)
	_quest_title_lbl.add_theme_color_override("font_color", Color(0.98, 0.88, 0.46))
	_quest_title_lbl.text = "★ Prologue: Call of the Grove"
	_quest_title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	qv.add_child(_quest_title_lbl)

	_quest_detail_lbl = Label.new()
	_quest_detail_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_quest_detail_lbl.add_theme_font_size_override("font_size", 11)
	_quest_detail_lbl.add_theme_color_override("font_color", Color(0.82, 0.90, 0.86))
	_quest_detail_lbl.text = "Speak with Elder Rowan at Sanctuary."
	_quest_detail_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	qv.add_child(_quest_detail_lbl)

	# Top-center: Biome, Day/Time, Weather & Coordinates
	_tc_panel = PanelContainer.new()
	_tc_panel.offset_left = 440
	_tc_panel.offset_right = 840
	_tc_panel.offset_top = 14
	_tc_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.06, 0.09, 0.08, 0.76), Color(0.45, 0.58, 0.46, 0.80)))
	_root.add_child(_tc_panel)

	var tc_v := VBoxContainer.new()
	tc_v.add_theme_constant_override("separation", 2)
	_tc_panel.add_child(tc_v)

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

	# Top-center Boss Health Bar (visible during Boss Encounters)
	_boss_panel = PanelContainer.new()
	_boss_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.14, 0.05, 0.06, 0.88), Color(0.94, 0.34, 0.28, 0.92)))
	_boss_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_panel.visible = false
	_root.add_child(_boss_panel)

	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 4)
	bv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_panel.add_child(bv)

	_boss_name_lbl = Label.new()
	_boss_name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_name_lbl.add_theme_font_size_override("font_size", 15)
	_boss_name_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.56))
	_boss_name_lbl.text = "BOSS"
	_boss_name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bv.add_child(_boss_name_lbl)

	_boss_bar = _make_bar(Color(0.90, 0.20, 0.22), 14)
	_boss_bar.custom_minimum_size = Vector2(280, 14)
	_boss_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bv.add_child(_boss_bar)

	# Top-right: Gold / Potions / Materials + Camera Toggle + RPG Codex + Inventory + Menu
	_tr_v = VBoxContainer.new()
	_tr_v.offset_left = 990
	_tr_v.offset_right = 1264
	_tr_v.offset_top = 14
	_tr_v.add_theme_constant_override("separation", 6)
	_root.add_child(_tr_v)

	_res_panel = PanelContainer.new()
	_res_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.06, 0.09, 0.08, 0.78), Color(0.46, 0.42, 0.28, 0.80)))
	_tr_v.add_child(_res_panel)

	_res_label = Label.new()
	_res_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_res_label.add_theme_font_size_override("font_size", 13)
	_res_label.add_theme_color_override("font_color", Color(0.95, 0.88, 0.62))
	_res_label.text = "Gold: 0  Potions: 0\nOre: 0  Herbs: 1"
	_res_panel.add_child(_res_label)

	var top_btns := HBoxContainer.new()
	top_btns.add_theme_constant_override("separation", 5)
	_tr_v.add_child(top_btns)

	_cam_btn = Button.new()
	_cam_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cam_btn.custom_minimum_size = Vector2(0, 38)
	_cam_btn.focus_mode = Control.FOCUS_NONE
	_cam_btn.text = "CAM"
	_cam_btn.add_theme_font_size_override("font_size", 12)
	_cam_btn.pressed.connect(func(): camera_toggle_pressed.emit())
	_attach_button_anim(_cam_btn)
	top_btns.add_child(_cam_btn)

	_rpg_btn = Button.new()
	_rpg_btn.custom_minimum_size = Vector2(56, 38)
	_rpg_btn.focus_mode = Control.FOCUS_NONE
	_rpg_btn.text = "RPG"
	_rpg_btn.add_theme_font_size_override("font_size", 12)
	_rpg_btn.add_theme_stylebox_override("normal", _panel_style(Color(0.20, 0.16, 0.08, 0.92), Color(0.92, 0.76, 0.34, 0.90)))
	_rpg_btn.pressed.connect(func(): rpg_menu_requested.emit())
	_attach_button_anim(_rpg_btn)
	top_btns.add_child(_rpg_btn)

	var inv_btn := Button.new()
	inv_btn.custom_minimum_size = Vector2(48, 38)
	inv_btn.focus_mode = Control.FOCUS_NONE
	inv_btn.text = "INV"
	inv_btn.add_theme_font_size_override("font_size", 12)
	inv_btn.pressed.connect(toggle_inventory)
	_attach_button_anim(inv_btn)
	top_btns.add_child(inv_btn)

	var menu_btn := Button.new()
	menu_btn.custom_minimum_size = Vector2(58, 38)
	menu_btn.focus_mode = Control.FOCUS_NONE
	menu_btn.text = "MENU"
	menu_btn.add_theme_font_size_override("font_size", 12)
	menu_btn.pressed.connect(open_menu)
	_attach_button_anim(menu_btn)
	top_btns.add_child(menu_btn)

	# Floating animated item pickup notification banner
	_pickup_panel = PanelContainer.new()
	_pickup_panel.offset_left = 1020
	_pickup_panel.offset_right = 1264
	_pickup_panel.offset_top = _pickup_base_y
	_pickup_panel.offset_bottom = _pickup_base_y + 34.0
	_pickup_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.10, 0.22, 0.14, 0.88), Color(0.92, 0.82, 0.34, 0.92)))
	_pickup_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pickup_panel.visible = false
	_root.add_child(_pickup_panel)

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
	_toast_label.anchor_top = 0.18
	_toast_label.offset_left = -320
	_toast_label.offset_right = 320
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.add_theme_font_size_override("font_size", 22)
	_toast_label.add_theme_color_override("font_color", Color(1.0, 0.94, 0.52))
	_toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_label.visible = false
	_root.add_child(_toast_label)

	# Bottom-center: 9-Slot Quick Access Toolbar (Hotbar)
	_hotbar_tooltip = Label.new()
	_hotbar_tooltip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hotbar_tooltip.add_theme_font_size_override("font_size", 14)
	_hotbar_tooltip.add_theme_color_override("font_color", Color(0.98, 0.94, 0.72))
	_hotbar_tooltip.add_theme_color_override("font_outline_color", Color(0.04, 0.06, 0.06, 0.92))
	_hotbar_tooltip.add_theme_constant_override("outline_size", 4)
	_hotbar_tooltip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hotbar_tooltip.visible = false
	_root.add_child(_hotbar_tooltip)

	_hotbar_panel = PanelContainer.new()
	var hb_panel_sb := _panel_style(Color(0.05, 0.08, 0.08, 0.82), Color(0.38, 0.52, 0.42, 0.85))
	hb_panel_sb.content_margin_left = 7
	hb_panel_sb.content_margin_right = 7
	hb_panel_sb.content_margin_top = 5
	hb_panel_sb.content_margin_bottom = 5
	_hotbar_panel.add_theme_stylebox_override("panel", hb_panel_sb)
	_root.add_child(_hotbar_panel)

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

	# Register multi-touch exclusion zones so Joystick & LookPad NEVER steal taps from HUD or buttons
	_register_touch_exclusions()


func _create_touch_button(cid: String, lbl: String, icon_name: String, accent: Color, diameter: float) -> ModernTouchButton:
	var btn := ModernTouchButton.new()
	btn.name = "TouchBtn_" + cid
	btn.configure(cid, lbl, icon_name, accent, diameter)
	btn.layout_dragged.connect(_on_control_layout_dragged)
	_touch_layer.add_child(btn)
	_touch_buttons[cid] = btn
	return btn


func _register_touch_exclusions() -> void:
	var common_hud: Array[Control] = []
	if _tl_panel != null:
		common_hud.append(_tl_panel)
	if _quest_panel != null:
		common_hud.append(_quest_panel)
	if _tc_panel != null:
		common_hud.append(_tc_panel)
	if _boss_panel != null:
		common_hud.append(_boss_panel)
	if _tr_v != null:
		common_hud.append(_tr_v)
	if _hotbar_panel != null:
		common_hud.append(_hotbar_panel)

	var joy_excl: Array[Control] = []
	joy_excl.append_array(common_hud)
	for cid in _touch_buttons.keys():
		joy_excl.append(_touch_buttons[cid] as Control)
	if joystick != null:
		joystick.exclusion_controls = joy_excl

	var look_excl: Array[Control] = []
	look_excl.append_array(common_hud)
	if joystick != null:
		look_excl.append(joystick)
	for cid in _touch_buttons.keys():
		look_excl.append(_touch_buttons[cid] as Control)
	if touch_look_pad != null:
		touch_look_pad.exclusion_controls = look_excl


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
		sb.focus_mode = Control.FOCUS_NONE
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
	clear_btn.focus_mode = Control.FOCUS_NONE
	clear_btn.text = "CLEAR SELECTED SLOT (EMPTY)"
	clear_btn.add_theme_font_size_override("font_size", 15)
	clear_btn.pressed.connect(func():
		hotbar_item_assigned.emit(_inv_target_slot, "")
		_refresh_inventory_modal()
	)
	_attach_button_anim(clear_btn)
	foot.add_child(clear_btn)

	var close_btn := Button.new()
	close_btn.custom_minimum_size = Vector2(210, 42)
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.text = "CLOSE [TAB / I]"
	close_btn.add_theme_font_size_override("font_size", 15)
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
		card.focus_mode = Control.FOCUS_NONE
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
	if _is_layout_editing:
		close_layout_editor(false)
	if is_control_settings_open():
		close_control_settings(false)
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
	_set_tree_paused(true)
	_set_desktop_mouse_captured(false)
	if is_inside_tree():
		_inv_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_parallel(true)
		_inv_tween.tween_property(_inv_overlay, "modulate:a", 1.0, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		if _inv_panel != null:
			_inv_tween.tween_property(_inv_panel, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		_inv_overlay.modulate.a = 1.0
		if _inv_panel != null:
			_inv_panel.scale = Vector2.ONE


func close_inventory() -> void:
	if _inv_overlay == null or not _inv_overlay.visible:
		return
	if _inv_tween != null and _inv_tween.is_valid():
		_inv_tween.kill()
	_set_tree_paused(false)
	_set_desktop_mouse_captured(true)
	if is_inside_tree():
		_inv_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_parallel(true)
		_inv_tween.tween_property(_inv_overlay, "modulate:a", 0.0, 0.13).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		if _inv_panel != null:
			_inv_tween.tween_property(_inv_panel, "scale", Vector2(0.95, 0.95), 0.13)
		_inv_tween.chain().tween_callback(func():
			if _inv_overlay != null:
				_inv_overlay.visible = false
		)
	else:
		_inv_overlay.visible = false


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
	_menu_panel.custom_minimum_size = Vector2(580, 520)
	_menu_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.08, 0.12, 0.11, 0.98), Color(0.36, 0.56, 0.42, 0.90)))
	center.add_child(_menu_panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	_menu_panel.add_child(v)

	var title := Label.new()
	title.text = "BONEFALLGROVE — ACTION RPG MENU"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color(0.98, 0.90, 0.48))
	v.add_child(title)

	var hint := Label.new()
	hint.text = "PC: WASD Move • Shift Sprint • Space Jump • LMB Attack • E Interact/NPC • Q Cleave • R Mend • C Dash • F Potion • K RPG Codex • Tab Inv • V Cam\nMobile: Left Joystick + Sprint • Right Swipe Camera + Circular Attack/Skill/Potion Buttons • Customize in Control Settings"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", 12)
	hint.add_theme_color_override("font_color", Color(0.74, 0.84, 0.78))
	v.add_child(hint)

	# World Save / Load
	var sl_row := HBoxContainer.new()
	sl_row.add_theme_constant_override("separation", 10)
	v.add_child(sl_row)

	var save_btn := Button.new()
	save_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save_btn.custom_minimum_size = Vector2(0, 42)
	save_btn.text = "SAVE WORLD"
	save_btn.add_theme_font_size_override("font_size", 16)
	save_btn.pressed.connect(func(): save_requested.emit())
	_attach_button_anim(save_btn)
	sl_row.add_child(save_btn)

	var load_btn := Button.new()
	load_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	load_btn.custom_minimum_size = Vector2(0, 42)
	load_btn.text = "LOAD WORLD"
	load_btn.add_theme_font_size_override("font_size", 16)
	load_btn.pressed.connect(func():
		close_menu()
		load_requested.emit()
	)
	_attach_button_anim(load_btn)
	sl_row.add_child(load_btn)

	# Control Settings & Custom Layout Button
	var ctrl_btn := Button.new()
	ctrl_btn.custom_minimum_size = Vector2(0, 44)
	ctrl_btn.text = "CONTROL SETTINGS & CUSTOM LAYOUT"
	ctrl_btn.add_theme_font_size_override("font_size", 16)
	ctrl_btn.add_theme_stylebox_override("normal", _panel_style(Color(0.14, 0.28, 0.24, 0.96), Color(0.46, 0.82, 0.62, 0.92)))
	ctrl_btn.pressed.connect(open_control_settings)
	_attach_button_anim(ctrl_btn)
	v.add_child(ctrl_btn)

	# Seed selector
	var seed_row := HBoxContainer.new()
	seed_row.add_theme_constant_override("separation", 10)
	v.add_child(seed_row)

	var seed_lbl := Label.new()
	seed_lbl.text = "World Seed:"
	seed_lbl.add_theme_font_size_override("font_size", 15)
	seed_row.add_child(seed_lbl)

	_seed_input = LineEdit.new()
	_seed_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_seed_input.text = "20261203"
	seed_row.add_child(_seed_input)

	var new_w_btn := Button.new()
	new_w_btn.custom_minimum_size = Vector2(142, 38)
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

	# Performance Preset Selector
	_preset_label = Label.new()
	_preset_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_preset_label.add_theme_font_size_override("font_size", 15)
	_preset_label.text = "Graphics Preset: Medium"
	v.add_child(_preset_label)

	var p_row := HBoxContainer.new()
	p_row.add_theme_constant_override("separation", 8)
	v.add_child(p_row)
	for pname in PerformanceManager.PRESET_NAMES:
		var pb := Button.new()
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pb.custom_minimum_size = Vector2(0, 38)
		pb.text = pname
		pb.pressed.connect(func():
			_preset_label.text = "Graphics Preset: " + pname
			preset_selected.emit(pname)
		)
		_attach_button_anim(pb)
		p_row.add_child(pb)

	# Weather & Audio toggles
	var misc_row := HBoxContainer.new()
	misc_row.add_theme_constant_override("separation", 10)
	v.add_child(misc_row)

	_weather_btn = Button.new()
	_weather_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_weather_btn.custom_minimum_size = Vector2(0, 40)
	_weather_btn.text = "CYCLE WEATHER"
	_weather_btn.pressed.connect(func(): weather_cycle_requested.emit())
	_attach_button_anim(_weather_btn)
	misc_row.add_child(_weather_btn)

	_mute_btn = Button.new()
	_mute_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mute_btn.custom_minimum_size = Vector2(0, 40)
	_mute_btn.text = "AUDIO: ON"
	_mute_btn.pressed.connect(func():
		var am := get_node_or_null("/root/AudioManager")
		if am != null:
			am.set_muted(not bool(am.muted))
			_mute_btn.text = "AUDIO: OFF" if bool(am.muted) else "AUDIO: ON"
	)
	_attach_button_anim(_mute_btn)
	misc_row.add_child(_mute_btn)

	var foot_row := HBoxContainer.new()
	foot_row.add_theme_constant_override("separation", 10)
	v.add_child(foot_row)

	var main_menu_btn := Button.new()
	main_menu_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_menu_btn.custom_minimum_size = Vector2(0, 48)
	main_menu_btn.text = "SAVE & MAIN MENU"
	main_menu_btn.add_theme_font_size_override("font_size", 16)
	main_menu_btn.add_theme_stylebox_override("normal", _panel_style(Color(0.28, 0.14, 0.14, 0.95), Color(0.84, 0.42, 0.36, 0.90)))
	main_menu_btn.pressed.connect(func():
		close_menu()
		return_to_menu_requested.emit()
	)
	_attach_button_anim(main_menu_btn)
	foot_row.add_child(main_menu_btn)

	var resume_btn := Button.new()
	resume_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	resume_btn.custom_minimum_size = Vector2(0, 48)
	resume_btn.text = "RESUME ADVENTURE"
	resume_btn.add_theme_font_size_override("font_size", 18)
	resume_btn.pressed.connect(close_menu)
	_attach_button_anim(resume_btn)
	foot_row.add_child(resume_btn)


func _build_control_settings_modal() -> void:
	_ctrl_overlay = ColorRect.new()
	_ctrl_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ctrl_overlay.color = Color(0.03, 0.05, 0.06, 0.88)
	_ctrl_overlay.visible = false
	_ctrl_overlay.modulate.a = 0.0
	add_child(_ctrl_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ctrl_overlay.add_child(center)

	_ctrl_panel = PanelContainer.new()
	_ctrl_panel.custom_minimum_size = Vector2(620, 500)
	_ctrl_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.07, 0.11, 0.11, 0.98), Color(0.42, 0.74, 0.62, 0.92)))
	center.add_child(_ctrl_panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	_ctrl_panel.add_child(v)

	var title := Label.new()
	title.text = "CONTROL SETTINGS"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color(0.98, 0.90, 0.48))
	v.add_child(title)

	# 1. Joystick Sensitivity
	var joy_pair := _make_slider_row("Joystick Sensitivity", 0.5, 2.0, 0.05, 1.0)
	v.add_child(joy_pair["row"] as HBoxContainer)
	_joy_sens_slider = joy_pair["slider"] as HSlider
	_joy_sens_val = joy_pair["val"] as Label
	_joy_sens_slider.value_changed.connect(func(val: float):
		if _syncing_ctrl_ui or control_settings == null:
			return
		control_settings.set_joystick_sensitivity(val)
		_emit_control_settings_changed()
	)

	# 2. Camera Sensitivity
	var cam_pair := _make_slider_row("Camera Sensitivity", 0.25, 2.5, 0.05, 1.0)
	v.add_child(cam_pair["row"] as HBoxContainer)
	_cam_sens_slider = cam_pair["slider"] as HSlider
	_cam_sens_val = cam_pair["val"] as Label
	_cam_sens_slider.value_changed.connect(func(val: float):
		if _syncing_ctrl_ui or control_settings == null:
			return
		control_settings.set_camera_sensitivity(val)
		_emit_control_settings_changed()
	)

	# 3. Button Size
	var sz_pair := _make_slider_row("Button Size", 0.75, 1.45, 0.05, 1.0)
	v.add_child(sz_pair["row"] as HBoxContainer)
	_btn_size_slider = sz_pair["slider"] as HSlider
	_btn_size_val = sz_pair["val"] as Label
	_btn_size_slider.value_changed.connect(func(val: float):
		if _syncing_ctrl_ui or control_settings == null:
			return
		control_settings.set_button_size(val)
		_emit_control_settings_changed()
	)

	# 4. Button Opacity
	var op_pair := _make_slider_row("Button Opacity", 0.30, 1.0, 0.05, 0.82)
	v.add_child(op_pair["row"] as HBoxContainer)
	_btn_op_slider = op_pair["slider"] as HSlider
	_btn_op_val = op_pair["val"] as Label
	_btn_op_slider.value_changed.connect(func(val: float):
		if _syncing_ctrl_ui or control_settings == null:
			return
		control_settings.set_button_opacity(val)
		_emit_control_settings_changed()
	)

	# 5. Camera Inversion Row
	var inv_row := HBoxContainer.new()
	inv_row.add_theme_constant_override("separation", 10)
	v.add_child(inv_row)

	_inv_y_btn = Button.new()
	_inv_y_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_inv_y_btn.custom_minimum_size = Vector2(0, 40)
	_inv_y_btn.text = "Invert Camera Y: OFF"
	_inv_y_btn.pressed.connect(func():
		if control_settings == null:
			return
		control_settings.set_invert_camera_y(not control_settings.invert_camera_y)
		_emit_control_settings_changed()
	)
	_attach_button_anim(_inv_y_btn)
	inv_row.add_child(_inv_y_btn)

	_inv_x_btn = Button.new()
	_inv_x_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_inv_x_btn.custom_minimum_size = Vector2(0, 40)
	_inv_x_btn.text = "Invert Camera X: OFF"
	_inv_x_btn.pressed.connect(func():
		if control_settings == null:
			return
		control_settings.set_invert_camera_x(not control_settings.invert_camera_x)
		_emit_control_settings_changed()
	)
	_attach_button_anim(_inv_x_btn)
	inv_row.add_child(_inv_x_btn)

	# 6. Sprint Mode & Touch HUD Visibility
	var mode_row := HBoxContainer.new()
	mode_row.add_theme_constant_override("separation", 10)
	v.add_child(mode_row)

	_sprint_mode_btn = Button.new()
	_sprint_mode_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sprint_mode_btn.custom_minimum_size = Vector2(0, 42)
	_sprint_mode_btn.text = "Sprint Mode: Toggle"
	_sprint_mode_btn.pressed.connect(func():
		if control_settings == null:
			return
		var nxt := (control_settings.sprint_mode + 1) % ControlSettings.SPRINT_MODE_NAMES.size()
		control_settings.set_sprint_mode(nxt)
		_emit_control_settings_changed()
	)
	_attach_button_anim(_sprint_mode_btn)
	mode_row.add_child(_sprint_mode_btn)

	_touch_vis_btn = Button.new()
	_touch_vis_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_touch_vis_btn.custom_minimum_size = Vector2(0, 42)
	_touch_vis_btn.text = "Touch HUD: Auto"
	_touch_vis_btn.pressed.connect(func():
		if control_settings == null:
			return
		var nxt := (control_settings.touch_controls_mode + 1) % ControlSettings.TOUCH_MODE_NAMES.size()
		control_settings.set_touch_controls_mode(nxt)
		_emit_control_settings_changed()
	)
	_attach_button_anim(_touch_vis_btn)
	mode_row.add_child(_touch_vis_btn)

	# 7. Custom Layout Editor Launcher
	var edit_btn := Button.new()
	edit_btn.custom_minimum_size = Vector2(0, 44)
	edit_btn.text = "CUSTOMIZE BUTTON POSITIONS (DRAG LAYOUT)"
	edit_btn.add_theme_font_size_override("font_size", 15)
	edit_btn.add_theme_stylebox_override("normal", _panel_style(Color(0.16, 0.30, 0.38, 0.96), Color(0.46, 0.80, 0.96, 0.92)))
	edit_btn.pressed.connect(open_layout_editor)
	_attach_button_anim(edit_btn)
	v.add_child(edit_btn)

	# Footer: Reset Defaults + Save & Back
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 12)
	v.add_child(foot)

	var reset_btn := Button.new()
	reset_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reset_btn.custom_minimum_size = Vector2(0, 44)
	reset_btn.text = "RESET DEFAULTS"
	reset_btn.pressed.connect(func():
		if control_settings == null:
			return
		control_settings.reset_defaults(true)
		_emit_control_settings_changed()
		show_toast("Controls Reset to Defaults")
	)
	_attach_button_anim(reset_btn)
	foot.add_child(reset_btn)

	var done_btn := Button.new()
	done_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	done_btn.custom_minimum_size = Vector2(0, 44)
	done_btn.text = "SAVE & BACK"
	done_btn.add_theme_font_size_override("font_size", 16)
	done_btn.pressed.connect(func(): close_control_settings(true))
	_attach_button_anim(done_btn)
	foot.add_child(done_btn)


func _make_slider_row(label_txt: String, min_v: float, max_v: float, step_v: float, default_v: float) -> Dictionary:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var lbl := Label.new()
	lbl.custom_minimum_size = Vector2(180, 0)
	lbl.text = label_txt
	lbl.add_theme_font_size_override("font_size", 15)
	row.add_child(lbl)

	var slider := HSlider.new()
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.min_value = min_v
	slider.max_value = max_v
	slider.step = step_v
	slider.value = default_v
	row.add_child(slider)

	var val_lbl := Label.new()
	val_lbl.custom_minimum_size = Vector2(64, 0)
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val_lbl.add_theme_font_size_override("font_size", 15)
	val_lbl.add_theme_color_override("font_color", Color(0.98, 0.90, 0.50))
	val_lbl.text = "%.2fx" % default_v
	row.add_child(val_lbl)

	return {"row": row, "slider": slider, "val": val_lbl}


func _sync_control_settings_widgets() -> void:
	if control_settings == null:
		return
	_syncing_ctrl_ui = true
	if _joy_sens_slider != null:
		_joy_sens_slider.value = control_settings.joystick_sensitivity
	if _joy_sens_val != null:
		_joy_sens_val.text = "%.2fx" % control_settings.joystick_sensitivity
	if _cam_sens_slider != null:
		_cam_sens_slider.value = control_settings.camera_sensitivity
	if _cam_sens_val != null:
		_cam_sens_val.text = "%.2fx" % control_settings.camera_sensitivity
	if _btn_size_slider != null:
		_btn_size_slider.value = control_settings.button_size
	if _btn_size_val != null:
		_btn_size_val.text = "%d%%" % roundi(control_settings.button_size * 100.0)
	if _btn_op_slider != null:
		_btn_op_slider.value = control_settings.button_opacity
	if _btn_op_val != null:
		_btn_op_val.text = "%d%%" % roundi(control_settings.button_opacity * 100.0)
	if _inv_y_btn != null:
		_inv_y_btn.text = "Invert Camera Y: " + ("ON" if control_settings.invert_camera_y else "OFF")
	if _inv_x_btn != null:
		_inv_x_btn.text = "Invert Camera X: " + ("ON" if control_settings.invert_camera_x else "OFF")
	if _sprint_mode_btn != null:
		_sprint_mode_btn.text = "Sprint Mode: " + ControlSettings.SPRINT_MODE_NAMES[control_settings.sprint_mode]
	if _touch_vis_btn != null:
		_touch_vis_btn.text = "Touch HUD: " + ControlSettings.TOUCH_MODE_NAMES[control_settings.touch_controls_mode]
	_syncing_ctrl_ui = false


func _emit_control_settings_changed() -> void:
	if control_settings == null:
		return
	apply_control_settings(control_settings)
	control_settings_changed.emit(control_settings)


func open_control_settings() -> void:
	if _ctrl_overlay == null:
		return
	if _menu_overlay != null:
		_menu_overlay.visible = false
	if _ctrl_tween != null and _ctrl_tween.is_valid():
		_ctrl_tween.kill()
	_sync_control_settings_widgets()
	_ctrl_overlay.visible = true
	_ctrl_overlay.modulate.a = 0.0
	if _ctrl_panel != null:
		_ctrl_panel.pivot_offset = _ctrl_panel.size * 0.5
		_ctrl_panel.scale = Vector2(0.93, 0.93)
	_set_tree_paused(true)
	_set_desktop_mouse_captured(false)
	if is_inside_tree():
		_ctrl_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_parallel(true)
		_ctrl_tween.tween_property(_ctrl_overlay, "modulate:a", 1.0, 0.16).set_trans(Tween.TRANS_SINE)
		if _ctrl_panel != null:
			_ctrl_tween.tween_property(_ctrl_panel, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		_ctrl_overlay.modulate.a = 1.0
		if _ctrl_panel != null:
			_ctrl_panel.scale = Vector2.ONE


func close_control_settings(return_to_menu: bool = true) -> void:
	if _ctrl_overlay == null or not _ctrl_overlay.visible:
		return
	if control_settings != null:
		control_settings.save_settings()
		control_settings_changed.emit(control_settings)
	if _ctrl_tween != null and _ctrl_tween.is_valid():
		_ctrl_tween.kill()
	_ctrl_overlay.visible = false
	if return_to_menu:
		open_menu()
	else:
		_set_tree_paused(false)
		_set_desktop_mouse_captured(true)


func is_control_settings_open() -> bool:
	return _ctrl_overlay != null and _ctrl_overlay.visible


func _build_layout_editor_ui() -> void:
	_layout_safe_frame = ReferenceRect.new()
	_layout_safe_frame.border_color = Color(0.98, 0.86, 0.34, 0.65)
	_layout_safe_frame.border_width = 2.0
	_layout_safe_frame.editor_only = false
	_layout_safe_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layout_safe_frame.visible = false
	add_child(_layout_safe_frame)

	_layout_editor_bar = PanelContainer.new()
	_layout_editor_bar.anchor_left = 0.5
	_layout_editor_bar.anchor_right = 0.5
	_layout_editor_bar.offset_left = -310
	_layout_editor_bar.offset_right = 310
	_layout_editor_bar.offset_top = 18
	_layout_editor_bar.offset_bottom = 86
	_layout_editor_bar.add_theme_stylebox_override("panel", _panel_style(Color(0.06, 0.10, 0.11, 0.94), Color(0.98, 0.86, 0.34, 0.94)))
	_layout_editor_bar.visible = false
	add_child(_layout_editor_bar)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	_layout_editor_bar.add_child(v)

	var lbl := Label.new()
	lbl.text = "CUSTOMIZE LAYOUT — Drag any Touch Button or Joystick to Reposition"
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 14)
	lbl.add_theme_color_override("font_color", Color(0.98, 0.92, 0.56))
	v.add_child(lbl)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)

	var reset_btn := Button.new()
	reset_btn.custom_minimum_size = Vector2(145, 32)
	reset_btn.text = "RESET LAYOUT"
	reset_btn.pressed.connect(func():
		if control_settings != null:
			control_settings.reset_layout(false)
			recompute_layout()
	)
	row.add_child(reset_btn)

	var cancel_btn := Button.new()
	cancel_btn.custom_minimum_size = Vector2(130, 32)
	cancel_btn.text = "CANCEL"
	cancel_btn.pressed.connect(func(): close_layout_editor(false))
	row.add_child(cancel_btn)

	var save_btn := Button.new()
	save_btn.custom_minimum_size = Vector2(160, 32)
	save_btn.text = "SAVE & DONE"
	save_btn.pressed.connect(func(): close_layout_editor(true))
	row.add_child(save_btn)


func open_layout_editor() -> void:
	if control_settings == null:
		return
	_is_layout_editing = true
	_layout_backup = control_settings.custom_layout.duplicate(true)
	if _ctrl_overlay != null:
		_ctrl_overlay.visible = false
	if _menu_overlay != null:
		_menu_overlay.visible = false
	_set_tree_paused(true)
	_set_desktop_mouse_captured(false)

	if _touch_layer != null:
		_touch_layer.visible = true
	if touch_look_pad != null:
		touch_look_pad.visible = true
		touch_look_pad.set_edit_mode(true)
	if joystick != null:
		joystick.set_edit_mode(true)
	for cid in _touch_buttons.keys():
		(_touch_buttons[cid] as ModernTouchButton).set_edit_mode(true)
	if _layout_safe_frame != null:
		_layout_safe_frame.visible = true
	if _layout_editor_bar != null:
		_layout_editor_bar.visible = true
	recompute_layout()


func close_layout_editor(save_changes: bool = true) -> void:
	if not _is_layout_editing:
		return
	_is_layout_editing = false
	if not save_changes and control_settings != null and not _layout_backup.is_empty():
		control_settings.custom_layout = _layout_backup.duplicate(true)
	elif save_changes and control_settings != null:
		control_settings.save_settings()
		show_toast("Custom Control Layout Saved!")

	if touch_look_pad != null:
		touch_look_pad.set_edit_mode(false)
	if joystick != null:
		joystick.set_edit_mode(false)
	for cid in _touch_buttons.keys():
		(_touch_buttons[cid] as ModernTouchButton).set_edit_mode(false)
	if _layout_safe_frame != null:
		_layout_safe_frame.visible = false
	if _layout_editor_bar != null:
		_layout_editor_bar.visible = false

	apply_control_settings(control_settings)
	control_settings_changed.emit(control_settings)
	open_control_settings()


func is_layout_editor_open() -> bool:
	return _is_layout_editing


func open_menu() -> void:
	if _menu_overlay == null:
		return
	if _is_layout_editing:
		close_layout_editor(false)
	if is_control_settings_open():
		_ctrl_overlay.visible = false
	if is_inventory_open():
		close_inventory()
	if _menu_tween != null and _menu_tween.is_valid():
		_menu_tween.kill()
	_menu_overlay.visible = true
	_menu_overlay.modulate.a = 0.0
	if _menu_panel != null:
		_menu_panel.pivot_offset = _menu_panel.size * 0.5
		_menu_panel.scale = Vector2(0.92, 0.92)
	_set_tree_paused(true)
	_set_desktop_mouse_captured(false)
	if is_inside_tree():
		_menu_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_parallel(true)
		_menu_tween.tween_property(_menu_overlay, "modulate:a", 1.0, 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		if _menu_panel != null:
			_menu_tween.tween_property(_menu_panel, "scale", Vector2.ONE, 0.20).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		_menu_overlay.modulate.a = 1.0
		if _menu_panel != null:
			_menu_panel.scale = Vector2.ONE


func close_menu() -> void:
	if _menu_overlay == null:
		return
	if _menu_tween != null and _menu_tween.is_valid():
		_menu_tween.kill()
	_set_tree_paused(false)
	_set_desktop_mouse_captured(true)
	if is_inside_tree():
		_menu_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_parallel(true)
		_menu_tween.tween_property(_menu_overlay, "modulate:a", 0.0, 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		if _menu_panel != null:
			_menu_tween.tween_property(_menu_panel, "scale", Vector2(0.95, 0.95), 0.14)
		_menu_tween.chain().tween_callback(func():
			if _menu_overlay != null:
				_menu_overlay.visible = false
		)
	else:
		_menu_overlay.visible = false


func is_menu_open() -> bool:
	return _menu_overlay != null and _menu_overlay.visible


func is_any_modal_open() -> bool:
	return is_menu_open() or is_inventory_open() or is_control_settings_open() or is_layout_editor_open()


func _set_tree_paused(p: bool) -> void:
	if is_inside_tree() and get_tree() != null:
		get_tree().paused = p


func _set_desktop_mouse_captured(captured: bool) -> void:
	if not (OS.has_feature("android") or OS.has_feature("ios") or OS.has_feature("mobile")) and DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED if captured else Input.MOUSE_MODE_VISIBLE)


func set_sprint_active(active: bool) -> void:
	if _sprint_btn != null:
		_sprint_btn.set_toggled_active(active)


func set_stats(hp: float, max_hp: float, stam: float, max_stam: float, hung: float) -> void:
	if _hp_bar == null or _stamina_bar == null or _hunger_bar == null:
		return
	_hp_bar.max_value = maxf(1.0, max_hp)
	_stamina_bar.max_value = maxf(1.0, max_stam)
	_target_hp = clampf(hp, 0.0, _hp_bar.max_value)
	_target_stamina = clampf(stam, 0.0, _stamina_bar.max_value)
	if not _rpg_mode_bars:
		_hunger_bar.max_value = 100.0
		_target_hunger = clampf(hung, 0.0, 100.0)
	if not _stats_initialized:
		_stats_initialized = true
		_hp_bar.value = _target_hp
		_stamina_bar.value = _target_stamina
		if not _rpg_mode_bars:
			_hunger_bar.value = _target_hunger


func set_rpg_state(level: int, cur_exp: int, next_exp: int, gold: int, potions: int, sp: int) -> void:
	_rpg_mode_bars = true
	_rpg_level = level
	_rpg_gold = gold
	_rpg_potions = potions
	_rpg_sp = sp
	if _level_badge != null:
		_level_badge.text = "Lv.%d" % level
	if _hunger_bar != null:
		_hunger_bar.max_value = maxf(1.0, float(next_exp))
		_target_hunger = clampf(float(cur_exp), 0.0, _hunger_bar.max_value)
		if not _stats_initialized:
			_hunger_bar.value = _target_hunger
	if _rpg_btn != null:
		_rpg_btn.text = ("RPG*" if sp > 0 else "RPG")
		if sp > 0:
			_rpg_btn.add_theme_stylebox_override("normal", _panel_style(Color(0.32, 0.24, 0.08, 0.96), Color(1.0, 0.86, 0.36, 0.98)))
		else:
			_rpg_btn.add_theme_stylebox_override("normal", _panel_style(Color(0.20, 0.16, 0.08, 0.92), Color(0.92, 0.76, 0.34, 0.90)))
	if _eat_btn != null:
		_eat_btn.set_label_and_icon("HEAL %d" % potions if potions > 0 else "HEAL", "eat", Color(0.32, 0.82, 0.46) if potions > 0 else Color(0.46, 0.56, 0.48))
	_refresh_resource_label()


func set_quest_tracker(info: Dictionary) -> void:
	if _quest_panel == null or _quest_title_lbl == null or _quest_detail_lbl == null:
		return
	var chapter: String = String(info.get("chapter", "Quest"))
	var title: String = String(info.get("title", "Explore Bonefall Grove"))
	var detail: String = String(info.get("detail", ""))
	var ready: bool = bool(info.get("ready", false))
	_quest_title_lbl.text = "%s %s: %s" % ["✓" if ready else "★", chapter, title]
	_quest_title_lbl.add_theme_color_override("font_color", Color(0.56, 0.96, 0.64) if ready else Color(0.98, 0.88, 0.46))
	_quest_detail_lbl.text = detail


func set_boss_bar(boss_name: String, cur_hp: float, max_hp: float, phase: int, visible_bar: bool) -> void:
	if _boss_panel == null or _boss_name_lbl == null or _boss_bar == null:
		return
	_boss_panel.visible = visible_bar
	if not visible_bar:
		return
	var p_tag := "  [PHASE II — ENRAGED]" if phase >= 2 else ""
	_boss_name_lbl.text = "%s%s  (%d / %d)" % [boss_name, p_tag, roundi(maxf(0.0, cur_hp)), roundi(maxf(1.0, max_hp))]
	_boss_bar.max_value = maxf(1.0, max_hp)
	_boss_bar.value = clampf(cur_hp, 0.0, _boss_bar.max_value)


func set_skill_cooldowns(cd1: float, _max1: float, _cd2: float, _max2: float, cd3: float, _max3: float) -> void:
	if _fire_btn != null:
		if cd1 > 0.05:
			_fire_btn.set_label_and_icon("%.1fs" % cd1, "attack", Color(0.52, 0.42, 0.36))
		else:
			_fire_btn.set_label_and_icon("CLEAVE", "attack", Color(0.95, 0.56, 0.22))
	if _wall_btn != null:
		if cd3 > 0.05:
			_wall_btn.set_label_and_icon("%.1fs" % cd3, "sprint", Color(0.36, 0.46, 0.54))
		else:
			_wall_btn.set_label_and_icon("ROLL", "sprint", Color(0.34, 0.72, 0.96))


func set_lock_on_state(target_name: String, locked: bool) -> void:
	if _lock_btn != null:
		_lock_btn.set_toggled_active(locked)
		_lock_btn.set_label_and_icon("UNLOCK" if locked else "LOCK", "interact", Color(1.0, 0.84, 0.28) if locked else Color(0.86, 0.72, 0.30))
	if _lock_label != null:
		_lock_label.text = target_name
	if _lock_reticle != null and not locked:
		_lock_reticle.visible = false


func _refresh_resource_label() -> void:
	if _res_label == null:
		return
	if _rpg_mode_bars:
		_res_label.text = "Gold: %d  Potions: %d\nOre: %d  Herbs: %d" % [_rpg_gold, _rpg_potions, _last_inv_counts.z, _last_inv_counts.w]
	else:
		_res_label.text = "Wood: %d  Stone: %d\nOre: %d  Berries: %d" % [_last_inv_counts.x, _last_inv_counts.y, _last_inv_counts.z, _last_inv_counts.w]


func set_inventory(w: int, s: int, o: int, b: int) -> void:
	_last_inv_counts = Vector4i(w, s, o, b)
	_refresh_resource_label()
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
		var btn: Button = ui["btn"] as Button
		var icon: HotbarSlotIcon = ui["icon"] as HotbarSlotIcon
		var count_lbl: Label = ui["count_lbl"] as Label
		var key_lbl: Label = ui["key_lbl"] as Label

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
			var act_lbl: String = String(active_entry.get("action_label", "ATTACK"))
			var ic_name: String = String(active_entry.get("icon", ""))
			if ic_name == "":
				ic_name = "hand"
			elif ic_name == "wood":
				ic_name = "wall"
			elif ic_name == "stone":
				ic_name = "fire"
			elif ic_name == "ore":
				ic_name = "interact"
			var col: Color = active_entry.get("accent", Color(0.90, 0.30, 0.24)) as Color
			if ic_name == "sword":
				col = Color(0.92, 0.30, 0.24)
			_attack_btn.set_label_and_icon(act_lbl, ic_name, col)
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
	if _cam_btn != null:
		_cam_btn.text = m_name


func set_biome(b_name: String) -> void:
	if _biome_label != null:
		_biome_label.text = b_name


func show_toast(msg: String) -> void:
	if _toast_label == null:
		return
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
		if _toast_timer <= 0.0 and _toast_label != null:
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
		if _lock_reticle != null and _world_ref.player.camera_manager != null:
			var cam_m: CameraManager = _world_ref.player.camera_manager as CameraManager
			if cam_m.is_locked_on():
				var proj: Dictionary = cam_m.get_lock_screen_pos()
				if bool(proj.get("visible", false)):
					var s_pos: Vector2 = proj["pos"] as Vector2
					_lock_reticle.position = s_pos - _lock_reticle.size * 0.5
					_lock_reticle.visible = true
				else:
					_lock_reticle.visible = false
			else:
				_lock_reticle.visible = false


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
