class_name TouchLookPad
extends Control

signal look_dragged(relative_delta: Vector2)

var enabled: bool = true
var edit_mode: bool = false
var min_x_ratio: float = 0.44
var top_margin_px: float = 96.0
var exclusion_controls: Array[Control] = []

var _touch_index: int = -1
var _last_touch_pos: Vector2 = Vector2.ZERO
var _is_dragging: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func set_edit_mode(active: bool) -> void:
	edit_mode = active
	if active:
		cancel_touch()
	queue_redraw()


func cancel_touch() -> void:
	_touch_index = -1
	_is_dragging = false


func is_touch_active() -> bool:
	return _touch_index != -1


func get_active_touch_index() -> int:
	return _touch_index


func _is_active_visible() -> bool:
	return is_visible_in_tree() if is_inside_tree() else visible


func _input(event: InputEvent) -> void:
	if not enabled or edit_mode or not _is_active_visible():
		if _touch_index != -1:
			cancel_touch()
		return
	if is_inside_tree() and get_tree() != null and get_tree().paused:
		if _touch_index != -1:
			cancel_touch()
		return

	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if not st.pressed and st.index == _touch_index:
			cancel_touch()
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if sd.index == _touch_index:
			var delta_vec := sd.relative
			if delta_vec.length_squared() < 0.0001:
				delta_vec = sd.position - _last_touch_pos
			_last_touch_pos = sd.position
			_is_dragging = true
			if delta_vec.length_squared() > 0.0001:
				look_dragged.emit(delta_vec)


func _unhandled_input(event: InputEvent) -> void:
	if not enabled or edit_mode or not _is_active_visible():
		return
	if is_inside_tree() and get_tree() != null and get_tree().paused:
		return
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed and _touch_index == -1:
			if _is_in_look_zone(st.position) and not _hits_excluded_control(st.position):
				_touch_index = st.index
				_last_touch_pos = st.position
				_is_dragging = false
				if is_inside_tree() and get_viewport() != null:
					get_viewport().set_input_as_handled()


func _is_in_look_zone(pt: Vector2) -> bool:
	var vp := get_viewport_rect().size if is_inside_tree() else size
	if vp.x <= 1.0 or vp.y <= 1.0:
		vp = Vector2(1280.0, 720.0)
	return pt.x >= vp.x * min_x_ratio and pt.y >= top_margin_px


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


func _draw() -> void:
	if not edit_mode:
		return
	var vp := size
	if vp.x <= 1.0 or vp.y <= 1.0:
		return
	var rect := Rect2(vp.x * min_x_ratio, top_margin_px, vp.x * (1.0 - min_x_ratio) - 8.0, vp.y - top_margin_px - 8.0)
	draw_rect(rect, Color(0.84, 0.70, 0.38, 0.07), true)
	draw_rect(rect, Color(0.88, 0.75, 0.46, 0.38), false, 1.6)
	var font := ThemeDB.fallback_font
	if font != null:
		var txt := "CAMERA SWIPE ZONE (GESER AREA INI)"
		var fsize := 13
		var tsize := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize)
		draw_string(font, Vector2(rect.position.x + rect.size.x * 0.5 - tsize.x * 0.5, rect.position.y + 24.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color(0.96, 0.86, 0.58, 0.86))
