class_name HotbarSlotIcon
extends Control

var icon_type: String = ""
var accent_color: Color = Color(0.85, 0.88, 0.92)
var is_dimmed: bool = false


func set_icon(p_type: String, p_accent: Color, p_dimmed: bool = false) -> void:
	if icon_type == p_type and accent_color == p_accent and is_dimmed == p_dimmed:
		return
	icon_type = p_type
	accent_color = p_accent
	is_dimmed = p_dimmed
	queue_redraw()


func _draw() -> void:
	if icon_type == "":
		return
	var s := minf(size.x, size.y)
	if s <= 4.0:
		return
	var cx := size.x * 0.5
	var cy := size.y * 0.5
	var r := s * 0.39
	var alpha := 0.38 if is_dimmed else 1.0

	match icon_type:
		"axe":
			_draw_axe(cx, cy, r, alpha)
		"sword":
			_draw_sword(cx, cy, r, alpha)
		"shield":
			_draw_shield(cx, cy, r, alpha)
		"pickaxe":
			_draw_pickaxe(cx, cy, r, alpha)
		"torch":
			_draw_torch(cx, cy, r, alpha)
		"berries":
			_draw_berries(cx, cy, r, alpha)
		"wood":
			_draw_wood(cx, cy, r, alpha)
		"stone":
			_draw_stone(cx, cy, r, alpha)
		"ore":
			_draw_ore(cx, cy, r, alpha)
		"campfire":
			_draw_campfire(cx, cy, r, alpha)
		"shelter":
			_draw_shelter(cx, cy, r, alpha)
		_:
			draw_circle(Vector2(cx, cy), r * 0.45, Color(accent_color.r, accent_color.g, accent_color.b, alpha))


func _draw_shield(cx: float, cy: float, r: float, a: float) -> void:
	var outer := Color(accent_color.r, accent_color.g, accent_color.b, a)
	var inner := Color(0.22, 0.28, 0.34, a)
	var rim := Color(0.95, 0.88, 0.62, a)
	var poly := PackedVector2Array([
		Vector2(cx - r * 0.72, cy - r * 0.68),
		Vector2(cx, cy - r * 0.84),
		Vector2(cx + r * 0.72, cy - r * 0.68),
		Vector2(cx + r * 0.64, cy + r * 0.16),
		Vector2(cx, cy + r * 0.88),
		Vector2(cx - r * 0.64, cy + r * 0.16),
	])
	draw_colored_polygon(poly, outer)
	var inner_poly := PackedVector2Array([
		Vector2(cx - r * 0.50, cy - r * 0.48),
		Vector2(cx, cy - r * 0.60),
		Vector2(cx + r * 0.50, cy - r * 0.48),
		Vector2(cx + r * 0.44, cy + r * 0.10),
		Vector2(cx, cy + r * 0.62),
		Vector2(cx - r * 0.44, cy + r * 0.10),
	])
	draw_colored_polygon(inner_poly, inner)
	draw_polyline(PackedVector2Array([poly[0], poly[1], poly[2], poly[3], poly[4], poly[5], poly[0]]), rim, 2.0, true)


func _draw_axe(cx: float, cy: float, r: float, a: float) -> void:
	var wood := Color(0.62, 0.40, 0.22, a)
	var steel := Color(0.82, 0.87, 0.92, a)
	var edge := Color(1.0, 0.98, 0.94, a)
	var dark := Color(0.32, 0.36, 0.42, a)

	draw_line(Vector2(cx - r * 0.72, cy + r * 0.78), Vector2(cx + r * 0.54, cy - r * 0.64), wood, maxf(3.2, r * 0.22), true)
	var blade_r := PackedVector2Array([
		Vector2(cx + r * 0.16, cy - r * 0.22),
		Vector2(cx + r * 0.82, cy - r * 0.50),
		Vector2(cx + r * 0.90, cy + r * 0.04),
		Vector2(cx + r * 0.44, cy + r * 0.28),
	])
	var blade_l := PackedVector2Array([
		Vector2(cx + r * 0.12, cy - r * 0.28),
		Vector2(cx - r * 0.36, cy - r * 0.84),
		Vector2(cx + r * 0.18, cy - r * 0.92),
		Vector2(cx + r * 0.42, cy - r * 0.56),
	])
	draw_colored_polygon(blade_r, steel)
	draw_colored_polygon(blade_l, steel)
	draw_polyline(PackedVector2Array([blade_r[1], blade_r[2], blade_r[3]]), edge, 1.8, true)
	draw_polyline(PackedVector2Array([blade_l[1], blade_l[2]]), edge, 1.8, true)
	draw_circle(Vector2(cx + r * 0.28, cy - r * 0.36), r * 0.17, dark)


func _draw_sword(cx: float, cy: float, r: float, a: float) -> void:
	var blade := Color(0.84, 0.90, 0.98, a)
	var sheen := Color(1.0, 1.0, 1.0, a)
	var gold := Color(0.94, 0.76, 0.28, a)
	var grip := Color(0.42, 0.26, 0.16, a)

	var poly := PackedVector2Array([
		Vector2(cx - r * 0.22, cy + r * 0.30),
		Vector2(cx + r * 0.68, cy - r * 0.82),
		Vector2(cx + r * 0.88, cy - r * 0.86),
		Vector2(cx + r * 0.84, cy - r * 0.64),
		Vector2(cx - r * 0.04, cy + r * 0.44),
	])
	draw_colored_polygon(poly, blade)
	draw_line(Vector2(cx - r * 0.08, cy + r * 0.28), Vector2(cx + r * 0.78, cy - r * 0.76), sheen, 1.8, true)
	draw_line(Vector2(cx - r * 0.54, cy + r * 0.08), Vector2(cx + r * 0.14, cy + r * 0.62), gold, maxf(3.2, r * 0.22), true)
	draw_line(Vector2(cx - r * 0.28, cy + r * 0.42), Vector2(cx - r * 0.72, cy + r * 0.82), grip, maxf(3.0, r * 0.20), true)
	draw_circle(Vector2(cx - r * 0.76, cy + r * 0.86), r * 0.17, gold)


func _draw_pickaxe(cx: float, cy: float, r: float, a: float) -> void:
	var wood := Color(0.60, 0.38, 0.20, a)
	var iron := Color(0.68, 0.75, 0.84, a)
	var edge := Color(0.94, 0.97, 1.0, a)
	var band := Color(0.36, 0.40, 0.46, a)

	# Diagonal wooden handle
	draw_line(Vector2(cx - r * 0.72, cy + r * 0.78), Vector2(cx + r * 0.44, cy - r * 0.46), wood, maxf(3.2, r * 0.22), true)
	# Curved mining pick head (two tapered spikes)
	var head := PackedVector2Array([
		Vector2(cx - r * 0.58, cy - r * 0.70),
		Vector2(cx + r * 0.02, cy - r * 0.80),
		Vector2(cx + r * 0.52, cy - r * 0.50),
		Vector2(cx + r * 0.84, cy + r * 0.02),
		Vector2(cx + r * 0.76, cy + r * 0.34),
		Vector2(cx + r * 0.46, cy - r * 0.14),
		Vector2(cx + r * 0.22, cy - r * 0.34),
		Vector2(cx - r * 0.14, cy - r * 0.54),
	])
	draw_colored_polygon(head, iron)
	draw_polyline(PackedVector2Array([head[0], head[1], head[2], head[3], head[4]]), edge, 1.8, true)
	draw_circle(Vector2(cx + r * 0.34, cy - r * 0.38), r * 0.16, band)


func _draw_torch(cx: float, cy: float, r: float, a: float) -> void:
	var wood := Color(0.56, 0.34, 0.16, a)
	var iron := Color(0.38, 0.40, 0.44, a)
	var flame_out := Color(0.98, 0.44, 0.10, a)
	var flame_in := Color(1.0, 0.88, 0.30, a)

	# Glow halo behind flame
	draw_circle(Vector2(cx + r * 0.26, cy - r * 0.44), r * 0.46, Color(1.0, 0.62, 0.16, a * 0.28))
	# Shaft
	draw_line(Vector2(cx - r * 0.54, cy + r * 0.80), Vector2(cx + r * 0.18, cy - r * 0.14), wood, maxf(4.2, r * 0.28), true)
	# Torch head iron wrap
	draw_line(Vector2(cx + r * 0.06, cy - r * 0.02), Vector2(cx + r * 0.26, cy - r * 0.26), iron, maxf(5.2, r * 0.34), true)
	# Flame
	var outer := PackedVector2Array([
		Vector2(cx + r * 0.46, cy - r * 0.92),
		Vector2(cx + r * 0.64, cy - r * 0.36),
		Vector2(cx + r * 0.34, cy - r * 0.12),
		Vector2(cx + r * 0.02, cy - r * 0.28),
		Vector2(cx + r * 0.10, cy - r * 0.66),
	])
	draw_colored_polygon(outer, flame_out)
	var inner := PackedVector2Array([
		Vector2(cx + r * 0.40, cy - r * 0.64),
		Vector2(cx + r * 0.48, cy - r * 0.34),
		Vector2(cx + r * 0.26, cy - r * 0.22),
		Vector2(cx + r * 0.16, cy - r * 0.40),
	])
	draw_colored_polygon(inner, flame_in)


func _draw_berries(cx: float, cy: float, r: float, a: float) -> void:
	var leaf := Color(0.28, 0.74, 0.34, a)
	var berry_dark := Color(0.74, 0.14, 0.26, a)
	var berry := Color(0.94, 0.24, 0.36, a)
	var shine := Color(1.0, 0.78, 0.82, a)

	var leaf_l := PackedVector2Array([
		Vector2(cx, cy - r * 0.35),
		Vector2(cx - r * 0.65, cy - r * 0.78),
		Vector2(cx - r * 0.12, cy - r * 0.86),
	])
	var leaf_r := PackedVector2Array([
		Vector2(cx, cy - r * 0.35),
		Vector2(cx + r * 0.66, cy - r * 0.74),
		Vector2(cx + r * 0.20, cy - r * 0.88),
	])
	draw_colored_polygon(leaf_l, leaf)
	draw_colored_polygon(leaf_r, leaf.lightened(0.08))

	var pts: Array[Vector2] = [
		Vector2(cx - r * 0.34, cy + r * 0.06),
		Vector2(cx + r * 0.34, cy + r * 0.06),
		Vector2(cx, cy + r * 0.44),
	]
	for pt in pts:
		draw_circle(pt, r * 0.35, berry_dark)
		draw_circle(pt + Vector2(-r * 0.04, -r * 0.04), r * 0.29, berry)
		draw_circle(pt + Vector2(-r * 0.11, -r * 0.11), r * 0.09, shine)


func _draw_wood(cx: float, cy: float, r: float, a: float) -> void:
	var bark := Color(0.48, 0.28, 0.14, a)
	var bark_hi := Color(0.62, 0.39, 0.21, a)
	var cut := Color(0.84, 0.68, 0.44, a)
	var ring := Color(0.56, 0.38, 0.22, a)

	# Bottom-left log + top-right stacked log
	var log1 := PackedVector2Array([
		Vector2(cx - r * 0.76, cy + r * 0.18),
		Vector2(cx + r * 0.34, cy - r * 0.42),
		Vector2(cx + r * 0.68, cy + r * 0.06),
		Vector2(cx - r * 0.42, cy + r * 0.68),
	])
	draw_colored_polygon(log1, bark)
	draw_line(Vector2(cx - r * 0.60, cy + r * 0.20), Vector2(cx + r * 0.36, cy - r * 0.30), bark_hi, 2.2, true)
	draw_circle(Vector2(cx - r * 0.56, cy + r * 0.42), r * 0.30, bark.darkened(0.15))
	draw_circle(Vector2(cx - r * 0.56, cy + r * 0.42), r * 0.24, cut)
	draw_arc(Vector2(cx - r * 0.56, cy + r * 0.42), r * 0.12, 0.0, TAU, 12, ring, 1.4, true)

	# Second log peeking behind
	draw_circle(Vector2(cx + r * 0.46, cy - r * 0.18), r * 0.28, bark.darkened(0.12))
	draw_circle(Vector2(cx + r * 0.46, cy - r * 0.18), r * 0.21, cut)
	draw_arc(Vector2(cx + r * 0.46, cy - r * 0.18), r * 0.10, 0.0, TAU, 10, ring, 1.2, true)


func _draw_stone(cx: float, cy: float, r: float, a: float) -> void:
	var dark := Color(0.42, 0.45, 0.49, a)
	var mid := Color(0.62, 0.65, 0.70, a)
	var hi := Color(0.82, 0.85, 0.88, a)

	var rock := PackedVector2Array([
		Vector2(cx - r * 0.78, cy + r * 0.36),
		Vector2(cx - r * 0.62, cy - r * 0.42),
		Vector2(cx - r * 0.04, cy - r * 0.74),
		Vector2(cx + r * 0.68, cy - r * 0.36),
		Vector2(cx + r * 0.80, cy + r * 0.32),
		Vector2(cx + r * 0.26, cy + r * 0.68),
		Vector2(cx - r * 0.46, cy + r * 0.64),
	])
	draw_colored_polygon(rock, dark)
	var facet := PackedVector2Array([
		Vector2(cx - r * 0.54, cy - r * 0.32),
		Vector2(cx - r * 0.04, cy - r * 0.64),
		Vector2(cx + r * 0.54, cy - r * 0.26),
		Vector2(cx + r * 0.08, cy + r * 0.16),
	])
	draw_colored_polygon(facet, mid)
	draw_line(Vector2(cx - r * 0.44, cy - r * 0.32), Vector2(cx - r * 0.04, cy - r * 0.58), hi, 2.0, true)


func _draw_ore(cx: float, cy: float, r: float, a: float) -> void:
	var rock := Color(0.28, 0.30, 0.36, a)
	var crystal := Color(0.26, 0.88, 1.0, a)
	var shine := Color(0.82, 0.98, 1.0, a)

	var base := PackedVector2Array([
		Vector2(cx - r * 0.76, cy + r * 0.44),
		Vector2(cx - r * 0.58, cy - r * 0.34),
		Vector2(cx + r * 0.02, cy - r * 0.68),
		Vector2(cx + r * 0.68, cy - r * 0.26),
		Vector2(cx + r * 0.74, cy + r * 0.44),
		Vector2(cx - r * 0.12, cy + r * 0.70),
	])
	draw_colored_polygon(base, rock)

	var c1 := PackedVector2Array([
		Vector2(cx - r * 0.34, cy + r * 0.06),
		Vector2(cx - r * 0.12, cy - r * 0.54),
		Vector2(cx + r * 0.16, cy - r * 0.14),
		Vector2(cx - r * 0.08, cy + r * 0.24),
	])
	var c2 := PackedVector2Array([
		Vector2(cx + r * 0.14, cy + r * 0.14),
		Vector2(cx + r * 0.42, cy - r * 0.32),
		Vector2(cx + r * 0.54, cy + r * 0.06),
		Vector2(cx + r * 0.28, cy + r * 0.36),
	])
	draw_colored_polygon(c1, crystal)
	draw_colored_polygon(c2, crystal.lightened(0.12))
	draw_circle(Vector2(cx - r * 0.08, cy - r * 0.28), r * 0.09, shine)


func _draw_campfire(cx: float, cy: float, r: float, a: float) -> void:
	var log_c := Color(0.54, 0.32, 0.16, a)
	var flame_out := Color(0.96, 0.42, 0.12, a)
	var flame_in := Color(1.0, 0.84, 0.24, a)

	draw_line(Vector2(cx - r * 0.78, cy + r * 0.72), Vector2(cx + r * 0.76, cy + r * 0.30), log_c, maxf(3.8, r * 0.26), true)
	draw_line(Vector2(cx - r * 0.76, cy + r * 0.30), Vector2(cx + r * 0.78, cy + r * 0.72), log_c.darkened(0.14), maxf(3.8, r * 0.26), true)

	var outer := PackedVector2Array([
		Vector2(cx, cy - r * 0.88),
		Vector2(cx + r * 0.48, cy - r * 0.14),
		Vector2(cx + r * 0.36, cy + r * 0.36),
		Vector2(cx - r * 0.36, cy + r * 0.36),
		Vector2(cx - r * 0.48, cy - r * 0.14),
	])
	draw_colored_polygon(outer, flame_out)
	var inner := PackedVector2Array([
		Vector2(cx, cy - r * 0.44),
		Vector2(cx + r * 0.24, cy + r * 0.04),
		Vector2(cx + r * 0.18, cy + r * 0.32),
		Vector2(cx - r * 0.18, cy + r * 0.32),
		Vector2(cx - r * 0.24, cy + r * 0.04),
	])
	draw_colored_polygon(inner, flame_in)


func _draw_shelter(cx: float, cy: float, r: float, a: float) -> void:
	var plank := Color(0.64, 0.44, 0.24, a)
	var plank_dark := Color(0.46, 0.30, 0.16, a)
	var beam := Color(0.78, 0.56, 0.30, a)

	for i in range(4):
		var px := cx - r * 0.68 + float(i) * (r * 0.45)
		var col := plank if (i % 2 == 0) else plank_dark
		var poly := PackedVector2Array([
			Vector2(px - r * 0.17, cy + r * 0.74),
			Vector2(px - r * 0.17, cy - r * 0.44),
			Vector2(px, cy - r * 0.76),
			Vector2(px + r * 0.17, cy - r * 0.44),
			Vector2(px + r * 0.17, cy + r * 0.74),
		])
		draw_colored_polygon(poly, col)

	draw_rect(Rect2(cx - r * 0.88, cy - r * 0.22, r * 1.76, r * 0.22), beam)
	draw_rect(Rect2(cx - r * 0.88, cy + r * 0.30, r * 1.76, r * 0.22), beam.darkened(0.10))
