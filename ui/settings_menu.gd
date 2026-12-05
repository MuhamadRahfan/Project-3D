class_name SettingsMenu
extends Node

var _bg: MenuBackground3D = null
var _ui_layer: CanvasLayer = null
var _fade_curtain: ColorRect = null

var _tab_btns: Dictionary = {}
var _tab_pages: Dictionary = {}
var _active_tab: String = "graphics"

# Graphics & Camera widgets
var _gfx_btns: Dictionary = {}
var _res_btn: Button = null
var _fs_btn: Button = null
var _rd_slider: HSlider = null
var _rd_val: Label = null
var _cam_mode_btn: Button = null

# Audio widgets
var _sfx_slider: HSlider = null
var _sfx_val: Label = null
var _bgm_slider: HSlider = null
var _bgm_val: Label = null

# Controls widgets
var _cam_sens_slider: HSlider = null
var _cam_sens_val: Label = null
var _joy_sens_slider: HSlider = null
var _joy_sens_val: Label = null
var _btn_size_slider: HSlider = null
var _btn_size_val: Label = null
var _btn_op_slider: HSlider = null
var _btn_op_val: Label = null
var _inv_y_btn: Button = null
var _inv_x_btn: Button = null
var _sprint_btn: Button = null
var _touch_btn: Button = null
var _status_lbl: Label = null

var _syncing: bool = false
var _built: bool = false
var _transitioning: bool = false


func _ready() -> void:
	ensure_built()
	var sess := get_node_or_null("/root/GameSession")
	if sess != null and sess.has_method("ensure_initialized"):
		sess.call("ensure_initialized")
	_sync_all_widgets()
	_switch_tab("graphics")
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
	backdrop.color = Color(0.02, 0.04, 0.04, 0.66)
	_ui_layer.add_child(backdrop)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	var sm := MenuTheme.compute_safe_margin(get_viewport() if is_inside_tree() else null)
	margin.add_theme_constant_override("margin_left", int(sm.x) + 34)
	margin.add_theme_constant_override("margin_top", int(sm.y) + 16)
	margin.add_theme_constant_override("margin_right", int(sm.z) + 34)
	margin.add_theme_constant_override("margin_bottom", int(sm.w) + 16)
	_ui_layer.add_child(margin)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", MenuTheme.panel_texture_box("panel_dark_gold", 22, 16))
	margin.add_child(panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)

	var title_row := HBoxContainer.new()
	title_row.alignment = BoxContainer.ALIGNMENT_CENTER
	title_row.add_theme_constant_override("separation", 10)
	v.add_child(title_row)
	var s_icon := MenuTheme.make_icon_rect("settings", Vector2(24, 24), MenuTheme.TEXT_TITLE)
	if s_icon != null:
		title_row.add_child(s_icon)
	var title := Label.new()
	title.text = "ETERNAL RUIN • SETTINGS"
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", MenuTheme.TEXT_TITLE)
	title_row.add_child(title)

	# Tab Selector Row
	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 10)
	v.add_child(tab_row)

	for tinfo in [
		{"id": "graphics", "label": "GRAPHICS & CAMERA"},
		{"id": "audio", "label": "AUDIO & VOLUME"},
		{"id": "controls", "label": "CONTROLS & LAYOUT"},
	]:
		var tid: String = String(tinfo["id"])
		var tb := Button.new()
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.text = String(tinfo["label"])
		MenuTheme.style_button(tb, MenuTheme.BG_CARD, MenuTheme.BORDER_SUBTLE, 15, 42)
		tb.pressed.connect(func(): _switch_tab(tid))
		tab_row.add_child(tb)
		_tab_btns[tid] = tb

	# Scrollable Content Container
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)

	var pages_holder := VBoxContainer.new()
	pages_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(pages_holder)

	_build_graphics_tab(pages_holder)
	_build_audio_tab(pages_holder)
	_build_controls_tab(pages_holder)

	_status_lbl = Label.new()
	_status_lbl.text = "Settings are saved automatically across your Eternal Ruin adventure."
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_lbl.add_theme_font_size_override("font_size", 12)
	_status_lbl.add_theme_color_override("font_color", MenuTheme.TEXT_MUTED)
	v.add_child(_status_lbl)

	# Footer Actions
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 12)
	v.add_child(foot)

	var reset_btn := Button.new()
	reset_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reset_btn.text = "RESET ALL DEFAULTS"
	MenuTheme.style_danger_button(reset_btn, 15, 46, "exit")
	reset_btn.pressed.connect(_on_reset_defaults)
	foot.add_child(reset_btn)

	var save_btn := Button.new()
	save_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save_btn.text = "SAVE & BACK"
	MenuTheme.style_primary_button(save_btn, 18, 46, "settings")
	save_btn.pressed.connect(_on_save_and_back)
	foot.add_child(save_btn)

	_fade_curtain = MenuTheme.create_fade_curtain(_ui_layer)


func _build_graphics_tab(parent: Control) -> void:
	var page := VBoxContainer.new()
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.add_theme_constant_override("separation", 12)
	parent.add_child(page)
	_tab_pages["graphics"] = page

	var gq_lbl := Label.new()
	gq_lbl.text = "Graphics Quality Preset"
	gq_lbl.add_theme_font_size_override("font_size", 16)
	gq_lbl.add_theme_color_override("font_color", MenuTheme.TEXT_TITLE)
	page.add_child(gq_lbl)

	var gq_row := HBoxContainer.new()
	gq_row.add_theme_constant_override("separation", 8)
	page.add_child(gq_row)
	for pname in PerformanceManager.PRESET_NAMES:
		var pb := Button.new()
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pb.text = pname
		MenuTheme.style_button(pb, MenuTheme.BG_CARD, MenuTheme.BORDER_SUBTLE, 15, 42)
		pb.pressed.connect(func():
			var gs := _get_game_settings()
			if gs != null:
				gs.set_graphics_quality(pname)
				_apply_and_sync()
		)
		gq_row.add_child(pb)
		_gfx_btns[pname] = pb

	# Resolution & Fullscreen
	var res_row := HBoxContainer.new()
	res_row.add_theme_constant_override("separation", 10)
	page.add_child(res_row)

	_res_btn = Button.new()
	_res_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_res_btn.text = "Resolution: Native HD (100%)"
	MenuTheme.style_button(_res_btn, MenuTheme.BG_CARD, MenuTheme.BORDER_SUBTLE, 15, 44)
	_res_btn.pressed.connect(func():
		var gs := _get_game_settings()
		if gs != null:
			gs.set_resolution_index((gs.resolution_index + 1) % GameSettings.RESOLUTION_PRESETS.size())
			_apply_and_sync()
	)
	res_row.add_child(_res_btn)

	_fs_btn = Button.new()
	_fs_btn.custom_minimum_size = Vector2(210, 44)
	_fs_btn.text = "Fullscreen: OFF"
	MenuTheme.style_button(_fs_btn, MenuTheme.BG_CARD, MenuTheme.BORDER_SUBTLE, 15, 44)
	_fs_btn.pressed.connect(func():
		var gs := _get_game_settings()
		if gs != null:
			gs.set_fullscreen(not gs.fullscreen)
			_apply_and_sync()
	)
	res_row.add_child(_fs_btn)

	# Render Distance Slider
	var rd_pair := _make_slider_row("Render Distance", 2.0, 6.0, 1.0, 3.0)
	page.add_child(rd_pair["row"] as HBoxContainer)
	_rd_slider = rd_pair["slider"] as HSlider
	_rd_val = rd_pair["val"] as Label
	_rd_slider.value_changed.connect(func(val: float):
		if _syncing:
			return
		var gs := _get_game_settings()
		if gs != null:
			gs.set_render_distance(int(round(val)))
			_apply_and_sync()
	)

	# Default Camera Perspective (Third Person / First Person)
	_cam_mode_btn = Button.new()
	_cam_mode_btn.text = "Default Perspective: Third Person (TPP)"
	MenuTheme.style_button(_cam_mode_btn, MenuTheme.BG_CARD, MenuTheme.BORDER_SUBTLE, 16, 46)
	_cam_mode_btn.pressed.connect(func():
		var gs := _get_game_settings()
		if gs != null:
			gs.set_default_camera_mode("TPP" if gs.default_camera_mode == "FPP" else "FPP")
			_apply_and_sync()
	)
	page.add_child(_cam_mode_btn)


func _build_audio_tab(parent: Control) -> void:
	var page := VBoxContainer.new()
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.add_theme_constant_override("separation", 16)
	parent.add_child(page)
	_tab_pages["audio"] = page

	var sfx_pair := _make_slider_row("Sound Effects Volume", 0.0, 1.0, 0.05, 0.85)
	page.add_child(sfx_pair["row"] as HBoxContainer)
	_sfx_slider = sfx_pair["slider"] as HSlider
	_sfx_val = sfx_pair["val"] as Label
	_sfx_slider.value_changed.connect(func(val: float):
		if _syncing:
			return
		var gs := _get_game_settings()
		if gs != null:
			gs.set_sound_volume(val)
			_apply_and_sync()
	)

	var bgm_pair := _make_slider_row("Music Volume", 0.0, 1.0, 0.05, 0.65)
	page.add_child(bgm_pair["row"] as HBoxContainer)
	_bgm_slider = bgm_pair["slider"] as HSlider
	_bgm_val = bgm_pair["val"] as Label
	_bgm_slider.value_changed.connect(func(val: float):
		if _syncing:
			return
		var gs := _get_game_settings()
		if gs != null:
			gs.set_music_volume(val)
			_apply_and_sync()
	)

	var test_btn := Button.new()
	test_btn.text = "PLAY TEST SOUND"
	MenuTheme.style_button(test_btn, MenuTheme.BG_CARD, MenuTheme.BORDER_SUBTLE, 15, 44)
	test_btn.pressed.connect(func():
		var am := get_node_or_null("/root/AudioManager")
		if am != null and am.has_method("play_sfx"):
			am.call("play_sfx", "pickup_chime", -3.0, 0.05)
	)
	page.add_child(test_btn)


func _build_controls_tab(parent: Control) -> void:
	var page := VBoxContainer.new()
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.add_theme_constant_override("separation", 10)
	parent.add_child(page)
	_tab_pages["controls"] = page

	var cs_pair := _make_slider_row("Camera Sensitivity", 0.25, 2.5, 0.05, 1.0)
	page.add_child(cs_pair["row"] as HBoxContainer)
	_cam_sens_slider = cs_pair["slider"] as HSlider
	_cam_sens_val = cs_pair["val"] as Label
	_cam_sens_slider.value_changed.connect(func(val: float):
		if _syncing:
			return
		var cs := _get_control_settings()
		if cs != null:
			cs.set_camera_sensitivity(val)
			_apply_and_sync()
	)

	var js_pair := _make_slider_row("Joystick Sensitivity", 0.5, 2.0, 0.05, 1.0)
	page.add_child(js_pair["row"] as HBoxContainer)
	_joy_sens_slider = js_pair["slider"] as HSlider
	_joy_sens_val = js_pair["val"] as Label
	_joy_sens_slider.value_changed.connect(func(val: float):
		if _syncing:
			return
		var cs := _get_control_settings()
		if cs != null:
			cs.set_joystick_sensitivity(val)
			_apply_and_sync()
	)

	var sz_pair := _make_slider_row("Touch Button Size", 0.75, 1.45, 0.05, 1.0)
	page.add_child(sz_pair["row"] as HBoxContainer)
	_btn_size_slider = sz_pair["slider"] as HSlider
	_btn_size_val = sz_pair["val"] as Label
	_btn_size_slider.value_changed.connect(func(val: float):
		if _syncing:
			return
		var cs := _get_control_settings()
		if cs != null:
			cs.set_button_size(val)
			_apply_and_sync()
	)

	var op_pair := _make_slider_row("Touch Button Opacity", 0.30, 1.0, 0.05, 0.82)
	page.add_child(op_pair["row"] as HBoxContainer)
	_btn_op_slider = op_pair["slider"] as HSlider
	_btn_op_val = op_pair["val"] as Label
	_btn_op_slider.value_changed.connect(func(val: float):
		if _syncing:
			return
		var cs := _get_control_settings()
		if cs != null:
			cs.set_button_opacity(val)
			_apply_and_sync()
	)

	var inv_row := HBoxContainer.new()
	inv_row.add_theme_constant_override("separation", 10)
	page.add_child(inv_row)

	_inv_y_btn = Button.new()
	_inv_y_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_inv_y_btn.text = "Invert Camera Y: OFF"
	MenuTheme.style_button(_inv_y_btn, MenuTheme.BG_CARD, MenuTheme.BORDER_SUBTLE, 14, 40)
	_inv_y_btn.pressed.connect(func():
		var cs := _get_control_settings()
		if cs != null:
			cs.set_invert_camera_y(not cs.invert_camera_y)
			_apply_and_sync()
	)
	inv_row.add_child(_inv_y_btn)

	_inv_x_btn = Button.new()
	_inv_x_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_inv_x_btn.text = "Invert Camera X: OFF"
	MenuTheme.style_button(_inv_x_btn, MenuTheme.BG_CARD, MenuTheme.BORDER_SUBTLE, 14, 40)
	_inv_x_btn.pressed.connect(func():
		var cs := _get_control_settings()
		if cs != null:
			cs.set_invert_camera_x(not cs.invert_camera_x)
			_apply_and_sync()
	)
	inv_row.add_child(_inv_x_btn)

	var mode_row := HBoxContainer.new()
	mode_row.add_theme_constant_override("separation", 10)
	page.add_child(mode_row)

	_sprint_btn = Button.new()
	_sprint_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sprint_btn.text = "Sprint Mode: Toggle"
	MenuTheme.style_button(_sprint_btn, MenuTheme.BG_CARD, MenuTheme.BORDER_SUBTLE, 14, 40)
	_sprint_btn.pressed.connect(func():
		var cs := _get_control_settings()
		if cs != null:
			cs.set_sprint_mode((cs.sprint_mode + 1) % ControlSettings.SPRINT_MODE_NAMES.size())
			_apply_and_sync()
	)
	mode_row.add_child(_sprint_btn)

	_touch_btn = Button.new()
	_touch_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_touch_btn.text = "Touch HUD: Auto"
	MenuTheme.style_button(_touch_btn, MenuTheme.BG_CARD, MenuTheme.BORDER_SUBTLE, 14, 40)
	_touch_btn.pressed.connect(func():
		var cs := _get_control_settings()
		if cs != null:
			cs.set_touch_controls_mode((cs.touch_controls_mode + 1) % ControlSettings.TOUCH_MODE_NAMES.size())
			_apply_and_sync()
	)
	mode_row.add_child(_touch_btn)

	var reset_layout_btn := Button.new()
	reset_layout_btn.text = "RESET CUSTOM TOUCH BUTTON POSITIONS"
	MenuTheme.style_button(reset_layout_btn, MenuTheme.BG_CARD, MenuTheme.BORDER_SUBTLE, 13, 38)
	reset_layout_btn.pressed.connect(func():
		var cs := _get_control_settings()
		if cs != null:
			cs.reset_layout(true)
			_apply_and_sync()
			_status_lbl.text = "Custom touch button positions reset! You can also drag-customize in-game."
	)
	page.add_child(reset_layout_btn)


func _make_slider_row(label_txt: String, min_v: float, max_v: float, step_v: float, default_v: float) -> Dictionary:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var lbl := Label.new()
	lbl.custom_minimum_size = Vector2(200, 0)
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

	var val := Label.new()
	val.custom_minimum_size = Vector2(88, 0)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val.add_theme_font_size_override("font_size", 15)
	val.add_theme_color_override("font_color", MenuTheme.TEXT_TITLE)
	row.add_child(val)
	return {"row": row, "slider": slider, "val": val}


func _switch_tab(tab_id: String) -> void:
	_active_tab = tab_id
	for k in _tab_pages.keys():
		var id := String(k)
		(_tab_pages[id] as Control).visible = (id == tab_id)
		var btn: Button = _tab_btns[id] as Button
		if id == tab_id:
			MenuTheme.style_button(btn, MenuTheme.BG_CARD_ACTIVE, MenuTheme.BORDER_GOLD, 15, 42)
		else:
			MenuTheme.style_button(btn, MenuTheme.BG_CARD, MenuTheme.BORDER_SUBTLE, 15, 42)


func _get_game_settings() -> GameSettings:
	var sess := get_node_or_null("/root/GameSession")
	if sess != null and sess.game_settings != null:
		return sess.game_settings as GameSettings
	return null


func _get_control_settings() -> ControlSettings:
	var sess := get_node_or_null("/root/GameSession")
	if sess != null and sess.control_settings != null:
		return sess.control_settings as ControlSettings
	return null


func _apply_and_sync() -> void:
	var sess := get_node_or_null("/root/GameSession")
	if sess != null and sess.has_method("save_all_settings"):
		sess.call("save_all_settings")
	_sync_all_widgets()


func _sync_all_widgets() -> void:
	_syncing = true
	var gs := _get_game_settings()
	if gs != null:
		for pname in _gfx_btns.keys():
			var pb: Button = _gfx_btns[pname] as Button
			if String(pname) == gs.graphics_quality:
				MenuTheme.style_button(pb, MenuTheme.BG_CARD_ACTIVE, MenuTheme.BORDER_GOLD, 15, 42)
			else:
				MenuTheme.style_button(pb, MenuTheme.BG_CARD, MenuTheme.BORDER_SUBTLE, 15, 42)
		if _res_btn != null:
			_res_btn.text = "Resolution: " + gs.get_resolution_label()
		if _fs_btn != null:
			_fs_btn.text = "Fullscreen: " + ("ON" if gs.fullscreen else "OFF")
		if _rd_slider != null:
			_rd_slider.value = float(gs.render_distance)
		if _rd_val != null:
			_rd_val.text = "%d Chunks" % gs.render_distance
		if _cam_mode_btn != null:
			_cam_mode_btn.text = "Default Perspective: " + ("First Person (FPP)" if gs.default_camera_mode == "FPP" else "Third Person (TPP)")
		if _sfx_slider != null:
			_sfx_slider.value = gs.sound_volume
		if _sfx_val != null:
			_sfx_val.text = "%d%%" % roundi(gs.sound_volume * 100.0)
		if _bgm_slider != null:
			_bgm_slider.value = gs.music_volume
		if _bgm_val != null:
			_bgm_val.text = "%d%%" % roundi(gs.music_volume * 100.0)

	var cs := _get_control_settings()
	if cs != null:
		if _cam_sens_slider != null:
			_cam_sens_slider.value = cs.camera_sensitivity
		if _cam_sens_val != null:
			_cam_sens_val.text = "%.2fx" % cs.camera_sensitivity
		if _joy_sens_slider != null:
			_joy_sens_slider.value = cs.joystick_sensitivity
		if _joy_sens_val != null:
			_joy_sens_val.text = "%.2fx" % cs.joystick_sensitivity
		if _btn_size_slider != null:
			_btn_size_slider.value = cs.button_size
		if _btn_size_val != null:
			_btn_size_val.text = "%d%%" % roundi(cs.button_size * 100.0)
		if _btn_op_slider != null:
			_btn_op_slider.value = cs.button_opacity
		if _btn_op_val != null:
			_btn_op_val.text = "%d%%" % roundi(cs.button_opacity * 100.0)
		if _inv_y_btn != null:
			_inv_y_btn.text = "Invert Camera Y: " + ("ON" if cs.invert_camera_y else "OFF")
		if _inv_x_btn != null:
			_inv_x_btn.text = "Invert Camera X: " + ("ON" if cs.invert_camera_x else "OFF")
		if _sprint_btn != null:
			_sprint_btn.text = "Sprint Mode: " + ControlSettings.SPRINT_MODE_NAMES[cs.sprint_mode]
		if _touch_btn != null:
			_touch_btn.text = "Touch HUD: " + ControlSettings.TOUCH_MODE_NAMES[cs.touch_controls_mode]
	_syncing = false


func _on_reset_defaults() -> void:
	var gs := _get_game_settings()
	if gs != null:
		gs.reset_defaults(true)
	var cs := _get_control_settings()
	if cs != null:
		cs.reset_defaults(true)
	_apply_and_sync()
	if _status_lbl != null:
		_status_lbl.text = "All Graphics, Audio & Control settings restored to defaults."


func _on_save_and_back() -> void:
	if _transitioning:
		return
	_transitioning = true
	var sess := get_node_or_null("/root/GameSession")
	if sess != null and sess.has_method("save_all_settings"):
		sess.call("save_all_settings")
	var ret := String(sess.settings_return_scene) if sess != null else "res://scenes/MainMenu.tscn"
	MenuTheme.fade_out_and_call(self, _fade_curtain, func():
		if sess != null:
			sess.call("open_scene", ret)
		elif is_inside_tree() and get_tree() != null:
			get_tree().change_scene_to_file(ret)
	)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var kev := event as InputEventKey
		if kev.pressed and not kev.echo and kev.keycode == KEY_ESCAPE:
			_on_save_and_back()
