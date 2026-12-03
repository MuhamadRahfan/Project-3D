class_name MinimapUI
extends Control

var _arena_ref: Node = null
var _pulse: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(152, 152)


func bind_arena(arena: Node) -> void:
	_arena_ref = arena


func _process(delta: float) -> void:
	if not visible or _arena_ref == null:
		return
	_pulse += delta * 4.0
	queue_redraw()


func _draw() -> void:
	var center := size * 0.5
	var map_r := minf(size.x, size.y) * 0.47
	var world_r := GameConfig.WORLD_RADIUS + 4.0
	var scale_f := map_r / world_r

	draw_circle(center, map_r + 3.0, Color(0.05, 0.08, 0.07, 0.86))

	# Biome regions
	for bid_v in GameConfig.BIOMES.keys():
		var b: Dictionary = GameConfig.BIOMES[bid_v]
		var bc: Vector2 = b["center"]
		var br: float = float(b["radius"]) * scale_f
		var bcol: Color = b["map_color"]
		var pt := center + bc * scale_f
		if pt.distance_to(center) + br * 0.5 <= map_r + 8.0:
			draw_circle(pt, minf(br, map_r * 0.46), bcol)

	# Forest ponds
	for pond_v in GameConfig.WORLD_PONDS:
		var pond: Dictionary = pond_v
		var pp: Vector2 = pond["pos"]
		var pr: float = float(pond["radius"]) * scale_f
		draw_circle(center + pp * scale_f, maxf(3.0, pr), Color(0.20, 0.68, 0.78, 0.80))

	# Stone roads from world_builder
	if _arena_ref != null and _arena_ref.get("world_builder") != null:
		var wb: WorldBuilder = _arena_ref.world_builder
		for poly: PackedVector2Array in wb.road_polylines:
			for i in range(poly.size() - 1):
				var p1 := center + poly[i] * scale_f
				var p2 := center + poly[i + 1] * scale_f
				draw_line(p1, p2, Color(0.76, 0.74, 0.64, 0.54), 2.0, true)

	draw_arc(center, map_r, 0.0, TAU, 48, Color(0.62, 0.78, 0.68, 0.82), 2.5, true)

	# North dot
	draw_circle(center + Vector2(0.0, -map_r + 8.0), 2.8, Color(0.95, 0.45, 0.42, 0.85))

	if _arena_ref == null:
		return

	# Interactables (Sanctuary, Forge, Shrines, Chests, Relics)
	var interactables: Array = _arena_ref.get_interactables()
	for it_v in interactables:
		var it: WorldInteractable = it_v
		var pt := center + Vector2(it.global_position.x, it.global_position.z) * scale_f
		match it.kind:
			WorldInteractable.Kind.SANCTUARY:
				draw_circle(pt, 4.4, Color(0.32, 0.96, 0.78))
			WorldInteractable.Kind.FORGE:
				draw_rect(Rect2(pt - Vector2(3.0, 3.0), Vector2(6.0, 6.0)), Color(1.0, 0.56, 0.18))
			WorldInteractable.Kind.SHRINE:
				if it.is_completed:
					draw_circle(pt, 3.6, Color(0.35, 0.92, 0.48, 0.85))
				else:
					var pr := 4.2 + sin(_pulse) * 1.1
					draw_circle(pt, pr, Color(1.0, 0.84, 0.24))
			WorldInteractable.Kind.CHEST:
				if not it.is_completed:
					draw_rect(Rect2(pt - Vector2(2.8, 2.8), Vector2(5.6, 5.6)), Color(1.0, 0.66, 0.20))
			WorldInteractable.Kind.RELIC:
				if not it.is_completed:
					draw_circle(pt, 2.8, Color(0.34, 0.98, 0.90))

	# Boss Altar indicator
	var qm: QuestManager = _arena_ref.quest_manager
	if qm != null and not qm.boss_defeated:
		var bpt := center + Vector2(GameConfig.BOSS_ALTAR_POS.x, GameConfig.BOSS_ALTAR_POS.z) * scale_f
		var br := 5.0 + sin(_pulse * 1.2) * 1.0
		draw_circle(bpt, br, Color(0.96, 0.22, 0.30))

	# Active enemies
	var enemies: Array = _arena_ref.get_active_enemies()
	for e_v in enemies:
		var e: Enemy = e_v
		if not e.is_targetable():
			continue
		var ept := center + Vector2(e.global_position.x, e.global_position.z) * scale_f
		if ept.distance_to(center) <= map_r - 2.0:
			var is_big := e.is_boss or e.is_guardian
			var col := Color(1.0, 0.18, 0.60) if is_big else Color(1.0, 0.30, 0.30)
			draw_circle(ept, 3.8 if is_big else 2.1, col)

	# Active quest pulsing target halo
	if qm != null and qm.has_active_target:
		var tpt := center + Vector2(qm.active_target_pos.x, qm.active_target_pos.z) * scale_f
		var halo_r := 6.8 + sin(_pulse * 1.5) * 2.0
		draw_arc(tpt, halo_r, 0.0, TAU, 20, Color(1.0, 0.92, 0.38, 0.92), 1.8, true)

	# Player directional triangle
	var player: Player = _arena_ref.player
	if player != null:
		var ppt := center + Vector2(player.global_position.x, player.global_position.z) * scale_f
		var fwd := Vector2(sin(player.rotation.y), cos(player.rotation.y)).normalized()
		var right := Vector2(-fwd.y, fwd.x)
		var tri := PackedVector2Array([
			ppt + fwd * 6.5,
			ppt - fwd * 4.5 + right * 4.2,
			ppt - fwd * 4.5 - right * 4.2,
		])
		draw_colored_polygon(tri, Color(0.98, 1.0, 0.96))
