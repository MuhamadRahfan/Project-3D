class_name SurvivalHUD
extends CanvasLayer

signal attack_pressed
signal interact_pressed
signal jump_pressed
signal jump_held_changed(is_held: bool)
signal sprint_held_changed(is_held: bool)
signal touch_look_dragged(relative_delta: Vector2)
signal camera_toggle_pressed
signal swap_weapon_pressed
signal eat_pressed
signal save_requested
signal load_requested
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
signal journal_requested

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
var _compass_radar: Control = null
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
var _rpg_essence: int = 0
var _level_badge: Label = null
var _rpg_btn: Button = null
var _journal_btn: Button = null
var _weapon_row: HBoxContainer = null
var _tl_weapon_icon: TextureRect = null
var _weapon_label: Label = null
var _swap_btn: Button = null
var _active_weapon_banner: PanelContainer = null
var _active_weapon_icon_frame: PanelContainer = null
var _active_weapon_icon_rect: TextureRect = null
var _active_weapon_banner_lbl: Label = null
var _active_weapon_sub_lbl: Label = null

var _inv_overlay: ColorRect = null
var _inv_panel: PanelContainer = null
var _inv_tween: Tween = null
var _inv_summary_label: Label = null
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
	if _preset_label != null and world != null and world.performance_manager != null:
		_preset_label.text = "Graphics Preset: " + world.performance_manager.get_preset_name()
	if world != null and world.get("player") != null and world.player.get("rpg_equipment") != null:
		var eq: RPGEquipment = world.player.rpg_equipment as RPGEquipment
		var wid := eq.equipped_weapon_id
		if wid != "" and RPGEquipment.WEAPON_CATALOG.has(wid):
			var disp := eq.get_weapon_display_name(wid)
			var next_name := ""
			if eq.owned_weapons.size() > 1:
				var cur_i := eq.owned_weapons.find(wid)
				var next_wid := eq.owned_weapons[(cur_i + 1) % eq.owned_weapons.size()]
				if RPGEquipment.WEAPON_CATALOG.has(next_wid):
					next_name = String((RPGEquipment.WEAPON_CATALOG[next_wid] as Dictionary)["short_name"])
			set_loadout(disp, next_name)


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
		var tc_w := minf(340.0, _safe_rect.size.x * 0.30)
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
		var tr_w := minf(296.0, _safe_rect.size.x * 0.295)
		_tr_v.anchor_left = 0.0
		_tr_v.anchor_right = 0.0
		_tr_v.offset_left = _safe_rect.end.x - tr_w - 6.0
		_tr_v.offset_right = _safe_rect.end.x - 6.0
		_tr_v.offset_top = _safe_rect.position.y + 6.0
	if _active_weapon_banner != null:
		var wb_w := minf(276.0, maxf(212.0, _safe_rect.size.x * 0.25))
		var wb_h := clampf(62.0 * _ui_scale, 54.0, 68.0)
		_active_weapon_banner.anchor_left = 0.0
		_active_weapon_banner.anchor_right = 0.0
		_active_weapon_banner.offset_left = _safe_rect.position.x + (_safe_rect.size.x - wb_w) * 0.5
		_active_weapon_banner.offset_right = _active_weapon_banner.offset_left + wb_w
		_active_weapon_banner.offset_top = _safe_rect.end.y - wb_h - 10.0
		_active_weapon_banner.offset_bottom = _safe_rect.end.y - 10.0
	if _pickup_panel != null:
		var tr_w := 268.0
		_pickup_base_y = _safe_rect.position.y + 188.0
		_pickup_panel.anchor_left = 0.0
		_pickup_panel.anchor_right = 0.0
		_pickup_panel.offset_left = _safe_rect.end.x - tr_w - 6.0
		_pickup_panel.offset_right = _safe_rect.end.x - 6.0
		if _pickup_timer <= 0.0:
			_pickup_panel.offset_top = _pickup_base_y
			_pickup_panel.offset_bottom = _pickup_base_y + 34.0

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

	# Left-side Dark-Fantasy Compass Virtual Joystick
	joystick = TouchJoystick.new()
	joystick.name = "VirtualJoystick"
	joystick.max_radius = 74.0
	joystick.layout_dragged.connect(_on_control_layout_dragged)
	_touch_layer.add_child(joystick)

	# Left-side Sprint Circular Medallion (clean runner silhouette beside joystick)
	_sprint_btn = _create_touch_button("sprint", "SPRINT", "sprint", MenuTheme.BORDER_GOLD, 62.0)
	_sprint_btn.show_label = false
	_sprint_btn.held_changed.connect(func(held: bool): sprint_held_changed.emit(held))

	# Right-side Ergonomic Dark-Fantasy Action Arc: Hero Attack + Dodge/Roll + Jump
	_attack_btn = _create_touch_button("attack", "ATTACK", "attack", MenuTheme.BORDER_GOLD, 116.0)
	_attack_btn.is_primary_hero = true
	_attack_btn.show_label = false
	_attack_btn.pressed.connect(func(): attack_pressed.emit())

	_wall_btn = _create_touch_button("wall", "DODGE", "dodge", MenuTheme.BORDER_GOLD, 78.0)
	_wall_btn.show_label = false
	_wall_btn.pressed.connect(func(): skill_3_pressed.emit())

	_jump_btn = _create_touch_button("jump", "JUMP", "jump", MenuTheme.BORDER_GOLD, 74.0)
	_jump_btn.show_label = false
	_jump_btn.pressed.connect(func(): jump_pressed.emit())
	_jump_btn.held_changed.connect(func(held: bool): jump_held_changed.emit(held))

	# Secondary Compact RPG Combat & Utility Medallions (preserves all saved control_ids)
	_heavy_btn = _create_touch_button("heavy", "HEAVY", "sword", Color(0.82, 0.34, 0.26), 54.0)
	_heavy_btn.pressed.connect(func(): heavy_attack_pressed.emit())

	_interact_btn = _create_touch_button("interact", "USE", "interact", MenuTheme.TEXT_TITLE, 58.0)
	_interact_btn.pressed.connect(func(): interact_pressed.emit())

	_eat_btn = _create_touch_button("eat", "FLASK", "potion", Color(0.84, 0.26, 0.28), 52.0)
	_eat_btn.pressed.connect(func(): eat_pressed.emit())

	_fire_btn = _create_touch_button("fire", "CLEAVE", "sword", MenuTheme.BRONZE_EXP, 50.0)
	_fire_btn.pressed.connect(func(): skill_1_pressed.emit())

	_lock_btn = _create_touch_button("lock", "LOCK", "lock_on", MenuTheme.GOLD_STAMINA, 48.0)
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

	# Top-left: Floating Dark-Fantasy Crest Medallion + Crimson HP / Steel-Blue Stamina / EXP + Active Weapon
	_tl_panel = PanelContainer.new()
	_tl_panel.position = Vector2(16, 14)
	_tl_panel.custom_minimum_size = Vector2(268, 112)
	var tl_empty := StyleBoxEmpty.new()
	tl_empty.content_margin_left = 4
	tl_empty.content_margin_right = 4
	tl_empty.content_margin_top = 2
	tl_empty.content_margin_bottom = 2
	_tl_panel.add_theme_stylebox_override("panel", tl_empty)
	_root.add_child(_tl_panel)

	var tl_v := VBoxContainer.new()
	tl_v.add_theme_constant_override("separation", 4)
	_tl_panel.add_child(tl_v)

	var brand_lbl := Label.new()
	brand_lbl.text = "ETERNAL RUIN"
	brand_lbl.add_theme_font_size_override("font_size", 13)
	brand_lbl.add_theme_color_override("font_color", Color(0.94, 0.82, 0.54, 0.98))
	brand_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.03, 0.95))
	brand_lbl.add_theme_constant_override("outline_size", 4)
	tl_v.add_child(brand_lbl)

	var crest_row := HBoxContainer.new()
	crest_row.add_theme_constant_override("separation", 8)
	crest_row.alignment = BoxContainer.ALIGNMENT_CENTER
	tl_v.add_child(crest_row)

	var crest_tex := MenuTheme.load_ui_texture("res://assets/branding/controls/crest_emblem.png")
	if crest_tex != null:
		var crest_rect := TextureRect.new()
		crest_rect.texture = crest_tex
		crest_rect.custom_minimum_size = Vector2(46, 46)
		crest_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		crest_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		crest_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		crest_row.add_child(crest_rect)

	var bars_col := VBoxContainer.new()
	bars_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bars_col.add_theme_constant_override("separation", 4)
	crest_row.add_child(bars_col)

	_hp_bar = _make_bar(Color(0.72, 0.16, 0.15, 1.0), 13)
	bars_col.add_child(_hp_bar)

	_stamina_bar = _make_bar(Color(0.16, 0.42, 0.66, 1.0), 10)
	bars_col.add_child(_stamina_bar)

	_hunger_bar = _make_bar(MenuTheme.BRONZE_EXP, 6)
	bars_col.add_child(_hunger_bar)

	_weapon_row = HBoxContainer.new()
	_weapon_row.add_theme_constant_override("separation", 6)
	tl_v.add_child(_weapon_row)

	_level_badge = Label.new()
	_level_badge.text = "LV.1"
	_level_badge.add_theme_font_size_override("font_size", 12)
	_level_badge.add_theme_color_override("font_color", MenuTheme.TEXT_TITLE)
	_level_badge.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.03, 0.92))
	_level_badge.add_theme_constant_override("outline_size", 3)
	_weapon_row.add_child(_level_badge)

	_tl_weapon_icon = MenuTheme.make_icon_rect("sword", Vector2(16, 16), Color.WHITE)
	if _tl_weapon_icon != null:
		_weapon_row.add_child(_tl_weapon_icon)

	_weapon_label = Label.new()
	_weapon_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_weapon_label.clip_text = true
	_weapon_label.add_theme_font_size_override("font_size", 12)
	_weapon_label.add_theme_color_override("font_color", MenuTheme.TEXT_MAIN)
	_weapon_label.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.03, 0.90))
	_weapon_label.add_theme_constant_override("outline_size", 3)
	_weapon_label.text = "Bare Hands"
	_weapon_row.add_child(_weapon_label)

	_swap_btn = Button.new()
	_swap_btn.custom_minimum_size = Vector2(54, 24)
	_swap_btn.focus_mode = Control.FOCUS_NONE
	_swap_btn.text = "SWAP"
	MenuTheme.style_button(_swap_btn, Color(0.06, 0.065, 0.075, 0.84), MenuTheme.BORDER_GOLD, 10, 24)
	_swap_btn.pressed.connect(func(): swap_weapon_pressed.emit())
	_weapon_row.add_child(_swap_btn)

	# Compact Active Quest Tracker (positioned directly beneath _tl_panel)
	_quest_panel = PanelContainer.new()
	_quest_panel.add_theme_stylebox_override("panel", MenuTheme.panel_texture_box("panel_dark_gold", 12, 8, 16.0, Color(0.94, 0.90, 0.85, 0.90)))
	_quest_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_quest_panel)

	var qv := VBoxContainer.new()
	qv.add_theme_constant_override("separation", 2)
	qv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_quest_panel.add_child(qv)

	var q_hdr := HBoxContainer.new()
	q_hdr.add_theme_constant_override("separation", 5)
	q_hdr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	qv.add_child(q_hdr)
	var q_icon := MenuTheme.make_icon_rect("journal", Vector2(15, 15), MenuTheme.TEXT_TITLE)
	if q_icon != null:
		q_hdr.add_child(q_icon)

	_quest_title_lbl = Label.new()
	_quest_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_quest_title_lbl.clip_text = true
	_quest_title_lbl.add_theme_font_size_override("font_size", 13)
	_quest_title_lbl.add_theme_color_override("font_color", MenuTheme.TEXT_TITLE)
	_quest_title_lbl.text = "★ Prologue: Call of the Grove"
	_quest_title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	q_hdr.add_child(_quest_title_lbl)

	_quest_detail_lbl = Label.new()
	_quest_detail_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_quest_detail_lbl.add_theme_font_size_override("font_size", 11)
	_quest_detail_lbl.add_theme_color_override("font_color", MenuTheme.TEXT_MAIN)
	_quest_detail_lbl.text = "Speak with Elder Rowan at Sanctuary."
	_quest_detail_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	qv.add_child(_quest_detail_lbl)

	# Top-center: Biome, Day/Time, Weather & Coordinates
	_tc_panel = PanelContainer.new()
	_tc_panel.offset_left = 440
	_tc_panel.offset_right = 840
	_tc_panel.offset_top = 14
	_tc_panel.add_theme_stylebox_override("panel", MenuTheme.panel_texture_box("panel_wide", 14, 6, 16.0, Color(0.92, 0.88, 0.84, 0.90)))
	_root.add_child(_tc_panel)

	var tc_v := VBoxContainer.new()
	tc_v.add_theme_constant_override("separation", 2)
	_tc_panel.add_child(tc_v)

	var biome_row := HBoxContainer.new()
	biome_row.alignment = BoxContainer.ALIGNMENT_CENTER
	biome_row.add_theme_constant_override("separation", 6)
	tc_v.add_child(biome_row)
	var m_icon := MenuTheme.make_icon_rect("map", Vector2(18, 18), MenuTheme.TEXT_TITLE)
	if m_icon != null:
		biome_row.add_child(m_icon)

	_biome_label = Label.new()
	_biome_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_biome_label.add_theme_font_size_override("font_size", 18)
	_biome_label.add_theme_color_override("font_color", MenuTheme.TEXT_TITLE)
	_biome_label.text = "Grassland"
	biome_row.add_child(_biome_label)

	_env_label = Label.new()
	_env_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_env_label.add_theme_font_size_override("font_size", 13)
	_env_label.add_theme_color_override("font_color", MenuTheme.TEXT_MAIN)
	_env_label.text = "Day 1 • Day • Clear"
	tc_v.add_child(_env_label)

	_coords_label = Label.new()
	_coords_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_coords_label.add_theme_font_size_override("font_size", 11)
	_coords_label.add_theme_color_override("font_color", MenuTheme.TEXT_MUTED)
	_coords_label.text = "X: 0  Z: 0  •  Chunks: 0"
	tc_v.add_child(_coords_label)

	# Top-center Boss Health Bar (visible during Boss Encounters)
	_boss_panel = PanelContainer.new()
	_boss_panel.add_theme_stylebox_override("panel", MenuTheme.panel_texture_box("panel_dark_gold", 14, 10, 18.0, Color(1.0, 0.84, 0.84, 0.96)))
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
	_boss_name_lbl.add_theme_color_override("font_color", MenuTheme.TEXT_TITLE)
	_boss_name_lbl.text = "BOSS"
	_boss_name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bv.add_child(_boss_name_lbl)

	_boss_bar = _make_bar(MenuTheme.CRIMSON_HP, 14)
	_boss_bar.custom_minimum_size = Vector2(280, 14)
	_boss_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bv.add_child(_boss_bar)

	# Top-right: Quick RPG Controls + Circular Gold Pause Button (||) + Live Circular Compass Radar
	_tr_v = VBoxContainer.new()
	_tr_v.offset_left = 972
	_tr_v.offset_right = 1274
	_tr_v.offset_top = 14
	_tr_v.add_theme_constant_override("separation", 6)
	_tr_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_tr_v)

	var top_btns := HBoxContainer.new()
	top_btns.add_theme_constant_override("separation", 4)
	top_btns.alignment = BoxContainer.ALIGNMENT_END
	_tr_v.add_child(top_btns)

	_cam_btn = Button.new()
	_cam_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cam_btn.focus_mode = Control.FOCUS_NONE
	_cam_btn.text = "CAM"
	MenuTheme.style_button(_cam_btn, Color(0.055, 0.058, 0.068, 0.80), MenuTheme.BORDER_SUBTLE, 10, 34)
	_cam_btn.pressed.connect(func(): camera_toggle_pressed.emit())
	top_btns.add_child(_cam_btn)

	_rpg_btn = Button.new()
	_rpg_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rpg_btn.focus_mode = Control.FOCUS_NONE
	_rpg_btn.text = "STAT"
	MenuTheme.style_button(_rpg_btn, Color(0.055, 0.058, 0.068, 0.80), MenuTheme.BORDER_GOLD, 10, 34, "status")
	_rpg_btn.pressed.connect(func(): rpg_menu_requested.emit())
	top_btns.add_child(_rpg_btn)

	_journal_btn = Button.new()
	_journal_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_journal_btn.focus_mode = Control.FOCUS_NONE
	_journal_btn.text = "QST"
	MenuTheme.style_button(_journal_btn, Color(0.055, 0.058, 0.068, 0.80), MenuTheme.BORDER_SUBTLE, 10, 34, "journal")
	_journal_btn.pressed.connect(func(): journal_requested.emit())
	top_btns.add_child(_journal_btn)

	var inv_btn := Button.new()
	inv_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inv_btn.focus_mode = Control.FOCUS_NONE
	inv_btn.text = "INV"
	MenuTheme.style_button(inv_btn, Color(0.055, 0.058, 0.068, 0.80), MenuTheme.BORDER_SUBTLE, 10, 34, "inventory")
	inv_btn.pressed.connect(toggle_inventory)
	top_btns.add_child(inv_btn)

	var menu_btn := Button.new()
	menu_btn.custom_minimum_size = Vector2(38, 38)
	menu_btn.focus_mode = Control.FOCUS_NONE
	menu_btn.text = "II"
	menu_btn.add_theme_font_size_override("font_size", 14)
	menu_btn.add_theme_color_override("font_color", Color(0.96, 0.86, 0.58))
	var pause_sb := StyleBoxFlat.new()
	pause_sb.bg_color = Color(0.06, 0.065, 0.075, 0.84)
	pause_sb.border_color = Color(0.86, 0.73, 0.44, 0.94)
	pause_sb.set_border_width_all(2)
	pause_sb.set_corner_radius_all(19)
	var pause_hover := pause_sb.duplicate() as StyleBoxFlat
	pause_hover.bg_color = Color(0.16, 0.13, 0.08, 0.92)
	var pause_press := pause_sb.duplicate() as StyleBoxFlat
	pause_press.bg_color = Color(0.24, 0.19, 0.11, 0.96)
	menu_btn.add_theme_stylebox_override("normal", pause_sb)
	menu_btn.add_theme_stylebox_override("hover", pause_hover)
	menu_btn.add_theme_stylebox_override("pressed", pause_press)
	menu_btn.pressed.connect(open_menu)
	top_btns.add_child(menu_btn)

	var radar_row := HBoxContainer.new()
	radar_row.alignment = BoxContainer.ALIGNMENT_END
	radar_row.add_theme_constant_override("separation", 8)
	radar_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tr_v.add_child(radar_row)

	_res_panel = PanelContainer.new()
	_res_panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_res_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.055, 0.058, 0.068, 0.78), MenuTheme.BORDER_SUBTLE))
	_res_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	radar_row.add_child(_res_panel)

	var res_hb := HBoxContainer.new()
	res_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	res_hb.add_theme_constant_override("separation", 6)
	res_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_res_panel.add_child(res_hb)
	var pot_icon := MenuTheme.make_icon_rect("potion", Vector2(18, 18), Color(0.92, 0.36, 0.36))
	if pot_icon != null:
		res_hb.add_child(pot_icon)

	_res_label = Label.new()
	_res_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_res_label.add_theme_font_size_override("font_size", 11)
	_res_label.add_theme_color_override("font_color", MenuTheme.TEXT_TITLE)
	_res_label.text = "Gold: 0  •  Essence: 0\nCrimson Flasks: 0"
	_res_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	res_hb.add_child(_res_label)

	_compass_radar = CircularCompassRadar.new()
	_compass_radar.name = "CircularCompassRadar"
	_compass_radar.custom_minimum_size = Vector2(96, 96)
	_compass_radar.size = Vector2(96, 96)
	_compass_radar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	radar_row.add_child(_compass_radar)

	# Bottom-center Single Active Weapon Card (modern dark fantasy — no hotbar or multi-slot bar)
	_active_weapon_banner = PanelContainer.new()
	_active_weapon_banner.name = "ActiveWeaponBanner"
	_active_weapon_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var wb_sb := StyleBoxFlat.new()
	wb_sb.bg_color = Color(0.042, 0.046, 0.056, 0.90)
	wb_sb.border_color = Color(0.76, 0.62, 0.36, 0.92)
	wb_sb.set_border_width_all(2)
	wb_sb.set_corner_radius_all(6)
	wb_sb.content_margin_left = 8
	wb_sb.content_margin_right = 12
	wb_sb.content_margin_top = 6
	wb_sb.content_margin_bottom = 6
	wb_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
	wb_sb.shadow_size = 6
	wb_sb.shadow_offset = Vector2(0, 2)
	_active_weapon_banner.add_theme_stylebox_override("panel", wb_sb)
	_root.add_child(_active_weapon_banner)

	var wb_hb := HBoxContainer.new()
	wb_hb.alignment = BoxContainer.ALIGNMENT_BEGIN
	wb_hb.add_theme_constant_override("separation", 10)
	wb_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_active_weapon_banner.add_child(wb_hb)

	_active_weapon_icon_frame = PanelContainer.new()
	_active_weapon_icon_frame.custom_minimum_size = Vector2(46, 46)
	_active_weapon_icon_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_active_weapon_icon_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_active_weapon_icon_frame.add_theme_stylebox_override("panel", _weapon_icon_frame_style(MenuTheme.BORDER_GOLD))
	wb_hb.add_child(_active_weapon_icon_frame)

	_active_weapon_icon_rect = TextureRect.new()
	_active_weapon_icon_rect.custom_minimum_size = Vector2(38, 38)
	_active_weapon_icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_active_weapon_icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_active_weapon_icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_active_weapon_icon_rect.texture = MenuTheme.get_icon("sword")
	_active_weapon_icon_frame.add_child(_active_weapon_icon_rect)

	var wb_text_v := VBoxContainer.new()
	wb_text_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wb_text_v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	wb_text_v.add_theme_constant_override("separation", 1)
	wb_text_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wb_hb.add_child(wb_text_v)

	_active_weapon_sub_lbl = Label.new()
	_active_weapon_sub_lbl.text = "EQUIPPED WEAPON"
	_active_weapon_sub_lbl.clip_text = true
	_active_weapon_sub_lbl.add_theme_font_size_override("font_size", 10)
	_active_weapon_sub_lbl.add_theme_color_override("font_color", Color(0.76, 0.66, 0.46, 0.95))
	_active_weapon_sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wb_text_v.add_child(_active_weapon_sub_lbl)

	_active_weapon_banner_lbl = Label.new()
	_active_weapon_banner_lbl.clip_text = true
	_active_weapon_banner_lbl.add_theme_font_size_override("font_size", 14)
	_active_weapon_banner_lbl.add_theme_color_override("font_color", Color(0.95, 0.90, 0.78, 1.0))
	_active_weapon_banner_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.03, 0.92))
	_active_weapon_banner_lbl.add_theme_constant_override("outline_size", 3)
	_active_weapon_banner_lbl.text = "Bare Hands"
	_active_weapon_banner_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wb_text_v.add_child(_active_weapon_banner_lbl)

	# Floating animated item pickup notification banner
	_pickup_panel = PanelContainer.new()
	_pickup_panel.offset_left = 1000
	_pickup_panel.offset_right = 1264
	_pickup_panel.offset_top = _pickup_base_y
	_pickup_panel.offset_bottom = _pickup_base_y + 34.0
	_pickup_panel.add_theme_stylebox_override("panel", MenuTheme.panel_texture_box("panel_wide", 10, 6))
	_pickup_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pickup_panel.visible = false
	_root.add_child(_pickup_panel)

	_pickup_label = Label.new()
	_pickup_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pickup_label.add_theme_font_size_override("font_size", 14)
	_pickup_label.add_theme_color_override("font_color", MenuTheme.TEXT_TITLE)
	_pickup_label.text = "+1 Monster Essence"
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
	_toast_label.add_theme_color_override("font_color", MenuTheme.TEXT_TITLE)
	_toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_label.visible = false
	_root.add_child(_toast_label)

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
		if _tr_v.get_child_count() > 0 and _tr_v.get_child(0) is Control:
			common_hud.append(_tr_v.get_child(0) as Control)
		else:
			common_hud.append(_tr_v)
	if _active_weapon_banner != null:
		common_hud.append(_active_weapon_banner)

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
	_inv_overlay.color = Color(0.02, 0.03, 0.04, 0.86)
	_inv_overlay.visible = false
	_inv_overlay.modulate.a = 0.0
	add_child(_inv_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_inv_overlay.add_child(center)

	_inv_panel = PanelContainer.new()
	_inv_panel.custom_minimum_size = Vector2(680, 440)
	_inv_panel.add_theme_stylebox_override("panel", MenuTheme.panel_texture_box("panel_dark_gold", 22, 16))
	center.add_child(_inv_panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	_inv_panel.add_child(v)

	var hdr := HBoxContainer.new()
	hdr.alignment = BoxContainer.ALIGNMENT_CENTER
	hdr.add_theme_constant_override("separation", 8)
	v.add_child(hdr)
	var inv_icon := MenuTheme.make_icon_rect("inventory", Vector2(22, 22), MenuTheme.TEXT_TITLE)
	if inv_icon != null:
		hdr.add_child(inv_icon)
	var title := Label.new()
	title.text = "ETERNAL RUIN • INVENTORY & GEAR"
	title.add_theme_font_size_override("font_size", 21)
	title.add_theme_color_override("font_color", MenuTheme.TEXT_TITLE)
	hdr.add_child(title)

	_inv_summary_label = Label.new()
	_inv_summary_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_inv_summary_label.add_theme_font_size_override("font_size", 14)
	_inv_summary_label.add_theme_color_override("font_color", MenuTheme.TEXT_MAIN)
	_inv_summary_label.text = "Tap a Weapon or Armor to equip, or tap Crimson Flask to heal:"
	v.add_child(_inv_summary_label)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)

	_inv_grid = GridContainer.new()
	_inv_grid.columns = 3
	_inv_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_inv_grid.add_theme_constant_override("h_separation", 8)
	_inv_grid.add_theme_constant_override("v_separation", 8)
	scroll.add_child(_inv_grid)

	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.add_theme_constant_override("separation", 12)
	v.add_child(foot)

	var close_btn := Button.new()
	close_btn.custom_minimum_size = Vector2(240, 42)
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.text = "CLOSE [TAB / I]"
	MenuTheme.style_button(close_btn, MenuTheme.BG_CARD, MenuTheme.BORDER_GOLD, 15, 42)
	close_btn.pressed.connect(close_inventory)
	foot.add_child(close_btn)


func _refresh_inventory_modal() -> void:
	if _inv_grid == null:
		return
	if _inv_summary_label != null:
		if _world_ref != null and _world_ref.player != null and _world_ref.player.rpg_equipment != null:
			var eq: RPGEquipment = _world_ref.player.rpg_equipment
			_inv_summary_label.text = "Gold: %d  •  Essence: %d  •  Active Weapon: %s  •  Armor: %s" % [
				eq.gold,
				eq.monster_essence,
				eq.get_weapon_display_name(eq.equipped_weapon_id),
				eq.get_armor_display_name(eq.equipped_armor_id),
			]
		else:
			_inv_summary_label.text = "Tap a Weapon or Armor to equip, or tap Crimson Flask to heal:"

	for ch in _inv_grid.get_children():
		ch.queue_free()

	var catalog: Array = []
	if _world_ref != null and _world_ref.player != null and _world_ref.player.has_method("get_inventory_catalog_state"):
		catalog = _world_ref.player.get_inventory_catalog_state()

	for entry_v in catalog:
		var entry: Dictionary = entry_v as Dictionary
		var item_id: String = String(entry.get("id", ""))
		if item_id == "":
			continue
		var kind: String = String(entry.get("kind", ""))
		var is_equipped: bool = bool(entry.get("equipped", false))
		var cnt: int = int(entry.get("count", -1))
		var avail: bool = bool(entry.get("available", true))
		var accent: Color = entry.get("accent", Color(0.75, 0.82, 0.85)) as Color

		var card := Button.new()
		card.custom_minimum_size = Vector2(190, 68)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.focus_mode = Control.FOCUS_NONE
		card.add_theme_stylebox_override("normal", _item_card_style(is_equipped, accent, not avail))
		card.add_theme_stylebox_override("hover", _item_card_style(is_equipped, accent.lightened(0.15), not avail))
		card.pressed.connect(func():
			if _world_ref == null or _world_ref.player == null:
				return
			if kind == "weapon":
				_world_ref.player.equip_rpg_weapon(item_id)
				show_toast("Equipped: " + String(entry.get("name", item_id)))
			elif kind == "armor":
				_world_ref.player.equip_rpg_armor(item_id)
			elif kind == "potion":
				_world_ref.player.use_health_potion()
			_refresh_inventory_modal()
		)
		_attach_button_anim(card)
		_inv_grid.add_child(card)

		var hb := HBoxContainer.new()
		hb.set_anchors_preset(Control.PRESET_FULL_RECT)
		hb.offset_left = 8
		hb.offset_right = -8
		hb.offset_top = 5
		hb.offset_bottom = -5
		hb.add_theme_constant_override("separation", 8)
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
		n_lbl.text = ("%s%s" % ["★ " if is_equipped else "", String(entry.get("short_name", item_id))])
		n_lbl.clip_text = true
		n_lbl.add_theme_font_size_override("font_size", 14)
		n_lbl.add_theme_color_override("font_color", Color(0.98, 0.90, 0.46) if is_equipped else (Color(0.96, 0.96, 0.88) if avail else Color(0.62, 0.65, 0.65)))
		n_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		txt_v.add_child(n_lbl)

		var c_lbl := Label.new()
		if cnt >= 0:
			c_lbl.text = "Qty: %d • Tap to Heal" % cnt
		elif is_equipped:
			c_lbl.text = "EQUIPPED • " + String(entry.get("desc", ""))
		else:
			c_lbl.text = String(entry.get("desc", "Tap to Equip"))
		c_lbl.clip_text = true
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
	_menu_overlay.color = Color(0.02, 0.03, 0.04, 0.88)
	_menu_overlay.visible = false
	_menu_overlay.modulate.a = 0.0
	add_child(_menu_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu_overlay.add_child(center)

	_menu_panel = PanelContainer.new()
	_menu_panel.custom_minimum_size = Vector2(580, 470)
	_menu_panel.add_theme_stylebox_override("panel", MenuTheme.panel_texture_box("panel_dark_gold", 24, 18))
	center.add_child(_menu_panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	_menu_panel.add_child(v)

	var hdr := HBoxContainer.new()
	hdr.alignment = BoxContainer.ALIGNMENT_CENTER
	hdr.add_theme_constant_override("separation", 8)
	v.add_child(hdr)
	var m_icon := MenuTheme.make_icon_rect("settings", Vector2(22, 22), MenuTheme.TEXT_TITLE)
	if m_icon != null:
		hdr.add_child(m_icon)
	var title := Label.new()
	title.text = "ETERNAL RUIN — COMMAND MENU"
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", MenuTheme.TEXT_TITLE)
	hdr.add_child(title)

	var hint := Label.new()
	hint.text = "PC: WASD Move • Shift Sprint • Space Jump • LMB/H Attack & Heavy • T/MMB Lock-On • C Roll • E Interact/Waystone • Q Cleave • R Mend • F Flask • K RPG • Tab Inv • V Cam\nMobile: Left Joystick + Sprint • Right Swipe Camera + Attack/Heavy/Roll/Lock/Flask/Skill Buttons • Customize in Control Settings"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", 12)
	hint.add_theme_color_override("font_color", MenuTheme.TEXT_MUTED)
	v.add_child(hint)

	# Checkpoint Save / Load
	var sl_row := HBoxContainer.new()
	sl_row.add_theme_constant_override("separation", 10)
	v.add_child(sl_row)

	var save_btn := Button.new()
	save_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save_btn.text = "SAVE PROGRESS"
	MenuTheme.style_button(save_btn, MenuTheme.BG_CARD, MenuTheme.BORDER_GOLD, 15, 42, "sword")
	save_btn.pressed.connect(func(): save_requested.emit())
	sl_row.add_child(save_btn)

	var load_btn := Button.new()
	load_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	load_btn.text = "LOAD LAST SAVE"
	MenuTheme.style_button(load_btn, MenuTheme.BG_CARD, MenuTheme.BORDER_SUBTLE, 15, 42, "inventory")
	load_btn.pressed.connect(func():
		close_menu()
		load_requested.emit()
	)
	sl_row.add_child(load_btn)

	# Control Settings & Custom Layout Button
	var ctrl_btn := Button.new()
	ctrl_btn.text = "CONTROL SETTINGS & CUSTOM LAYOUT"
	MenuTheme.style_button(ctrl_btn, MenuTheme.BG_CARD_ACTIVE, MenuTheme.BORDER_GOLD, 15, 44, "settings")
	ctrl_btn.pressed.connect(open_control_settings)
	v.add_child(ctrl_btn)

	# Performance Preset Selector
	_preset_label = Label.new()
	_preset_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_preset_label.add_theme_font_size_override("font_size", 14)
	_preset_label.add_theme_color_override("font_color", MenuTheme.TEXT_TITLE)
	_preset_label.text = "Graphics Preset: Medium"
	v.add_child(_preset_label)

	var p_row := HBoxContainer.new()
	p_row.add_theme_constant_override("separation", 8)
	v.add_child(p_row)
	for pname in PerformanceManager.PRESET_NAMES:
		var pb := Button.new()
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pb.text = pname
		MenuTheme.style_button(pb, MenuTheme.BG_CARD, MenuTheme.BORDER_SUBTLE, 14, 38)
		pb.pressed.connect(func():
			_preset_label.text = "Graphics Preset: " + pname
			preset_selected.emit(pname)
		)
		p_row.add_child(pb)

	# Weather & Audio toggles
	var misc_row := HBoxContainer.new()
	misc_row.add_theme_constant_override("separation", 10)
	v.add_child(misc_row)

	_weather_btn = Button.new()
	_weather_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_weather_btn.text = "CYCLE WEATHER"
	MenuTheme.style_button(_weather_btn, MenuTheme.BG_CARD, MenuTheme.BORDER_SUBTLE, 14, 40)
	_weather_btn.pressed.connect(func(): weather_cycle_requested.emit())
	misc_row.add_child(_weather_btn)

	_mute_btn = Button.new()
	_mute_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mute_btn.text = "AUDIO: ON"
	MenuTheme.style_button(_mute_btn, MenuTheme.BG_CARD, MenuTheme.BORDER_SUBTLE, 14, 40)
	_mute_btn.pressed.connect(func():
		var am := get_node_or_null("/root/AudioManager")
		if am != null:
			am.set_muted(not bool(am.muted))
			_mute_btn.text = "AUDIO: OFF" if bool(am.muted) else "AUDIO: ON"
	)
	misc_row.add_child(_mute_btn)

	var foot_row := HBoxContainer.new()
	foot_row.add_theme_constant_override("separation", 10)
	v.add_child(foot_row)

	var main_menu_btn := Button.new()
	main_menu_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_menu_btn.text = "SAVE & MAIN MENU"
	MenuTheme.style_danger_button(main_menu_btn, 15, 46, "exit")
	main_menu_btn.pressed.connect(func():
		close_menu()
		return_to_menu_requested.emit()
	)
	foot_row.add_child(main_menu_btn)

	var resume_btn := Button.new()
	resume_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	resume_btn.text = "RESUME ADVENTURE"
	MenuTheme.style_primary_button(resume_btn, 17, 46, "sword")
	resume_btn.pressed.connect(close_menu)
	foot_row.add_child(resume_btn)


func _build_control_settings_modal() -> void:
	_ctrl_overlay = ColorRect.new()
	_ctrl_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ctrl_overlay.color = Color(0.02, 0.03, 0.04, 0.88)
	_ctrl_overlay.visible = false
	_ctrl_overlay.modulate.a = 0.0
	add_child(_ctrl_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ctrl_overlay.add_child(center)

	_ctrl_panel = PanelContainer.new()
	_ctrl_panel.custom_minimum_size = Vector2(620, 500)
	_ctrl_panel.add_theme_stylebox_override("panel", MenuTheme.panel_texture_box("panel_dark_gold", 22, 16))
	center.add_child(_ctrl_panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	_ctrl_panel.add_child(v)

	var title := Label.new()
	title.text = "CONTROL SETTINGS"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", MenuTheme.TEXT_TITLE)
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
	edit_btn.text = "CUSTOMIZE BUTTON POSITIONS (DRAG LAYOUT)"
	MenuTheme.style_button(edit_btn, MenuTheme.BG_CARD_ACTIVE, MenuTheme.BORDER_GOLD, 15, 44, "settings")
	edit_btn.pressed.connect(open_layout_editor)
	v.add_child(edit_btn)

	# Footer: Reset Defaults + Save & Back
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 12)
	v.add_child(foot)

	var reset_btn := Button.new()
	reset_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reset_btn.text = "RESET DEFAULTS"
	MenuTheme.style_danger_button(reset_btn, 15, 44)
	reset_btn.pressed.connect(func():
		if control_settings == null:
			return
		control_settings.reset_defaults(true)
		_emit_control_settings_changed()
		show_toast("Controls Reset to Defaults")
	)
	foot.add_child(reset_btn)

	var done_btn := Button.new()
	done_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	done_btn.text = "SAVE & BACK"
	MenuTheme.style_primary_button(done_btn, 16, 44)
	done_btn.pressed.connect(func(): close_control_settings(true))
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


func set_rpg_state(level: int, cur_exp: int, next_exp: int, gold: int, potions: int, sp: int, essence: int = 0) -> void:
	_rpg_mode_bars = true
	_rpg_level = level
	_rpg_gold = gold
	_rpg_potions = potions
	_rpg_sp = sp
	_rpg_essence = essence
	if _level_badge != null:
		_level_badge.text = "LV.%d" % level
	if _hunger_bar != null:
		_hunger_bar.max_value = maxf(1.0, float(next_exp))
		_target_hunger = clampf(float(cur_exp), 0.0, _hunger_bar.max_value)
		if not _stats_initialized:
			_hunger_bar.value = _target_hunger
	if _rpg_btn != null:
		_rpg_btn.text = ("STAT*" if sp > 0 else "STAT")
		if sp > 0:
			MenuTheme.style_button(_rpg_btn, MenuTheme.BG_CARD_ACTIVE, MenuTheme.BORDER_GOLD, 11, 36, "status")
		else:
			MenuTheme.style_button(_rpg_btn, MenuTheme.BG_CARD, MenuTheme.BORDER_GOLD, 11, 36, "status")
	if _eat_btn != null:
		_eat_btn.set_label_and_icon("FLASK %d" % potions if potions > 0 else "FLASK", "potion", Color(0.84, 0.26, 0.28) if potions > 0 else Color(0.50, 0.46, 0.44))
	_refresh_resource_label()


func set_quest_tracker(info: Dictionary) -> void:
	if _quest_panel == null or _quest_title_lbl == null or _quest_detail_lbl == null:
		return
	var chapter: String = String(info.get("chapter", "Quest"))
	var title: String = String(info.get("title", "Explore Eternal Ruin"))
	var detail: String = String(info.get("detail", ""))
	var ready: bool = bool(info.get("ready", false))
	_quest_title_lbl.text = "%s %s: %s" % ["✓" if ready else "★", chapter, title]
	_quest_title_lbl.add_theme_color_override("font_color", Color(0.68, 0.90, 0.56) if ready else MenuTheme.TEXT_TITLE)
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
			_fire_btn.set_label_and_icon("%.1fs" % cd1, "sword", Color(0.46, 0.36, 0.32))
		else:
			_fire_btn.set_label_and_icon("CLEAVE", "sword", MenuTheme.BRONZE_EXP)
	if _wall_btn != null:
		if cd3 > 0.05:
			_wall_btn.set_label_and_icon("%.1fs" % cd3, "dodge", Color(0.38, 0.38, 0.42))
		else:
			_wall_btn.set_label_and_icon("DODGE", "dodge", MenuTheme.BORDER_GOLD)


func set_lock_on_state(target_name: String, locked: bool) -> void:
	if _lock_btn != null:
		_lock_btn.set_toggled_active(locked)
		_lock_btn.set_label_and_icon("UNLOCK" if locked else "LOCK", "lock_on", MenuTheme.TEXT_TITLE if locked else MenuTheme.GOLD_STAMINA)
	if _lock_label != null:
		_lock_label.text = target_name
	if _lock_reticle != null and not locked:
		_lock_reticle.visible = false


func _refresh_resource_label() -> void:
	if _res_label == null:
		return
	_res_label.text = "Gold: %d  •  Essence: %d\nCrimson Flasks: %d" % [_rpg_gold, _rpg_essence, _rpg_potions]


func set_inventory(_w: int, _s: int, _o: int, _b: int) -> void:
	_refresh_resource_label()


func set_loadout(active_name: String, backup_name: String) -> void:
	var info := _resolve_weapon_info(active_name)
	var wid: String = String(info.get("id", ""))
	var rarity: String = String(info.get("rarity", ""))
	var rarity_col: Color = info.get("accent", MenuTheme.BORDER_GOLD) as Color
	var w_tex := _load_weapon_icon(wid)

	if _weapon_label != null:
		_weapon_label.text = active_name
	if _tl_weapon_icon != null:
		_tl_weapon_icon.texture = w_tex
		_tl_weapon_icon.modulate = Color.WHITE if wid != "" else MenuTheme.TEXT_TITLE
	if _active_weapon_banner_lbl != null:
		_active_weapon_banner_lbl.text = active_name
	if _active_weapon_sub_lbl != null:
		if wid == "":
			_active_weapon_sub_lbl.text = "UNARMED"
			_active_weapon_sub_lbl.add_theme_color_override("font_color", MenuTheme.TEXT_MUTED)
		else:
			_active_weapon_sub_lbl.text = "EQUIPPED • " + rarity.to_upper()
			_active_weapon_sub_lbl.add_theme_color_override("font_color", rarity_col.lerp(Color(0.95, 0.88, 0.72), 0.25))
	if _active_weapon_icon_rect != null:
		_active_weapon_icon_rect.texture = w_tex
		_active_weapon_icon_rect.modulate = Color.WHITE if wid != "" else Color(0.75, 0.70, 0.60, 0.78)
	if _active_weapon_icon_frame != null:
		_active_weapon_icon_frame.add_theme_stylebox_override("panel", _weapon_icon_frame_style(rarity_col))
	if _swap_btn != null:
		_swap_btn.text = "SWAP" if backup_name == "" else backup_name.left(6).to_upper()
	if _weapon_row != null and is_inside_tree():
		_weapon_row.modulate = Color(1.0, 1.0, 1.0, 0.45)
		var tw := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_property(_weapon_row, "modulate", Color.WHITE, 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if _active_weapon_banner != null and is_inside_tree():
		_active_weapon_banner.pivot_offset = _active_weapon_banner.size * 0.5
		_active_weapon_banner.scale = Vector2(0.96, 0.96)
		var tw2 := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw2.tween_property(_active_weapon_banner, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _resolve_weapon_info(active_name: String) -> Dictionary:
	var clean := active_name.strip_edges()
	var plus_idx := clean.find(" +")
	if plus_idx != -1:
		clean = clean.substr(0, plus_idx).strip_edges()

	# First check live player equipment if names match
	if _world_ref != null and _world_ref.get("player") != null and _world_ref.player.get("rpg_equipment") != null:
		var eq: RPGEquipment = _world_ref.player.rpg_equipment as RPGEquipment
		var eq_id := eq.equipped_weapon_id
		if eq_id != "" and RPGEquipment.WEAPON_CATALOG.has(eq_id):
			var eq_cfg: Dictionary = RPGEquipment.WEAPON_CATALOG[eq_id] as Dictionary
			if clean == "" or String(eq_cfg.get("name", "")) == clean or String(eq_cfg.get("short_name", "")) == clean:
				return {
					"id": eq_id,
					"rarity": String(eq_cfg.get("rarity", "Common")),
					"accent": _rarity_border_color(String(eq_cfg.get("rarity", "Common"))),
				}

	# Match against RPGEquipment catalog by display name or short_name (works in standalone tests too)
	for wid_v in RPGEquipment.WEAPON_CATALOG.keys():
		var wid := String(wid_v)
		var cfg: Dictionary = RPGEquipment.WEAPON_CATALOG[wid] as Dictionary
		if String(cfg.get("name", "")) == clean or String(cfg.get("short_name", "")) == clean:
			var rar := String(cfg.get("rarity", "Common"))
			return {
				"id": wid,
				"rarity": rar,
				"accent": _rarity_border_color(rar),
			}

	return {
		"id": "",
		"rarity": "Common",
		"accent": MenuTheme.BORDER_SUBTLE,
	}


func _rarity_border_color(rarity: String) -> Color:
	match rarity:
		"Legendary":
			return Color(0.96, 0.76, 0.28, 0.98)
		"Epic":
			return Color(0.74, 0.44, 0.92, 0.96)
		"Rare":
			return Color(0.38, 0.72, 0.96, 0.96)
		_:
			return Color(0.76, 0.64, 0.40, 0.92)


func _load_weapon_icon(weapon_id: String) -> Texture2D:
	if weapon_id != "":
		var tex := MenuTheme.load_ui_texture("res://assets/branding/weapons/%s.png" % weapon_id)
		if tex != null:
			return tex
	return MenuTheme.get_icon("sword")


func _weapon_icon_frame_style(border_col: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.025, 0.028, 0.036, 0.96)
	sb.border_color = border_col
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 3
	sb.content_margin_right = 3
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	return sb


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
		if _world_ref.player.camera_manager != null:
			var cam_m: CameraManager = _world_ref.player.camera_manager as CameraManager
			if _compass_radar != null and _compass_radar.has_method("set_heading"):
				_compass_radar.call("set_heading", -cam_m.yaw)
			if _lock_reticle != null:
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


func _item_card_style(is_active: bool, accent: Color, dimmed: bool) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	if is_active:
		sb.bg_color = MenuTheme.BG_CARD_ACTIVE
		sb.border_color = MenuTheme.BORDER_GOLD
		sb.set_border_width_all(3)
	else:
		sb.bg_color = Color(MenuTheme.BG_CARD.r, MenuTheme.BG_CARD.g, MenuTheme.BG_CARD.b, 0.66 if dimmed else 0.90)
		sb.border_color = Color(accent.r * 0.68, accent.g * 0.68, accent.b * 0.68, 0.42 if dimmed else 0.78)
		sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	return sb


func _make_bar(col: Color, h: int) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.custom_minimum_size = Vector2(168, h)
	bar.show_percentage = false
	var fill := StyleBoxFlat.new()
	fill.bg_color = col
	fill.set_corner_radius_all(2)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.04, 0.045, 0.055, 0.88)
	bg.border_color = Color(0.76, 0.62, 0.36, 0.92)
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(2)
	bar.add_theme_stylebox_override("fill", fill)
	bar.add_theme_stylebox_override("background", bg)
	return bar


func _make_labeled_bar(tag: String, bar: ProgressBar, icon_name: String = "") -> HBoxContainer:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	if icon_name != "":
		var icon_r := MenuTheme.make_icon_rect(icon_name, Vector2(16, 16), MenuTheme.TEXT_TITLE)
		if icon_r != null:
			hb.add_child(icon_r)
	var lbl := Label.new()
	lbl.custom_minimum_size = Vector2(32, 0)
	lbl.text = tag
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.add_theme_color_override("font_color", MenuTheme.TEXT_MAIN)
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


class CircularCompassRadar extends Control:
	var heading_rad: float = 0.0

	func set_heading(rad: float) -> void:
		if absf(heading_rad - rad) > 0.008:
			heading_rad = rad
			queue_redraw()

	func _draw() -> void:
		var r := minf(size.x, size.y) * 0.5 - 3.0
		if r < 12.0:
			return
		var c := size * 0.5
		var gold_outer := Color(0.84, 0.72, 0.44, 0.88)
		var gold_bright := Color(0.98, 0.88, 0.58, 0.96)

		# Translucent dark obsidian disc
		draw_circle(c, r + 2.0, Color(0.02, 0.02, 0.03, 0.34))
		draw_circle(c, r, Color(0.06, 0.065, 0.075, 0.62))

		# Subtle forward view-cone wedge pointing upward (player look direction)
		var cone_pts := PackedVector2Array([c])
		var cone_half := 0.46
		for i in range(9):
			var a := -PI * 0.5 - cone_half + (cone_half * 2.0) * (float(i) / 8.0)
			cone_pts.append(c + Vector2(cos(a), sin(a)) * (r - 2.0))
		draw_colored_polygon(cone_pts, Color(0.86, 0.76, 0.52, 0.11))

		# Subtle inner ring & outer antique-gold rim
		draw_arc(c, r * 0.62, 0.0, TAU, 36, Color(0.76, 0.64, 0.38, 0.16), 1.0, true)
		draw_arc(c, r, 0.0, TAU, 48, gold_outer, 2.0, true)

		# 4 cardinal diamond ticks rotating with world North
		for i in range(4):
			var ang := heading_rad + float(i) * (PI * 0.5) - PI * 0.5
			var dir := Vector2(cos(ang), sin(ang))
			var perp := Vector2(-dir.y, dir.x)
			var tc := c + dir * r
			var ds := 3.6 if i == 0 else 2.6
			var stud := PackedVector2Array([
				tc + dir * ds,
				tc + perp * (ds * 0.72),
				tc - dir * ds,
				tc - perp * (ds * 0.72),
			])
			draw_colored_polygon(stud, gold_bright if i == 0 else gold_outer)

		# Crisp centered golden player directional arrow
		var arrow := PackedVector2Array([
			c + Vector2(0.0, -10.0),
			c + Vector2(6.5, 8.0),
			c + Vector2(0.0, 4.2),
			c + Vector2(-6.5, 8.0),
		])
		draw_colored_polygon(arrow, gold_bright)
