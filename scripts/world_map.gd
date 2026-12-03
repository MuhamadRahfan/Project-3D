class_name WorldMapUI
extends CanvasLayer

signal resume_requested
signal fast_travel_requested
signal hero_select_requested

var _arena_ref: Node = null
var _map_canvas: Control = null
var _stats_label: Label = null
var _quest_label: Label = null


class FullMapCanvas extends Control:
	var arena_ref: Node = null

	func _draw() -> void:
		var center := size * 0.5
		var map_r := minf(size.x, size.y) * 0.45
		var world_r := GameConfig.WORLD_RADIUS + 4.0
		var sf := map_r / world_r

		draw_circle(center, map_r + 6.0, Color(0.06, 0.09, 0.08, 0.96))

		# Biomes
		for bid_v in GameConfig.BIOMES.keys():
			var b: Dictionary = GameConfig.BIOMES[bid_v]
			var bc: Vector2 = b["center"]
			var br: float = float(b["radius"]) * sf
			var pt := center + bc * sf
			draw_circle(pt, minf(br, map_r * 0.44), b["map_color"] as Color)

		# Forest ponds
		for pond_v in GameConfig.WORLD_PONDS:
			var pond: Dictionary = pond_v
			var pp: Vector2 = pond["pos"]
			var pr: float = float(pond["radius"]) * sf
			draw_circle(center + pp * sf, maxf(4.0, pr), Color(0.20, 0.68, 0.78, 0.85))

		# Stone trails
		if arena_ref != null and arena_ref.get("world_builder") != null:
			var wb: WorldBuilder = arena_ref.world_builder
			for poly: PackedVector2Array in wb.road_polylines:
				for i in range(poly.size() - 1):
					draw_line(center + poly[i] * sf, center + poly[i + 1] * sf, Color(0.84, 0.80, 0.66, 0.70), 3.5, true)

		draw_arc(center, map_r, 0.0, TAU, 64, Color(0.70, 0.86, 0.74, 0.88), 3.0, true)

		if arena_ref == null:
			return

		# Landmarks
		var items: Array = arena_ref.get_interactables()
		for it_v in items:
			var it: WorldInteractable = it_v
			var pt := center + Vector2(it.global_position.x, it.global_position.z) * sf
			match it.kind:
				WorldInteractable.Kind.SANCTUARY:
					draw_circle(pt, 8.0, Color(0.32, 0.96, 0.78))
				WorldInteractable.Kind.FORGE:
					draw_rect(Rect2(pt - Vector2(5.5, 5.5), Vector2(11.0, 11.0)), Color(1.0, 0.56, 0.18))
				WorldInteractable.Kind.SHRINE:
					var col := Color(0.35, 0.95, 0.50) if it.is_completed else Color(1.0, 0.84, 0.24)
					draw_circle(pt, 7.5, col)
					draw_arc(pt, 10.5, 0.0, TAU, 16, col, 2.0, true)
				WorldInteractable.Kind.CHEST:
					if not it.is_completed:
						draw_rect(Rect2(pt - Vector2(5.0, 5.0), Vector2(10.0, 10.0)), Color(1.0, 0.68, 0.22))
				WorldInteractable.Kind.RELIC:
					if not it.is_completed:
						draw_circle(pt, 5.0, Color(0.34, 0.98, 0.90))

		# Boss Altar
		var qm: QuestManager = arena_ref.quest_manager
		if qm != null and not qm.boss_defeated:
			var bpt := center + Vector2(GameConfig.BOSS_ALTAR_POS.x, GameConfig.BOSS_ALTAR_POS.z) * sf
			draw_circle(bpt, 9.0, Color(0.96, 0.20, 0.30))
			draw_arc(bpt, 13.0, 0.0, TAU, 18, Color(1.0, 0.40, 0.46), 2.0, true)

		# Enemies
		var enemies: Array = arena_ref.get_active_enemies()
		for e_v in enemies:
			var e: Enemy = e_v
			if not e.is_targetable():
				continue
			var ept := center + Vector2(e.global_position.x, e.global_position.z) * sf
			var er := 5.5 if (e.is_boss or e.is_guardian) else 3.0
			var ecol := Color(1.0, 0.22, 0.55) if (e.is_boss or e.is_guardian) else Color(1.0, 0.34, 0.32, 0.85)
			draw_circle(ept, er, ecol)

		# Player marker
		var player: Player = arena_ref.player
		if player != null:
			var ppt := center + Vector2(player.global_position.x, player.global_position.z) * sf
			var fwd := Vector2(sin(player.rotation.y), cos(player.rotation.y)).normalized()
			var right := Vector2(-fwd.y, fwd.x)
			var tri := PackedVector2Array([
				ppt + fwd * 11.0,
				ppt - fwd * 7.5 + right * 7.0,
				ppt - fwd * 7.5 - right * 7.0,
			])
			draw_colored_polygon(tri, Color(1.0, 1.0, 1.0))


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	visible = false
	_build_ui()


func bind_arena(arena: Node) -> void:
	_arena_ref = arena
	if _map_canvas != null:
		(_map_canvas as FullMapCanvas).arena_ref = arena


func open_map() -> void:
	_refresh_info()
	if _map_canvas != null:
		_map_canvas.queue_redraw()
	visible = true
	get_tree().paused = true


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.04, 0.07, 0.06, 0.88)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 40)
	margin.add_theme_constant_override("margin_right", 40)
	margin.add_theme_constant_override("margin_top", 28)
	margin.add_theme_constant_override("margin_bottom", 28)
	add_child(margin)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 28)
	margin.add_child(hbox)

	# Left: Fullscreen Stylized World Map
	var map_panel := PanelContainer.new()
	map_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var msb := StyleBoxFlat.new()
	msb.bg_color = Color(0.07, 0.10, 0.09, 0.92)
	msb.border_color = Color(0.36, 0.56, 0.42, 0.88)
	msb.set_border_width_all(3)
	msb.set_corner_radius_all(14)
	msb.content_margin_left = 12
	msb.content_margin_right = 12
	msb.content_margin_top = 12
	msb.content_margin_bottom = 12
	map_panel.add_theme_stylebox_override("panel", msb)
	hbox.add_child(map_panel)

	var map_vbox := VBoxContainer.new()
	map_panel.add_child(map_vbox)

	var map_title := Label.new()
	map_title.text = "WORLD MAP — BONEFALL GROVE"
	map_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	map_title.add_theme_font_size_override("font_size", 24)
	map_title.add_theme_color_override("font_color", Color(0.96, 0.88, 0.45))
	map_vbox.add_child(map_title)

	_map_canvas = FullMapCanvas.new()
	_map_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_map_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map_vbox.add_child(_map_canvas)

	var legend := Label.new()
	legend.text = "Cyan=Sanctuary  Orange=Forge  Gold=Shrine  Amber=Chest  Teal=Relic  Red=Boss/Foes"
	legend.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	legend.add_theme_font_size_override("font_size", 14)
	legend.add_theme_color_override("font_color", Color(0.75, 0.86, 0.80))
	map_vbox.add_child(legend)

	# Right: Hero Stats, Side Quests, Fast Travel & Pause Controls
	var right_panel := PanelContainer.new()
	right_panel.custom_minimum_size = Vector2(380, 0)
	right_panel.add_theme_stylebox_override("panel", msb)
	hbox.add_child(right_panel)

	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 14)
	right_panel.add_child(rv)

	var pause_lbl := Label.new()
	pause_lbl.text = "ADVENTURE JOURNAL"
	pause_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pause_lbl.add_theme_font_size_override("font_size", 26)
	pause_lbl.add_theme_color_override("font_color", Color(0.54, 0.94, 0.70))
	rv.add_child(pause_lbl)

	_stats_label = Label.new()
	_stats_label.add_theme_font_size_override("font_size", 17)
	_stats_label.add_theme_color_override("font_color", Color(0.88, 0.93, 0.90))
	rv.add_child(_stats_label)

	_quest_label = Label.new()
	_quest_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_quest_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_quest_label.add_theme_font_size_override("font_size", 16)
	_quest_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.48))
	rv.add_child(_quest_label)

	var ft_btn := Button.new()
	ft_btn.custom_minimum_size = Vector2(0, 52)
	ft_btn.text = "FAST TRAVEL: SANCTUARY"
	ft_btn.add_theme_font_size_override("font_size", 18)
	ft_btn.pressed.connect(func():
		AudioManager.play_sfx("dodge", -3.0, 0.05)
		visible = false
		get_tree().paused = false
		fast_travel_requested.emit()
	)
	rv.add_child(ft_btn)

	var resume_btn := Button.new()
	resume_btn.custom_minimum_size = Vector2(0, 54)
	resume_btn.text = "RESUME ADVENTURE"
	resume_btn.add_theme_font_size_override("font_size", 20)
	resume_btn.pressed.connect(func():
		AudioManager.play_sfx("click", -4.0, 0.04)
		visible = false
		get_tree().paused = false
		resume_requested.emit()
	)
	rv.add_child(resume_btn)

	var menu_btn := Button.new()
	menu_btn.custom_minimum_size = Vector2(0, 48)
	menu_btn.text = "HERO SELECT"
	menu_btn.add_theme_font_size_override("font_size", 18)
	menu_btn.pressed.connect(func():
		AudioManager.play_sfx("click", -4.0, 0.04)
		visible = false
		get_tree().paused = false
		hero_select_requested.emit()
	)
	rv.add_child(menu_btn)


func _refresh_info() -> void:
	if _arena_ref == null or _arena_ref.player == null:
		return
	var p: Player = _arena_ref.player
	var qm: QuestManager = _arena_ref.quest_manager
	var atk := int(round(p.base_damage * p.weapon_dmg_mult))
	_stats_label.text = (
		"Hero: %s (LV %d)\n"
		+ "HP: %d / %d   |   Armor: %.1f\n"
		+ "Attack: %d   |   Crit: %d%%\n"
		+ "Move Speed: %.1f   |   Gold: %d G\n"
		+ "World Tier: %d   |   Score: %d"
	) % [
		p.hero_id,
		p.level,
		ceili(p.hp),
		ceili(p.max_hp),
		p.armor,
		atk,
		int(round(p.crit_chance * 100.0)),
		p.move_speed,
		_arena_ref.gold,
		_arena_ref.world_tier,
		_arena_ref.score,
	]

	if qm != null:
		_quest_label.text = (
			"MAIN QUEST:\n%s\n%s\n\n"
			+ "SIDE OBJECTIVES:\n"
			+ "• Biome Guardians: %d / %d\n"
			+ "• Mystic Relics: %d / %d\n"
			+ "• Relic Chests: %d / %d\n"
			+ "• Camps Cleared: %d / %d"
		) % [
			qm.current_title,
			qm.current_detail,
			qm.guardians_defeated,
			qm.guardians_total,
			qm.relics_collected,
			qm.relics_total,
			qm.chests_opened,
			qm.chests_total,
			qm.camps_cleared,
			qm.camps_total,
		]
