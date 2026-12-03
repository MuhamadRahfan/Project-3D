class_name MenuTheme
extends RefCounted

const BG_DARK := Color(0.05, 0.08, 0.08, 0.88)
const BG_CARD := Color(0.08, 0.13, 0.12, 0.90)
const BG_CARD_ACTIVE := Color(0.12, 0.22, 0.18, 0.96)
const BORDER_SUBTLE := Color(0.36, 0.54, 0.44, 0.78)
const BORDER_GOLD := Color(0.96, 0.80, 0.32, 0.95)
const ACCENT_GREEN := Color(0.20, 0.54, 0.34, 0.95)
const ACCENT_DANGER := Color(0.68, 0.20, 0.20, 0.94)
const TEXT_TITLE := Color(0.98, 0.92, 0.56)
const TEXT_MAIN := Color(0.94, 0.97, 0.94)
const TEXT_MUTED := Color(0.72, 0.84, 0.78)


static func panel_box(bg: Color = BG_DARK, border: Color = BORDER_SUBTLE, radius: int = 12, pad_x: int = 16, pad_y: int = 12) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb


static func button_box(bg: Color, border: Color, radius: int = 10, border_w: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb


static func style_button(btn: Button, bg: Color = BG_CARD, border: Color = BORDER_SUBTLE, font_size: int = 17, min_h: int = 46) -> void:
	btn.custom_minimum_size = Vector2(btn.custom_minimum_size.x, float(min_h))
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", font_size)
	btn.add_theme_color_override("font_color", TEXT_MAIN)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", TEXT_TITLE)
	btn.add_theme_stylebox_override("normal", button_box(bg, border, 10, 2))
	btn.add_theme_stylebox_override("hover", button_box(bg.lightened(0.12), border.lightened(0.18), 10, 2))
	btn.add_theme_stylebox_override("pressed", button_box(bg.lightened(0.20), BORDER_GOLD, 10, 2))
	btn.add_theme_stylebox_override("disabled", button_box(Color(0.08, 0.10, 0.10, 0.55), Color(0.28, 0.34, 0.32, 0.45), 10, 1))
	attach_press_anim(btn)


static func style_primary_button(btn: Button, font_size: int = 20, min_h: int = 56) -> void:
	style_button(btn, ACCENT_GREEN, BORDER_GOLD, font_size, min_h)
	btn.add_theme_color_override("font_color", Color(1.0, 0.98, 0.88))


static func style_danger_button(btn: Button, font_size: int = 15, min_h: int = 42) -> void:
	style_button(btn, ACCENT_DANGER, Color(0.96, 0.42, 0.38, 0.92), font_size, min_h)


static func attach_press_anim(btn: Button) -> void:
	btn.button_down.connect(func():
		if not btn.is_inside_tree():
			return
		var am := btn.get_node_or_null("/root/AudioManager")
		if am != null and am.has_method("play_sfx"):
			am.call("play_sfx", "click", -5.0, 0.06)
		btn.pivot_offset = btn.size * 0.5
		var tw := btn.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_property(btn, "scale", Vector2(0.95, 0.95), 0.06).set_trans(Tween.TRANS_SINE)
	)
	btn.button_up.connect(func():
		if not btn.is_inside_tree():
			return
		btn.pivot_offset = btn.size * 0.5
		var tw := btn.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_property(btn, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	)


static func create_fade_curtain(parent: Node) -> ColorRect:
	var curtain := ColorRect.new()
	curtain.name = "FadeCurtain"
	curtain.set_anchors_preset(Control.PRESET_FULL_RECT)
	curtain.color = Color(0.02, 0.04, 0.04, 1.0)
	curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	curtain.z_index = 100
	parent.add_child(curtain)
	return curtain


static func fade_in(owner: Node, curtain: ColorRect, duration: float = 0.38) -> void:
	if curtain == null:
		return
	curtain.visible = true
	curtain.color.a = 1.0
	if not owner.is_inside_tree():
		curtain.color.a = 0.0
		curtain.visible = false
		return
	var tw := owner.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(curtain, "color:a", 0.0, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func():
		if is_instance_valid(curtain):
			curtain.visible = false
	)


static func fade_out_and_call(owner: Node, curtain: ColorRect, callback: Callable, duration: float = 0.28) -> void:
	if curtain == null or not owner.is_inside_tree():
		callback.call()
		return
	curtain.visible = true
	curtain.mouse_filter = Control.MOUSE_FILTER_STOP
	var tw := owner.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(curtain, "color:a", 1.0, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(callback)


static func compute_safe_margin(vp: Viewport) -> Vector4:
	# Returns Vector4(left, top, right, bottom) safe inset in viewport pixels
	var pad := Vector4(18.0, 14.0, 18.0, 14.0)
	if vp == null or DisplayServer.get_name() == "headless":
		return pad
	var vp_sz := vp.get_visible_rect().size
	var win_sz := Vector2(DisplayServer.window_get_size())
	var raw: Rect2i = DisplayServer.get_display_safe_area()
	if win_sz.x > 10.0 and win_sz.y > 10.0 and raw.size.x > 10 and raw.size.y > 10:
		var sx := vp_sz.x / win_sz.x
		var sy := vp_sz.y / win_sz.y
		var l := maxf(pad.x, clampf(float(raw.position.x) * sx, 0.0, vp_sz.x * 0.14) + 10.0)
		var t := maxf(pad.y, clampf(float(raw.position.y) * sy, 0.0, vp_sz.y * 0.14) + 8.0)
		var r := maxf(pad.z, clampf((win_sz.x - float(raw.end.x)) * sx, 0.0, vp_sz.x * 0.14) + 10.0)
		var b := maxf(pad.w, clampf((win_sz.y - float(raw.end.y)) * sy, 0.0, vp_sz.y * 0.14) + 8.0)
		return Vector4(l, t, r, b)
	return pad
