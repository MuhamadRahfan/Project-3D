class_name MenuTheme
extends RefCounted

# ETERNAL RUIN — Modern Soulslike Palette (Charcoal Black, Antique Gold, Dark Crimson)
const BG_DARK := Color(0.035, 0.043, 0.055, 0.94)        # #090b0e Charcoal
const BG_CARD := Color(0.075, 0.078, 0.082, 0.94)        # Dark Charcoal Card
const BG_CARD_ACTIVE := Color(0.22, 0.17, 0.095, 0.96)   # Antique Bronze-Gold Active
const BORDER_SUBTLE := Color(0.596, 0.467, 0.275, 0.86)  # #987746 Antique Bronze
const BORDER_GOLD := Color(0.824, 0.706, 0.467, 0.98)    # #d2b477 Antique Gold
const ACCENT_GREEN := Color(0.286, 0.224, 0.122, 0.96)   # #49391f Antique Gold Primary
const ACCENT_DANGER := Color(0.45, 0.13, 0.14, 0.96)     # Dark Crimson
const CRIMSON_HP := Color(0.616, 0.271, 0.263, 1.0)      # #9d4543 Dark Crimson
const GOLD_STAMINA := Color(0.710, 0.604, 0.341, 1.0)    # #b59a57 Antique Gold
const BRONZE_EXP := Color(0.760, 0.590, 0.280, 1.0)      # Burnished Bronze-Gold
const TEXT_TITLE := Color(0.824, 0.706, 0.467, 1.0)      # #d2b477 Antique Gold
const TEXT_MAIN := Color(0.898, 0.847, 0.741, 1.0)       # #e5d8bd Parchment
const TEXT_MUTED := Color(0.655, 0.604, 0.502, 1.0)      # #a79a80 Muted Gold-Gray

const UI_TEX_DIR := "res://ui_asset_pack/textures/"
const UI_ICON_DIR := "res://ui_asset_pack/icons/"

static var _tex_cache: Dictionary = {}


static func load_ui_texture(res_path: String) -> Texture2D:
	if res_path == "":
		return null
	if _tex_cache.has(res_path):
		return _tex_cache[res_path] as Texture2D
	var tex: Texture2D = null
	if ResourceLoader.exists(res_path):
		tex = ResourceLoader.load(res_path) as Texture2D
	elif FileAccess.file_exists(res_path):
		var img := Image.load_from_file(ProjectSettings.globalize_path(res_path))
		if img != null and not img.is_empty():
			tex = ImageTexture.create_from_image(img)
	_tex_cache[res_path] = tex
	return tex


static func get_icon(icon_name: String) -> Texture2D:
	if icon_name == "":
		return null
	return load_ui_texture(UI_ICON_DIR + icon_name + ".png")


static func make_icon_rect(icon_name: String, icon_sz: Vector2 = Vector2(20, 20), tint: Color = TEXT_MAIN) -> TextureRect:
	var tr := TextureRect.new()
	tr.custom_minimum_size = icon_sz
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.modulate = tint
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tex := get_icon(icon_name)
	if tex != null:
		tr.texture = tex
	return tr


static func panel_box(bg: Color = BG_DARK, border: Color = BORDER_SUBTLE, radius: int = 10, pad_x: int = 16, pad_y: int = 12) -> StyleBoxFlat:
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


static func panel_texture_box(tex_name: String = "panel_dark_gold", pad_x: int = 16, pad_y: int = 12, slice_margin: float = 22.0, modulate_col: Color = Color.WHITE) -> StyleBox:
	var tex := load_ui_texture(UI_TEX_DIR + tex_name + ".png")
	if tex == null:
		return panel_box(BG_DARK, BORDER_GOLD, 10, pad_x, pad_y)
	var sb := StyleBoxTexture.new()
	sb.texture = tex
	sb.texture_margin_left = slice_margin
	sb.texture_margin_top = slice_margin
	sb.texture_margin_right = slice_margin
	sb.texture_margin_bottom = slice_margin
	sb.content_margin_left = float(pad_x)
	sb.content_margin_right = float(pad_x)
	sb.content_margin_top = float(pad_y)
	sb.content_margin_bottom = float(pad_y)
	sb.modulate_color = modulate_col
	return sb


static func button_box(bg: Color, border: Color, radius: int = 8, border_w: int = 2) -> StyleBoxFlat:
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


static func button_texture_box(tex_name: String = "button_normal", modulate_col: Color = Color.WHITE, pad_x: int = 16, pad_y: int = 8) -> StyleBox:
	var tex := load_ui_texture(UI_TEX_DIR + tex_name + ".png")
	if tex == null:
		return button_box(BG_CARD, BORDER_SUBTLE, 8, 2)
	var sb := StyleBoxTexture.new()
	sb.texture = tex
	sb.texture_margin_left = 18.0
	sb.texture_margin_top = 14.0
	sb.texture_margin_right = 18.0
	sb.texture_margin_bottom = 14.0
	sb.content_margin_left = float(pad_x)
	sb.content_margin_right = float(pad_x)
	sb.content_margin_top = float(pad_y)
	sb.content_margin_bottom = float(pad_y)
	sb.modulate_color = modulate_col
	return sb


static func style_button(btn: Button, bg: Color = BG_CARD, border: Color = BORDER_SUBTLE, font_size: int = 17, min_h: int = 46, icon_name: String = "") -> void:
	btn.custom_minimum_size = Vector2(btn.custom_minimum_size.x, float(min_h))
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", font_size)
	btn.add_theme_color_override("font_color", TEXT_MAIN)
	btn.add_theme_color_override("font_hover_color", Color(1.0, 0.96, 0.84))
	btn.add_theme_color_override("font_pressed_color", TEXT_TITLE)
	btn.add_theme_color_override("font_disabled_color", Color(0.48, 0.44, 0.38, 0.72))

	var use_tex := (load_ui_texture(UI_TEX_DIR + "button_normal.png") != null)
	if use_tex:
		var tint := Color.WHITE
		if bg.r > bg.b * 1.8 and bg.r > 0.35:
			tint = Color(1.18, 0.78, 0.78) # Dark Crimson tint
		elif bg == ACCENT_GREEN or bg == BG_CARD_ACTIVE:
			tint = Color(1.12, 1.02, 0.84) # Antique Gold tint
		btn.add_theme_stylebox_override("normal", button_texture_box("button_normal", tint))
		btn.add_theme_stylebox_override("hover", button_texture_box("button_hover", tint))
		btn.add_theme_stylebox_override("pressed", button_texture_box("button_pressed", tint))
		btn.add_theme_stylebox_override("disabled", button_texture_box("button_normal", Color(0.45, 0.45, 0.45, 0.55)))
	else:
		btn.add_theme_stylebox_override("normal", button_box(bg, border, 8, 2))
		btn.add_theme_stylebox_override("hover", button_box(bg.lightened(0.14), BORDER_GOLD, 8, 2))
		btn.add_theme_stylebox_override("pressed", button_box(bg.lightened(0.22), BORDER_GOLD, 8, 2))
		btn.add_theme_stylebox_override("disabled", button_box(Color(0.06, 0.06, 0.07, 0.55), Color(0.28, 0.25, 0.20, 0.45), 8, 1))

	if icon_name != "":
		var ic_tex := get_icon(icon_name)
		if ic_tex != null:
			btn.icon = ic_tex
			btn.expand_icon = true
			btn.add_theme_constant_override("icon_max_width", clampi(font_size + 4, 16, 26))
			btn.add_theme_constant_override("h_separation", 8)

	attach_press_anim(btn)


static func style_primary_button(btn: Button, font_size: int = 20, min_h: int = 56, icon_name: String = "") -> void:
	style_button(btn, ACCENT_GREEN, BORDER_GOLD, font_size, min_h, icon_name)
	btn.add_theme_color_override("font_color", Color(0.98, 0.92, 0.76))


static func style_danger_button(btn: Button, font_size: int = 15, min_h: int = 42, icon_name: String = "") -> void:
	style_button(btn, ACCENT_DANGER, CRIMSON_HP, font_size, min_h, icon_name)


static func attach_press_anim(btn: Button) -> void:
	if btn.has_meta("soul_press_anim"):
		return
	btn.set_meta("soul_press_anim", true)
	btn.button_down.connect(func():
		if not btn.is_inside_tree():
			return
		var am := btn.get_node_or_null("/root/AudioManager")
		if am != null and am.has_method("play_sfx"):
			am.call("play_sfx", "click", -5.0, 0.06)
		btn.pivot_offset = btn.size * 0.5
		var tw := btn.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_property(btn, "scale", Vector2(0.96, 0.96), 0.06).set_trans(Tween.TRANS_SINE)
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
	curtain.color = Color(0.02, 0.022, 0.028, 1.0)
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
