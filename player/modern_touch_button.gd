class_name ModernTouchButton
extends Control

signal pressed
signal released
signal held_changed(is_held: bool)
signal layout_dragged(control_id: String, new_center_screen: Vector2)

var control_id: String = ""
var label_text: String = ""
var icon_kind: String = "attack"
var accent_color: Color = Color(0.92, 0.34, 0.28)
var base_diameter: float = 96.0
var size_scale: float = 1.0
var opacity_scale: float = 0.82
var is_toggled_active: bool = false
var edit_mode: bool = false
var allow_mouse_click: bool = false

var _active_touch_index: int = -1
var _mouse_dragging: bool = false
var _drag_offset: Vector2 = Vector2.ZERO
var _is_pressed: bool = false
var _press_anim: float = 0.0
var _ripple_t: float = 1.0
var _visual_scale: float = 1.0
var _pulse_phase: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	_apply_size()


func configure(p_id: String, p_label: String, p_icon: String, p_accent: Color, p_diameter: float) -> void:
	control_id = p_id
	label_text = p_label
	icon_kind = p_icon
	accent_color = p_accent
	base_diameter = p_diameter
	_apply_size()
	queue_redraw()


func set_appearance(p_size_scale: float, p_opacity: float) -> void:
	size_scale = clampf(p_size_scale, 0.65, 1.65)
	opacity_scale = clampf(p_opacity, 0.25, 1.0)
	_apply_size()
	queue_redraw()


func set_label_and_icon(p_label: String, p_icon: String, p_accent: Color = Color(-1.0, 0.0, 0.0)) -> void:
	label_text = p_label
	icon_kind = p_icon
	if p_accent.r >= 0.0:
		accent_color = p_accent
	queue_redraw()


func set_toggled_active(active: bool) -> void:
	if is_toggled_active == active:
		return
	is_toggled_active = active
	queue_redraw()


func set_edit_mode(enabled: bool) -> void:
	edit_mode = enabled
	_force_release()
	queue_redraw()


func get_diameter() -> float:
	return base_diameter * size_scale


func get_radius() -> float:
	return get_diameter() * 0.5


func _apply_size() -> void:
	var d := get_diameter()
	custom_minimum_size = Vector2(d, d)
	size = Vector2(d, d)
	pivot_offset = Vector2(d * 0.5, d * 0.5)


func set_center_position(center_pos: Vector2) -> void:
	var half := size * 0.5
	position = center_pos - half


func get_center_screen() -> Vector2:
	return global_position + size * 0.5


func _is_active_visible() -> bool:
	return is_visible_in_tree() if is_inside_tree() else visible


func contains_screen_point(pt: Vector2) -> bool:
	if not _is_active_visible():
		return false
	var c := get_center_screen()
	var r := get_radius() * 1.08
	return pt.distance_squared_to(c) <= r * r


func is_held() -> bool:
	return _is_pressed


func _force_release() -> void:
	if _is_pressed:
		_is_pressed = false
		held_changed.emit(false)
		released.emit()
	_active_touch_index = -1
	_mouse_dragging = false


func _input(event: InputEvent) -> void:
	if not _is_active_visible():
		if _is_pressed or _active_touch_index != -1:
			_force_release()
		return

	if not edit_mode and is_inside_tree() and get_tree() != null and get_tree().paused:
		if _is_pressed:
			_force_release()
		return

	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			if _active_touch_index == -1 and contains_screen_point(st.position):
				_active_touch_index = st.index
				if edit_mode:
					_drag_offset = st.position - get_center_screen()
					_is_pressed = true
					queue_redraw()
				else:
					_trigger_press()
				if is_inside_tree() and get_viewport() != null:
					get_viewport().set_input_as_handled()
		else:
			if st.index == _active_touch_index:
				_active_touch_index = -1
				if edit_mode:
					_is_pressed = false
					queue_redraw()
				else:
					_trigger_release()
				if is_inside_tree() and get_viewport() != null:
					get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if edit_mode and sd.index == _active_touch_index:
			layout_dragged.emit(control_id, sd.position - _drag_offset)
			if is_inside_tree() and get_viewport() != null:
				get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		if edit_mode:
			if mb.pressed and contains_screen_point(mb.position):
				_mouse_dragging = true
				_is_pressed = true
				_drag_offset = mb.position - get_center_screen()
				queue_redraw()
				if is_inside_tree() and get_viewport() != null:
					get_viewport().set_input_as_handled()
			elif not mb.pressed and _mouse_dragging:
				_mouse_dragging = false
				_is_pressed = false
				queue_redraw()
				if is_inside_tree() and get_viewport() != null:
					get_viewport().set_input_as_handled()
		elif allow_mouse_click and Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED:
			if mb.pressed and contains_screen_point(mb.position):
				_mouse_dragging = true
				_trigger_press()
				if is_inside_tree() and get_viewport() != null:
					get_viewport().set_input_as_handled()
			elif not mb.pressed and _mouse_dragging:
				_mouse_dragging = false
				_trigger_release()
				if is_inside_tree() and get_viewport() != null:
					get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion:
		if edit_mode and _mouse_dragging:
			var mm := event as InputEventMouseMotion
			layout_dragged.emit(control_id, mm.position - _drag_offset)
			if is_inside_tree() and get_viewport() != null:
				get_viewport().set_input_as_handled()


func _trigger_press() -> void:
	_is_pressed = true
	_ripple_t = 0.0
	pressed.emit()
	held_changed.emit(true)
	queue_redraw()


func _trigger_release() -> void:
	if not _is_pressed:
		return
	_is_pressed = false
	held_changed.emit(false)
	released.emit()
	queue_redraw()


func _process(delta: float) -> void:
	var needs_redraw := false
	var target_press := 1.0 if _is_pressed else 0.0
	if absf(_press_anim - target_press) > 0.004:
		_press_anim = lerpf(_press_anim, target_press, minf(1.0, delta * 20.0))
		needs_redraw = true
	else:
		_press_anim = target_press

	var target_s := 0.89 if _is_pressed else (1.03 if is_toggled_active else 1.0)
	if absf(_visual_scale - target_s) > 0.003:
		_visual_scale = lerpf(_visual_scale, target_s, minf(1.0, delta * 18.0))
		scale = Vector2(_visual_scale, _visual_scale)
	elif scale != Vector2(target_s, target_s):
		_visual_scale = target_s
		scale = Vector2(target_s, target_s)

	if _ripple_t < 1.0:
		_ripple_t = minf(1.0, _ripple_t + delta * 3.4)
		needs_redraw = true

	if edit_mode or is_toggled_active:
		_pulse_phase += delta * 4.2
		needs_redraw = true

	if needs_redraw:
		queue_redraw()


func _draw() -> void:
	var r := minf(size.x, size.y) * 0.5
	if r < 8.0:
		return
	var c := size * 0.5
	var op := opacity_scale
	var highlight := maxf(_press_anim, 0.72 if is_toggled_active else 0.0)

	# Outer soft glow on active/press or edit mode
	if highlight > 0.05:
		var glow_r := r * (1.05 + highlight * 0.08)
		draw_circle(c, glow_r, Color(accent_color.r, accent_color.g, accent_color.b, 0.24 * highlight * op))

	# Expanding tap ripple
	if _ripple_t < 1.0:
		var rip_r := lerpf(r * 0.72, r * 1.24, _ripple_t)
		var rip_a := (1.0 - _ripple_t) * 0.55 * op
		draw_arc(c, rip_r, 0.0, TAU, 36, Color(accent_color.r, accent_color.g, accent_color.b, rip_a), 2.5, true)

	# Translucent circular Charcoal Black backdrop tinted with accent
	var bg_col := Color(
		lerpf(0.06, accent_color.r * 0.42, 0.22 + highlight * 0.44),
		lerpf(0.07, accent_color.g * 0.42, 0.22 + highlight * 0.44),
		lerpf(0.09, accent_color.b * 0.42, 0.22 + highlight * 0.44),
		clampf((0.60 + highlight * 0.26) * op, 0.18, 0.94)
	)
	draw_circle(c, r - 2.0, bg_col)

	# Subtle top specular crescent
	draw_arc(c, r - 5.5, -PI * 0.82, -PI * 0.18, 22, Color(MenuTheme.TEXT_TITLE.r, MenuTheme.TEXT_TITLE.g, MenuTheme.TEXT_TITLE.b, (0.18 + highlight * 0.16) * op), 2.0, true)

	# Outer rim border ring in Antique Gold / Accent
	var border_col := Color(
		lerpf(MenuTheme.BORDER_GOLD.r, accent_color.r, 0.38 + highlight * 0.45),
		lerpf(MenuTheme.BORDER_GOLD.g, accent_color.g, 0.38 + highlight * 0.45),
		lerpf(MenuTheme.BORDER_GOLD.b, accent_color.b, 0.38 + highlight * 0.45),
		clampf((0.68 + highlight * 0.30) * op, 0.28, 0.98)
	)
	draw_arc(c, r - 2.5, 0.0, TAU, 40, border_col, 2.6 if highlight > 0.2 else 2.0, true)

	# Edit mode dashed/pulsing selection halo
	if edit_mode:
		var pulse := 0.55 + 0.45 * sin(_pulse_phase)
		draw_arc(c, r + 3.0, 0.0, TAU, 36, Color(0.98, 0.88, 0.34, 0.55 + 0.35 * pulse), 2.2, true)

	# Draw Asset Pack PNG icon when mapped, otherwise crisp procedural vector icon
	var has_lbl := label_text != "" and r >= 26.0
	var icon_center := Vector2(c.x, c.y - (r * 0.14 if has_lbl else 0.0))
	var icon_r := r * (0.44 if has_lbl else 0.50)
	var fg_alpha := clampf((0.90 + highlight * 0.10) * op, 0.35, 1.0)
	var tex_icon: Texture2D = _resolve_pack_icon()
	if tex_icon != null:
		var tex_rect := Rect2(icon_center - Vector2(icon_r, icon_r), Vector2(icon_r * 2.0, icon_r * 2.0))
		var tint_col := Color(MenuTheme.TEXT_TITLE.r, MenuTheme.TEXT_TITLE.g, MenuTheme.TEXT_TITLE.b, fg_alpha) if is_toggled_active else Color(0.94, 0.90, 0.84, fg_alpha)
		draw_texture_rect(tex_icon, tex_rect, false, tint_col)
	else:
		_draw_icon(icon_center, icon_r, fg_alpha)

	# Crisp label below icon
	if has_lbl:
		var font := ThemeDB.fallback_font
		if font != null:
			var fsize := clampi(int(round(r * 0.24)), 9, 13)
			var txt := label_text.left(7)
			var tsize := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize)
			var pos := Vector2(c.x - tsize.x * 0.5, c.y + r * 0.64)
			draw_string(font, pos + Vector2(1.0, 1.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color(0.02, 0.03, 0.04, 0.80 * fg_alpha))
			draw_string(font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color(MenuTheme.TEXT_MAIN.r, MenuTheme.TEXT_MAIN.g, MenuTheme.TEXT_MAIN.b, fg_alpha))


func _resolve_pack_icon() -> Texture2D:
	var mapped := ""
	match icon_kind:
		"attack":
			mapped = "attack"
		"sword":
			mapped = "sword"
		"jump":
			mapped = "jump"
		"dodge":
			mapped = "dodge"
		"sprint":
			mapped = "stamina"
		"eat", "potion":
			mapped = "potion"
		"lock_on":
			mapped = "lock_on"
	if mapped == "":
		return null
	return MenuTheme.get_icon(mapped)


func _draw_icon(c: Vector2, r: float, a: float) -> void:
	var white := Color(0.96, 0.98, 0.96, a)
	var hi := Color(accent_color.r, accent_color.g, accent_color.b, a).lightened(0.32)
	var gold := Color(0.98, 0.84, 0.34, a)
	var lw := maxf(2.4, r * 0.16)

	match icon_kind:
		"attack", "sword":
			# Diagonal blade + crossguard
			draw_line(c + Vector2(-r * 0.55, r * 0.55), c + Vector2(r * 0.72, -r * 0.72), white, lw * 1.15, true)
			var tip := PackedVector2Array([
				c + Vector2(r * 0.38, -r * 0.62),
				c + Vector2(r * 0.82, -r * 0.82),
				c + Vector2(r * 0.62, -r * 0.38),
			])
			draw_colored_polygon(tip, white)
			draw_line(c + Vector2(-r * 0.58, r * 0.06), c + Vector2(-r * 0.06, r * 0.58), gold, lw, true)
			draw_line(c + Vector2(-r * 0.34, r * 0.34), c + Vector2(-r * 0.74, r * 0.74), hi, lw, true)
		"axe":
			draw_line(c + Vector2(-r * 0.68, r * 0.72), c + Vector2(r * 0.56, -r * 0.56), gold, lw, true)
			var blade := PackedVector2Array([
				c + Vector2(r * 0.06, -r * 0.22),
				c + Vector2(r * 0.72, -r * 0.46),
				c + Vector2(r * 0.82, r * 0.14),
				c + Vector2(r * 0.34, r * 0.32),
			])
			draw_colored_polygon(blade, white)
		"pickaxe":
			draw_line(c + Vector2(-r * 0.68, r * 0.72), c + Vector2(r * 0.44, -r * 0.44), gold, lw, true)
			draw_arc(c + Vector2(-r * 0.05, r * 0.05), r * 0.72, -PI * 0.78, -PI * 0.05, 16, white, lw * 1.25, true)
		"torch":
			draw_line(c + Vector2(-r * 0.48, r * 0.74), c + Vector2(r * 0.16, -r * 0.08), gold, lw * 1.2, true)
			var flame := PackedVector2Array([
				c + Vector2(r * 0.36, -r * 0.86),
				c + Vector2(r * 0.58, -r * 0.22),
				c + Vector2(r * 0.22, r * 0.02),
				c + Vector2(-r * 0.04, -r * 0.28),
			])
			draw_colored_polygon(flame, Color(1.0, 0.58, 0.16, a))
			draw_circle(c + Vector2(r * 0.26, -r * 0.26), r * 0.18, Color(1.0, 0.92, 0.42, a))
		"jump":
			# Crisp double upward chevron + base arc
			var c1 := PackedVector2Array([
				c + Vector2(-r * 0.64, r * 0.06),
				c + Vector2(0.0, -r * 0.62),
				c + Vector2(r * 0.64, r * 0.06),
			])
			var c2 := PackedVector2Array([
				c + Vector2(-r * 0.44, r * 0.52),
				c + Vector2(0.0, r * 0.06),
				c + Vector2(r * 0.44, r * 0.52),
			])
			draw_polyline(c1, white, lw * 1.2, true)
			draw_polyline(c2, hi, lw, true)
		"interact", "hand":
			# Stylized interact diamond + radiating sparks
			var dia := PackedVector2Array([
				c + Vector2(0.0, -r * 0.68),
				c + Vector2(r * 0.56, 0.0),
				c + Vector2(0.0, r * 0.68),
				c + Vector2(-r * 0.56, 0.0),
			])
			draw_colored_polygon(dia, Color(hi.r, hi.g, hi.b, a * 0.35))
			draw_polyline(PackedVector2Array([dia[0], dia[1], dia[2], dia[3], dia[0]]), white, lw, true)
			draw_circle(c, r * 0.20, white)
		"sprint":
			# Fast double forward chevrons + speed lines
			var s1 := PackedVector2Array([
				c + Vector2(-r * 0.58, -r * 0.52),
				c + Vector2(r * 0.02, 0.0),
				c + Vector2(-r * 0.58, r * 0.52),
			])
			var s2 := PackedVector2Array([
				c + Vector2(r * 0.04, -r * 0.52),
				c + Vector2(r * 0.64, 0.0),
				c + Vector2(r * 0.04, r * 0.52),
			])
			draw_polyline(s1, hi if is_toggled_active else white, lw * 1.15, true)
			draw_polyline(s2, gold if is_toggled_active else white, lw * 1.25, true)
		"eat", "berries":
			# Stylized berries / leaf cluster
			draw_circle(c + Vector2(-r * 0.26, r * 0.14), r * 0.30, Color(0.95, 0.28, 0.38, a))
			draw_circle(c + Vector2(r * 0.28, r * 0.14), r * 0.30, Color(0.95, 0.28, 0.38, a))
			draw_circle(c + Vector2(0.0, r * 0.42), r * 0.30, Color(0.98, 0.38, 0.46, a))
			var leaf := PackedVector2Array([
				c + Vector2(0.0, -r * 0.20),
				c + Vector2(-r * 0.45, -r * 0.64),
				c + Vector2(r * 0.45, -r * 0.64),
			])
			draw_colored_polygon(leaf, Color(0.32, 0.84, 0.40, a))
		"fire", "campfire":
			var f_out := PackedVector2Array([
				c + Vector2(0.0, -r * 0.82),
				c + Vector2(r * 0.52, r * 0.08),
				c + Vector2(r * 0.30, r * 0.64),
				c + Vector2(-r * 0.30, r * 0.64),
				c + Vector2(-r * 0.52, r * 0.08),
			])
			draw_colored_polygon(f_out, Color(0.98, 0.48, 0.16, a))
			var f_in := PackedVector2Array([
				c + Vector2(0.0, -r * 0.32),
				c + Vector2(r * 0.24, r * 0.24),
				c + Vector2(0.0, r * 0.54),
				c + Vector2(-r * 0.24, r * 0.24),
			])
			draw_colored_polygon(f_in, Color(1.0, 0.90, 0.36, a))
		"wall", "build", "shelter":
			draw_rect(Rect2(c.x - r * 0.64, c.y - r * 0.50, r * 0.36, r * 1.04), white)
			draw_rect(Rect2(c.x - r * 0.18, c.y - r * 0.62, r * 0.36, r * 1.16), hi)
			draw_rect(Rect2(c.x + r * 0.28, c.y - r * 0.50, r * 0.36, r * 1.04), white)
			draw_line(c + Vector2(-r * 0.72, -r * 0.06), c + Vector2(r * 0.72, -r * 0.06), gold, lw, true)
		_:
			draw_circle(c, r * 0.42, white)
