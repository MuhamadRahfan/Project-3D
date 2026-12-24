class_name TouchJoystick
extends Control

signal layout_dragged(control_id: String, new_center_screen: Vector2)

@export var max_radius: float = 68.0
@export var deadzone: float = 0.12

var control_id: String = "joystick"
var output: Vector2 = Vector2.ZERO
var sensitivity: float = 1.0
var size_scale: float = 1.0
var opacity_scale: float = 0.82
var dynamic_floating: bool = true
var auto_sprint_enabled: bool = false
var is_auto_sprinting: bool = false
var edit_mode: bool = false
var max_x_ratio: float = 0.44
var top_margin_px: float = 128.0
var safe_rect_px: Rect2 = Rect2()
var exclusion_controls: Array[Control] = []

var _touch_index: int = -1
var _mouse_dragging: bool = false
var _drag_offset: Vector2 = Vector2.ZERO
var _base_center: Vector2 = Vector2.ZERO
var _knob_offset: Vector2 = Vector2.ZERO
var _is_active: bool = false
var _default_center: Vector2 = Vector2(120.0, 120.0)
var _active_alpha: float = 0.0
var _pulse_phase: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	_apply_size()
	_reset_visual()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_reset_visual()


func get_effective_radius() -> float:
	return max_radius * size_scale


func set_appearance(p_size_scale: float, p_opacity: float, p_sensitivity: float = -1.0) -> void:
	size_scale = clampf(p_size_scale, 0.70, 1.50)
	opacity_scale = clampf(p_opacity, 0.25, 1.0)
	if p_sensitivity > 0.0:
		sensitivity = clampf(p_sensitivity, 0.5, 2.0)
	_apply_size()
	_reset_visual()


func set_edit_mode(enabled: bool) -> void:
	edit_mode = enabled
	_release(true)
	queue_redraw()


func _apply_size() -> void:
	var d := get_effective_radius() * 2.55
	custom_minimum_size = Vector2(d, d)
	size = Vector2(d, d)
	pivot_offset = size * 0.5


func set_center_position(center_pos: Vector2) -> void:
	position = center_pos - size * 0.5
	_reset_visual()


func get_center_screen() -> Vector2:
	return global_position + size * 0.5


func _is_active_visible() -> bool:
	return is_visible_in_tree() if is_inside_tree() else visible


func contains_screen_point(pt: Vector2) -> bool:
	if not _is_active_visible():
		return false
	var c := get_center_screen()
	var r := get_effective_radius() * 1.18
	return pt.distance_squared_to(c) <= r * r


func is_touch_active() -> bool:
	return _is_active


func get_active_touch_index() -> int:
	return _touch_index


func _reset_visual() -> void:
	_default_center = size * 0.5
	if not _is_active:
		_base_center = _default_center
		_knob_offset = Vector2.ZERO
	queue_redraw()


func _input(event: InputEvent) -> void:
	if not _is_active_visible():
		if _is_active or _mouse_dragging:
			_release(true)
		return

	if not edit_mode and is_inside_tree() and get_tree() != null and get_tree().paused:
		if _is_active:
			_release(true)
		return

	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if edit_mode:
			if st.pressed:
				if _touch_index == -1 and contains_screen_point(st.position):
					_touch_index = st.index
					_drag_offset = st.position - get_center_screen()
					_is_active = true
					queue_redraw()
					if is_inside_tree() and get_viewport() != null:
						get_viewport().set_input_as_handled()
			elif st.index == _touch_index:
				_touch_index = -1
				_is_active = false
				queue_redraw()
				if is_inside_tree() and get_viewport() != null:
					get_viewport().set_input_as_handled()
		else:
			if not st.pressed and st.index == _touch_index:
				_release(false)
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if sd.index == _touch_index:
			if edit_mode:
				layout_dragged.emit(control_id, sd.position - _drag_offset)
				if is_inside_tree() and get_viewport() != null:
					get_viewport().set_input_as_handled()
			else:
				_drag_to(sd.position)
	elif edit_mode and event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed and contains_screen_point(mb.position):
				_mouse_dragging = true
				_is_active = true
				_drag_offset = mb.position - get_center_screen()
				queue_redraw()
				if is_inside_tree() and get_viewport() != null:
					get_viewport().set_input_as_handled()
			elif not mb.pressed and _mouse_dragging:
				_mouse_dragging = false
				_is_active = false
				queue_redraw()
				if is_inside_tree() and get_viewport() != null:
					get_viewport().set_input_as_handled()
	elif edit_mode and event is InputEventMouseMotion and _mouse_dragging:
		var mm := event as InputEventMouseMotion
		layout_dragged.emit(control_id, mm.position - _drag_offset)
		if is_inside_tree() and get_viewport() != null:
			get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if edit_mode or not _is_active_visible():
		return
	if is_inside_tree() and get_tree() != null and get_tree().paused:
		return
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed and _touch_index == -1:
			if _is_in_zone(st.position) and not _hits_excluded_control(st.position):
				_touch_index = st.index
				_activate_at(st.position)
				if is_inside_tree() and get_viewport() != null:
					get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	var needs_redraw := false
	var target_a := 1.0 if _is_active else 0.0
	if absf(_active_alpha - target_a) > 0.005:
		_active_alpha = lerpf(_active_alpha, target_a, minf(1.0, delta * 12.0))
		needs_redraw = true
	else:
		_active_alpha = target_a

	if not _is_active:
		if _knob_offset.length_squared() > 0.25:
			_knob_offset = _knob_offset.lerp(Vector2.ZERO, minf(1.0, delta * 18.0))
			needs_redraw = true
		elif _knob_offset != Vector2.ZERO:
			_knob_offset = Vector2.ZERO
			needs_redraw = true
		if _base_center.distance_squared_to(_default_center) > 0.25:
			_base_center = _base_center.lerp(_default_center, minf(1.0, delta * 14.0))
			needs_redraw = true
		elif _base_center != _default_center:
			_base_center = _default_center
			needs_redraw = true

	if edit_mode:
		_pulse_phase += delta * 4.2
		needs_redraw = true

	if needs_redraw:
		queue_redraw()


func _is_in_zone(global_pt: Vector2) -> bool:
	if contains_screen_point(global_pt):
		return true
	if not dynamic_floating:
		return false
	var vp := get_viewport_rect().size if is_inside_tree() else (safe_rect_px.end if safe_rect_px.size.x > 1.0 else Vector2(1280.0, 720.0))
	if vp.x <= 1.0 or vp.y <= 1.0:
		return false
	return global_pt.x <= vp.x * max_x_ratio and global_pt.y >= top_margin_px


func _hits_excluded_control(pt: Vector2) -> bool:
	for ctrl in exclusion_controls:
		if ctrl == null or not is_instance_valid(ctrl):
			continue
		var ctrl_vis := ctrl.is_visible_in_tree() if ctrl.is_inside_tree() else ctrl.visible
		if not ctrl_vis:
			continue
		if ctrl.has_method("contains_screen_point"):
			if bool(ctrl.call("contains_screen_point", pt)):
				return true
		elif ctrl.get_global_rect().has_point(pt):
			return true
	return false


func _clamp_base_to_safe(local_pt: Vector2) -> Vector2:
	var vp := get_viewport_rect().size if is_inside_tree() else (safe_rect_px.end if safe_rect_px.size.x > 1.0 else Vector2(1280.0, 720.0))
	if vp.x <= 1.0 or vp.y <= 1.0:
		return local_pt
	var eff_r := get_effective_radius()
	var g := local_pt + global_position
	var min_x := (safe_rect_px.position.x if safe_rect_px.size.x > 1.0 else 0.0) + eff_r + 8.0
	var max_x := vp.x * max_x_ratio - eff_r * 0.4
	var min_y := maxf(top_margin_px, (safe_rect_px.position.y if safe_rect_px.size.y > 1.0 else 0.0) + eff_r + 8.0)
	var max_y := (safe_rect_px.end.y if safe_rect_px.size.y > 1.0 else vp.y) - eff_r - 8.0
	g.x = clampf(g.x, min_x, maxf(min_x, max_x))
	g.y = clampf(g.y, min_y, maxf(min_y, max_y))
	return g - global_position


func _activate_at(global_pt: Vector2) -> void:
	_is_active = true
	var local_pt := global_pt - global_position
	if dynamic_floating:
		_base_center = _clamp_base_to_safe(local_pt)
	else:
		_base_center = _default_center
	_knob_offset = Vector2.ZERO
	output = Vector2.ZERO
	is_auto_sprinting = false
	queue_redraw()


func _drag_to(global_pt: Vector2) -> void:
	var eff_r := get_effective_radius()
	var local_pt := global_pt - global_position
	var delta := local_pt - _base_center
	var dist := delta.length()

	# Gentle dynamic follow when thumb drags beyond outer rim
	if dynamic_floating and dist > eff_r * 1.18:
		var follow := delta.normalized() * (dist - eff_r * 1.18) * 0.45
		_base_center = _clamp_base_to_safe(_base_center + follow)
		delta = local_pt - _base_center
		dist = delta.length()

	var clamped_delta := delta
	if dist > eff_r:
		clamped_delta = delta.normalized() * eff_r
	_knob_offset = clamped_delta

	var norm_len := minf(1.0, dist / maxf(1.0, eff_r))
	if norm_len < deadzone:
		output = Vector2.ZERO
		is_auto_sprinting = false
	else:
		var raw_mag := (norm_len - deadzone) / maxf(0.01, 1.0 - deadzone)
		# Apply joystick sensitivity smoothly (higher sensitivity reaches full speed faster)
		var curved := clampf(pow(raw_mag, 1.0 / clampf(sensitivity, 0.5, 2.0)), 0.0, 1.0)
		output = delta.normalized() * curved
		# Auto-sprint triggers when pushing firmly forward (up on screen = negative y)
		is_auto_sprinting = auto_sprint_enabled and (dist >= eff_r * 0.92) and (output.y < -0.55)
	queue_redraw()


func _release(instant: bool = false) -> void:
	_touch_index = -1
	_mouse_dragging = false
	_is_active = false
	output = Vector2.ZERO
	is_auto_sprinting = false
	if instant:
		_base_center = _default_center
		_knob_offset = Vector2.ZERO
	queue_redraw()


func _draw() -> void:
	var eff_r := get_effective_radius()
	if eff_r < 12.0:
		return
	var op := opacity_scale
	# Unobtrusive when idle, rich golden gleam when active
	var idle_factor := lerpf(0.76, 1.0, _active_alpha)
	var base_a := clampf(0.56 * op * idle_factor, 0.22, 0.80)
	var ring_a := clampf((0.68 + 0.30 * _active_alpha) * op, 0.28, 0.96)
	var knob_a := clampf((0.76 + 0.22 * _active_alpha) * op, 0.32, 0.98)

	var gold_outer := Color(0.84, 0.72, 0.44, ring_a)
	var gold_bright := Color(0.98, 0.88, 0.58, clampf(ring_a * 1.05, 0.0, 1.0))
	var gold_dim := Color(0.68, 0.56, 0.32, ring_a * 0.44)

	# Soft dark drop-halo + translucent obsidian base disc
	draw_circle(_base_center, eff_r + 3.5, Color(0.02, 0.02, 0.03, base_a * 0.48))
	draw_circle(_base_center, eff_r, Color(0.055, 0.058, 0.068, base_a))
	# Inner subtle shading ring
	draw_arc(_base_center, eff_r * 0.92, 0.0, TAU, 48, Color(0.64, 0.52, 0.30, ring_a * 0.32), 1.3, true)
	# Crisp antique-gold outer bezel ring
	draw_arc(_base_center, eff_r, 0.0, TAU, 56, gold_outer, 2.5, true)
	# Subtle top & bottom metallic gold glint arcs
	draw_arc(_base_center, eff_r, -PI * 0.72, -PI * 0.28, 22, Color(gold_bright.r, gold_bright.g, gold_bright.b, ring_a * 0.70), 3.0, true)
	draw_arc(_base_center, eff_r, PI * 0.28, PI * 0.72, 22, Color(gold_bright.r, gold_bright.g, gold_bright.b, ring_a * 0.46), 2.4, true)

	# Delicate inner crosshairs & 4 cardinal golden arrowheads/chevrons (N/E/S/W)
	for i in range(4):
		var ang := float(i) * (PI * 0.5) - PI * 0.5
		var dir := Vector2(cos(ang), sin(ang))
		var perp := Vector2(-dir.y, dir.x)
		# Thin spoke from center zone toward chevron
		draw_line(_base_center + dir * (eff_r * 0.42), _base_center + dir * (eff_r * 0.64), gold_dim, 1.2, true)
		# Cardinal chevron arrowhead
		var tip := _base_center + dir * (eff_r * 0.83)
		var back := _base_center + dir * (eff_r * 0.69)
		var wing := eff_r * 0.105
		var chev_pts := PackedVector2Array([
			back - perp * wing,
			tip,
			back + perp * wing,
		])
		draw_polyline(chev_pts, Color(gold_bright.r, gold_bright.g, gold_bright.b, ring_a * 0.78), 2.1, true)
		# Tiny diamond stud on the outer gold rim
		var d_c := _base_center + dir * eff_r
		var ds := 3.0
		var stud := PackedVector2Array([
			d_c + dir * ds,
			d_c + perp * (ds * 0.75),
			d_c - dir * ds,
			d_c - perp * (ds * 0.75),
		])
		draw_colored_polygon(stud, Color(gold_bright.r, gold_bright.g, gold_bright.b, ring_a * 0.88))

	# Dynamic warm-gold directional glow arc following thumb angle
	var mag := output.length()
	if _is_active and mag > 0.08:
		var ang := atan2(output.y, output.x)
		var arc_col := Color(1.0, 0.84, 0.34, 0.96 * op) if is_auto_sprinting else Color(0.94, 0.80, 0.44, 0.86 * op)
		draw_arc(_base_center, eff_r - 1.2, ang - 0.48, ang + 0.48, 20, arc_col, 3.8, true)

	# Auto-sprint forward chevron indicator when auto-push mode is active
	if auto_sprint_enabled and _is_active:
		var sp_y := _base_center.y - eff_r - 12.0
		var sp_col := Color(1.0, 0.86, 0.36, 0.96 * op) if is_auto_sprinting else Color(0.84, 0.74, 0.48, 0.48 * op)
		var chev := PackedVector2Array([
			Vector2(_base_center.x - 10.0, sp_y + 5.0),
			Vector2(_base_center.x, sp_y - 5.0),
			Vector2(_base_center.x + 10.0, sp_y + 5.0),
		])
		draw_polyline(chev, sp_col, 2.6, true)

	# Center thumbstick knob (obsidian core + subtle highlight + crisp pale-gold rim)
	var knob_pos := _base_center + _knob_offset
	var knob_r := eff_r * 0.35
	var knob_rim := Color(1.0, 0.88, 0.46, knob_a) if is_auto_sprinting else Color(0.88, 0.78, 0.54, knob_a)
	draw_circle(knob_pos, knob_r * 1.16, Color(0.02, 0.02, 0.03, knob_a * 0.36))
	draw_circle(knob_pos, knob_r, Color(0.16, 0.17, 0.19, clampf(knob_a * 0.90, 0.30, 0.96)))
	draw_circle(knob_pos, knob_r * 0.76, Color(0.22, 0.23, 0.25, clampf(knob_a * 0.55, 0.18, 0.72)))
	draw_arc(knob_pos, knob_r, 0.0, TAU, 36, knob_rim, 2.4, true)
	draw_arc(knob_pos, knob_r - 3.0, -PI * 0.78, -PI * 0.22, 16, Color(0.98, 0.92, 0.76, knob_a * 0.35), 1.5, true)

	# Edit mode highlight ring
	if edit_mode:
		var pulse := 0.55 + 0.45 * sin(_pulse_phase)
		draw_arc(_base_center, eff_r + 6.0, 0.0, TAU, 44, Color(0.98, 0.88, 0.34, 0.55 + 0.35 * pulse), 2.4, true)
		var font := ThemeDB.fallback_font
		if font != null:
			var txt := "JOYSTICK"
			var tsize := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_CENTER, -1, 12)
			draw_string(font, Vector2(_base_center.x - tsize.x * 0.5, _base_center.y + eff_r + 18.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1.0, 0.94, 0.52, 0.92))
