class_name HeroSelectUI
extends CanvasLayer

signal hero_chosen(hero_id: String)

var _record_label: Label = null
var _cards_grid: GridContainer = null


func _ready() -> void:
	_build_ui()
	refresh()


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.05, 0.08, 0.07, 0.90)
	add_child(bg)

	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox.offset_left = 36
	vbox.offset_right = -36
	vbox.offset_top = 18
	vbox.offset_bottom = -18
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 10)
	add_child(vbox)

	var title := Label.new()
	title.text = GameConfig.GAME_TITLE.to_upper()
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 38)
	title.add_theme_color_override("font_color", Color(0.88, 0.96, 0.80))
	vbox.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "STYLIZED NATURE ACTION RPG  •  6 HEROES  •  5 BIOMES  •  GUARDIANS & FORGE"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 15)
	subtitle.add_theme_color_override("font_color", Color(0.54, 0.88, 0.66))
	vbox.add_child(subtitle)

	_record_label = Label.new()
	_record_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_record_label.add_theme_font_size_override("font_size", 17)
	_record_label.add_theme_color_override("font_color", Color(0.98, 0.86, 0.45))
	vbox.add_child(_record_label)

	var center_box := CenterContainer.new()
	center_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(center_box)

	_cards_grid = GridContainer.new()
	_cards_grid.columns = 3
	_cards_grid.add_theme_constant_override("h_separation", 18)
	_cards_grid.add_theme_constant_override("v_separation", 14)
	center_box.add_child(_cards_grid)


func refresh() -> void:
	_record_label.text = "Best Level: %d   |   Best World Tier: %d   |   Best Score: %d" % [
		SaveManager.best_level,
		SaveManager.best_tier,
		SaveManager.best_score,
	]
	for ch in _cards_grid.get_children():
		ch.queue_free()

	for hero_id in GameConfig.HERO_ORDER:
		var cfg: Dictionary = GameConfig.HEROES[hero_id]
		var unlocked := SaveManager.is_hero_unlocked(hero_id)
		var req_level := int(cfg.get("unlock_level", 0))
		var accent: Color = cfg["accent_color"]

		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(360, 232)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.10, 0.15, 0.13, 0.95) if unlocked else Color(0.09, 0.10, 0.11, 0.85)
		sb.border_color = accent if unlocked else Color(0.32, 0.34, 0.36)
		sb.set_border_width_all(3)
		sb.set_corner_radius_all(12)
		sb.content_margin_left = 14
		sb.content_margin_right = 14
		sb.content_margin_top = 12
		sb.content_margin_bottom = 12
		card.add_theme_stylebox_override("panel", sb)
		_cards_grid.add_child(card)

		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 6)
		card.add_child(cv)

		var header := HBoxContainer.new()
		header.alignment = BoxContainer.ALIGNMENT_CENTER
		header.add_theme_constant_override("separation", 10)
		cv.add_child(header)

		var name_lbl := Label.new()
		name_lbl.text = String(cfg["display_name"])
		name_lbl.add_theme_font_size_override("font_size", 24)
		name_lbl.add_theme_color_override("font_color", accent if unlocked else Color(0.55, 0.58, 0.60))
		header.add_child(name_lbl)

		var role_lbl := Label.new()
		role_lbl.text = "• " + String(cfg["role"])
		role_lbl.add_theme_font_size_override("font_size", 15)
		role_lbl.add_theme_color_override("font_color", Color(0.78, 0.85, 0.80))
		header.add_child(role_lbl)

		var stats_lbl := Label.new()
		stats_lbl.text = "HP: %d   DMG: %d   SPD: %.1f   CRIT: %d%%\nSkill: %s\nUlt: %s — %s" % [
			int(cfg["max_hp"]),
			int(cfg["damage"]),
			float(cfg["move_speed"]),
			int(round(float(cfg["crit_chance"]) * 100.0)),
			String(cfg["skill_name"]),
			String(cfg.get("ult_name", "Ultimate")),
			String(cfg.get("ult_desc", "")),
		]
		stats_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		stats_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		stats_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		stats_lbl.add_theme_font_size_override("font_size", 14)
		stats_lbl.add_theme_color_override("font_color", Color(0.84, 0.88, 0.86))
		cv.add_child(stats_lbl)

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 46)
		btn.add_theme_font_size_override("font_size", 18)
		if unlocked:
			btn.text = "PLAY AS " + String(cfg["display_name"]).to_upper()
			btn.pressed.connect(func():
				AudioManager.play_sfx("click", -4.0, 0.04)
				hero_chosen.emit(hero_id)
			)
		else:
			btn.text = "UNLOCK AT LEVEL %d" % req_level
			btn.disabled = true
		cv.add_child(btn)
