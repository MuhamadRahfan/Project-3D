class_name GameHUD
extends CanvasLayer

signal dodge_pressed
signal skill_pressed
signal ult_pressed
signal swap_weapon_pressed
signal interact_pressed
signal world_map_pressed

var joystick: TouchJoystick = null
var minimap: MinimapUI = null

var _level_label: Label = null
var _hp_bar: ProgressBar = null
var _hp_label: Label = null
var _xp_bar: ProgressBar = null
var _weapon_label: Label = null
var _swap_btn: Button = null
var _biome_label: Label = null

var _quest_title_label: Label = null
var _quest_detail_label: Label = null
var _gold_label: Label = null
var _score_label: Label = null
var _tier_label: Label = null
var _boss_box: VBoxContainer = null
var _boss_bar: ProgressBar = null

var _banner_label: Label = null
var _banner_sub_label: Label = null
var _banner_timer: float = 0.0

var _dodge_btn: Button = null
var _skill_btn: Button = null
var _ult_btn: Button = null
var _ult_ready_style: StyleBoxFlat = null
var _ult_charge_style: StyleBoxFlat = null
var _interact_btn: Button = null
var _mute_btn: Button = null

var _skill_title: String = "SKILL"
var _ult_title: String = "ULT"
var _biome_name_cache: String = "Sunlit Sanctuary"
var _time_phase_cache: String = "Day"
var _player_ref: Player = null


func _ready() -> void:
	_build_ui()


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# Top-left RPG Hero Panel (Level, HP, XP, Dual-Weapon Swap, Biome & Time)
	var tl_panel := PanelContainer.new()
	tl_panel.position = Vector2(18, 14)
	tl_panel.custom_minimum_size = Vector2(332, 134)
	tl_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.07, 0.10, 0.09, 0.80), Color(0.32, 0.50, 0.38, 0.85)))
	root.add_child(tl_panel)

	var tl_box := VBoxContainer.new()
	tl_box.add_theme_constant_override("separation", 5)
	tl_panel.add_child(tl_box)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 12)
	tl_box.add_child(top_row)

	_level_label = Label.new()
	_level_label.add_theme_font_size_override("font_size", 20)
	_level_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.38))
	_level_label.text = "LV 1"
	top_row.add_child(_level_label)

	_hp_label = Label.new()
	_hp_label.add_theme_font_size_override("font_size", 18)
	_hp_label.text = "HP: 165 / 165"
	top_row.add_child(_hp_label)

	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = Color(0.14, 0.15, 0.17, 0.92)
	bar_bg.set_corner_radius_all(4)

	_hp_bar = ProgressBar.new()
	_hp_bar.custom_minimum_size = Vector2(302, 18)
	_hp_bar.show_percentage = false
	var hp_fill := StyleBoxFlat.new()
	hp_fill.bg_color = Color(0.24, 0.82, 0.40)
	hp_fill.set_corner_radius_all(4)
	_hp_bar.add_theme_stylebox_override("fill", hp_fill)
	_hp_bar.add_theme_stylebox_override("background", bar_bg)
	tl_box.add_child(_hp_bar)

	_xp_bar = ProgressBar.new()
	_xp_bar.custom_minimum_size = Vector2(302, 10)
	_xp_bar.show_percentage = false
	var xp_fill := StyleBoxFlat.new()
	xp_fill.bg_color = Color(0.32, 0.78, 1.0)
	xp_fill.set_corner_radius_all(3)
	_xp_bar.add_theme_stylebox_override("fill", xp_fill)
	_xp_bar.add_theme_stylebox_override("background", bar_bg)
	tl_box.add_child(_xp_bar)

	var w_row := HBoxContainer.new()
	w_row.add_theme_constant_override("separation", 8)
	tl_box.add_child(w_row)

	_weapon_label = Label.new()
	_weapon_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_weapon_label.add_theme_font_size_override("font_size", 14)
	_weapon_label.add_theme_color_override("font_color", Color(0.86, 0.93, 0.74))
	_weapon_label.text = "Iron Sword"
	w_row.add_child(_weapon_label)

	_swap_btn = Button.new()
	_swap_btn.custom_minimum_size = Vector2(118, 28)
	_swap_btn.text = "SWAP"
	_swap_btn.add_theme_font_size_override("font_size", 13)
	_swap_btn.add_theme_stylebox_override("normal", _make_pill_btn_style(Color(0.22, 0.40, 0.48, 0.92)))
	_swap_btn.visible = false
	_swap_btn.pressed.connect(func(): swap_weapon_pressed.emit())
	w_row.add_child(_swap_btn)

	_biome_label = Label.new()
	_biome_label.add_theme_font_size_override("font_size", 14)
	_biome_label.add_theme_color_override("font_color", Color(0.62, 0.90, 0.78))
	_biome_label.text = "Sunlit Sanctuary  •  Day"
	tl_box.add_child(_biome_label)

	# Top-center Quest Tracker + Boss HP Bar
	var tc_box := VBoxContainer.new()
	tc_box.anchor_left = 0.5
	tc_box.anchor_right = 0.5
	tc_box.offset_left = -225
	tc_box.offset_right = 225
	tc_box.offset_top = 14
	tc_box.alignment = BoxContainer.ALIGNMENT_CENTER
	tc_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tc_box.add_theme_constant_override("separation", 6)
	root.add_child(tc_box)

	var quest_panel := PanelContainer.new()
	quest_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.07, 0.10, 0.09, 0.80), Color(0.62, 0.54, 0.28, 0.85)))
	tc_box.add_child(quest_panel)

	var q_vbox := VBoxContainer.new()
	q_vbox.add_theme_constant_override("separation", 2)
	quest_panel.add_child(q_vbox)

	_quest_title_label = Label.new()
	_quest_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_quest_title_label.add_theme_font_size_override("font_size", 18)
	_quest_title_label.add_theme_color_override("font_color", Color(1.0, 0.90, 0.48))
	_quest_title_label.text = "QUEST: Cleanse Nature Shrines (0/3)"
	q_vbox.add_child(_quest_title_label)

	_quest_detail_label = Label.new()
	_quest_detail_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_quest_detail_label.add_theme_font_size_override("font_size", 14)
	_quest_detail_label.add_theme_color_override("font_color", Color(0.84, 0.90, 0.86))
	_quest_detail_label.text = "Follow the golden arrow along the stone trails"
	q_vbox.add_child(_quest_detail_label)

	_boss_box = VBoxContainer.new()
	_boss_box.visible = false
	tc_box.add_child(_boss_box)

	var boss_lbl := Label.new()
	boss_lbl.text = "NECROMANCER LORD"
	boss_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_lbl.add_theme_font_size_override("font_size", 16)
	boss_lbl.add_theme_color_override("font_color", Color(1.0, 0.36, 0.36))
	_boss_box.add_child(boss_lbl)

	_boss_bar = ProgressBar.new()
	_boss_bar.custom_minimum_size = Vector2(390, 18)
	_boss_bar.show_percentage = false
	var bfill := StyleBoxFlat.new()
	bfill.bg_color = Color(0.88, 0.20, 0.28)
	bfill.set_corner_radius_all(4)
	_boss_bar.add_theme_stylebox_override("fill", bfill)
	_boss_bar.add_theme_stylebox_override("background", bar_bg)
	_boss_box.add_child(_boss_bar)

	# Top-right Minimap + Gold/Score + Map/Pause + Audio toggle
	var tr_vbox := VBoxContainer.new()
	tr_vbox.anchor_left = 1.0
	tr_vbox.anchor_right = 1.0
	tr_vbox.offset_left = -178
	tr_vbox.offset_right = -16
	tr_vbox.offset_top = 12
	tr_vbox.alignment = BoxContainer.ALIGNMENT_BEGIN
	tr_vbox.add_theme_constant_override("separation", 5)
	tr_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(tr_vbox)

	minimap = MinimapUI.new()
	minimap.custom_minimum_size = Vector2(152, 152)
	tr_vbox.add_child(minimap)

	var info_panel := PanelContainer.new()
	info_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.07, 0.10, 0.09, 0.80), Color(0.32, 0.46, 0.38, 0.78)))
	tr_vbox.add_child(info_panel)

	var info_v := VBoxContainer.new()
	info_v.add_theme_constant_override("separation", 1)
	info_panel.add_child(info_v)

	_gold_label = Label.new()
	_gold_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_gold_label.add_theme_font_size_override("font_size", 16)
	_gold_label.add_theme_color_override("font_color", Color(1.0, 0.84, 0.26))
	_gold_label.text = "Gold: 40 G"
	info_v.add_child(_gold_label)

	_score_label = Label.new()
	_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_score_label.add_theme_font_size_override("font_size", 14)
	_score_label.add_theme_color_override("font_color", Color(0.86, 0.92, 0.84))
	_score_label.text = "Score: 0"
	info_v.add_child(_score_label)

	_tier_label = Label.new()
	_tier_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tier_label.add_theme_font_size_override("font_size", 12)
	_tier_label.add_theme_color_override("font_color", Color(0.62, 0.88, 0.80))
	_tier_label.text = "World Tier 1"
	info_v.add_child(_tier_label)

	var map_btn := Button.new()
	map_btn.custom_minimum_size = Vector2(152, 36)
	map_btn.text = "MAP / PAUSE"
	map_btn.add_theme_font_size_override("font_size", 15)
	map_btn.pressed.connect(func(): world_map_pressed.emit())
	tr_vbox.add_child(map_btn)

	_mute_btn = Button.new()
	_mute_btn.custom_minimum_size = Vector2(152, 32)
	_mute_btn.text = "AUDIO: ON"
	_mute_btn.add_theme_font_size_override("font_size", 14)
	_mute_btn.pressed.connect(_on_mute_pressed)
	tr_vbox.add_child(_mute_btn)

	# Center transient banner
	var banner_box := VBoxContainer.new()
	banner_box.anchor_left = 0.5
	banner_box.anchor_right = 0.5
	banner_box.anchor_top = 0.22
	banner_box.offset_left = -380
	banner_box.offset_right = 380
	banner_box.alignment = BoxContainer.ALIGNMENT_CENTER
	banner_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(banner_box)

	_banner_label = Label.new()
	_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_label.add_theme_font_size_override("font_size", 30)
	_banner_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.50))
	_banner_label.visible = false
	banner_box.add_child(_banner_label)

	_banner_sub_label = Label.new()
	_banner_sub_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_sub_label.add_theme_font_size_override("font_size", 17)
	_banner_sub_label.add_theme_color_override("font_color", Color(0.82, 0.94, 0.86))
	_banner_sub_label.visible = false
	banner_box.add_child(_banner_sub_label)

	# Bottom-left virtual joystick
	joystick = TouchJoystick.new()
	joystick.anchor_top = 1.0
	joystick.anchor_bottom = 1.0
	joystick.offset_left = 20
	joystick.offset_top = -280
	joystick.offset_right = 280
	joystick.offset_bottom = -20
	root.add_child(joystick)

	# Bottom-right Action Cluster (INTERACT above DODGE + SKILL + ULTIMATE)
	var br_vbox := VBoxContainer.new()
	br_vbox.anchor_left = 1.0
	br_vbox.anchor_right = 1.0
	br_vbox.anchor_top = 1.0
	br_vbox.anchor_bottom = 1.0
	br_vbox.offset_left = -430
	br_vbox.offset_right = -20
	br_vbox.offset_top = -236
	br_vbox.offset_bottom = -18
	br_vbox.alignment = BoxContainer.ALIGNMENT_END
	br_vbox.add_theme_constant_override("separation", 12)
	br_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(br_vbox)

	var interact_row := HBoxContainer.new()
	interact_row.alignment = BoxContainer.ALIGNMENT_END
	interact_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	br_vbox.add_child(interact_row)

	_interact_btn = Button.new()
	_interact_btn.custom_minimum_size = Vector2(224, 58)
	_interact_btn.text = "CLEANSE SHRINE"
	_interact_btn.add_theme_font_size_override("font_size", 19)
	_interact_btn.add_theme_stylebox_override("normal", _make_pill_btn_style(Color(0.84, 0.62, 0.14, 0.94)))
	_interact_btn.add_theme_stylebox_override("pressed", _make_pill_btn_style(Color(0.98, 0.78, 0.24, 0.98)))
	_interact_btn.visible = false
	_interact_btn.pressed.connect(func(): interact_pressed.emit())
	interact_row.add_child(_interact_btn)

	var br_box := HBoxContainer.new()
	br_box.add_theme_constant_override("separation", 14)
	br_box.alignment = BoxContainer.ALIGNMENT_END
	br_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	br_vbox.add_child(br_box)

	_dodge_btn = Button.new()
	_dodge_btn.custom_minimum_size = Vector2(106, 106)
	_dodge_btn.text = "DODGE"
	_dodge_btn.add_theme_font_size_override("font_size", 19)
	_dodge_btn.add_theme_stylebox_override("normal", _make_circle_btn_style(Color(0.20, 0.36, 0.46, 0.88)))
	_dodge_btn.add_theme_stylebox_override("pressed", _make_circle_btn_style(Color(0.32, 0.52, 0.66, 0.96)))
	_dodge_btn.pressed.connect(func(): dodge_pressed.emit())
	br_box.add_child(_dodge_btn)

	_skill_btn = Button.new()
	_skill_btn.custom_minimum_size = Vector2(118, 118)
	_skill_btn.text = "SKILL"
	_skill_btn.add_theme_font_size_override("font_size", 17)
	_skill_btn.add_theme_stylebox_override("normal", _make_circle_btn_style(Color(0.48, 0.24, 0.54, 0.90)))
	_skill_btn.add_theme_stylebox_override("pressed", _make_circle_btn_style(Color(0.68, 0.36, 0.74, 0.98)))
	_skill_btn.pressed.connect(func(): skill_pressed.emit())
	br_box.add_child(_skill_btn)

	_ult_charge_style = _make_circle_btn_style(Color(0.24, 0.22, 0.16, 0.82))
	_ult_ready_style = _make_circle_btn_style(Color(0.88, 0.58, 0.10, 0.96))
	_ult_ready_style.border_color = Color(1.0, 0.96, 0.58, 0.98)

	_ult_btn = Button.new()
	_ult_btn.custom_minimum_size = Vector2(124, 124)
	_ult_btn.text = "ULT\n35%"
	_ult_btn.add_theme_font_size_override("font_size", 16)
	_ult_btn.add_theme_stylebox_override("normal", _ult_charge_style)
	_ult_btn.add_theme_stylebox_override("pressed", _ult_ready_style)
	_ult_btn.pressed.connect(func(): ult_pressed.emit())
	br_box.add_child(_ult_btn)


func bind_arena(arena: Node) -> void:
	if minimap != null:
		minimap.bind_arena(arena)


func bind_player(p: Player, hero_id: String, tier: int = 1) -> void:
	_player_ref = p
	var cfg: Dictionary = GameConfig.HEROES.get(hero_id, {})
	_skill_title = String(cfg.get("skill_name", "SKILL"))
	_ult_title = String(cfg.get("ult_name", "ULT"))
	_skill_btn.text = _skill_title
	_tier_label.text = "World Tier %d" % tier


func set_hp(cur: float, max_v: float) -> void:
	_hp_bar.max_value = maxf(1.0, max_v)
	_hp_bar.value = cur
	_hp_label.text = "HP: %d / %d" % [ceili(cur), ceili(max_v)]


func set_xp(cur: int, needed: int, cur_level: int) -> void:
	_xp_bar.max_value = maxf(1.0, float(needed))
	_xp_bar.value = float(cur)
	_level_label.text = "LV %d" % cur_level


func set_loadout(active_name: String, active_col: Color, backup_name: String, has_backup: bool) -> void:
	_weapon_label.text = active_name
	_weapon_label.add_theme_color_override("font_color", active_col)
	_swap_btn.visible = has_backup
	if has_backup:
		_swap_btn.text = "SWAP: " + backup_name.left(10)


func set_ult(charge: float, max_charge: float) -> void:
	var pct := int(floor((charge / maxf(max_charge, 1.0)) * 100.0))
	var ready := pct >= 100
	_ult_btn.disabled = not ready
	if ready:
		_ult_btn.text = _ult_title.to_upper() + "!"
		_ult_btn.add_theme_stylebox_override("normal", _ult_ready_style)
	else:
		_ult_btn.text = "ULT\n%d%%" % pct
		_ult_btn.add_theme_stylebox_override("normal", _ult_charge_style)


func set_biome(biome_name: String, subtitle: String) -> void:
	_biome_name_cache = biome_name
	_refresh_biome_label()
	show_banner(biome_name.to_upper(), subtitle)


func set_time_of_day(phase_name: String) -> void:
	_time_phase_cache = phase_name
	_refresh_biome_label()


func _refresh_biome_label() -> void:
	_biome_label.text = "%s  •  %s" % [_biome_name_cache, _time_phase_cache]


func set_quest(title: String, detail: String, _target_pos: Vector3, _has_target: bool) -> void:
	_quest_title_label.text = title
	_quest_detail_label.text = detail


func set_interact_prompt(is_visible: bool, label: String) -> void:
	_interact_btn.visible = is_visible
	if is_visible:
		_interact_btn.text = label


func set_gold(g: int) -> void:
	_gold_label.text = "Gold: %d G" % g


func set_score(s: int) -> void:
	_score_label.text = "Score: %d" % s


func set_world_tier(tier: int) -> void:
	_tier_label.text = "World Tier %d" % tier


func set_boss_hp(cur: float, max_v: float, active: bool) -> void:
	_boss_box.visible = active
	if active:
		_boss_bar.max_value = maxf(1.0, max_v)
		_boss_bar.value = cur


func show_banner(msg: String, sub: String = "") -> void:
	_banner_label.text = msg
	_banner_label.visible = true
	_banner_sub_label.text = sub
	_banner_sub_label.visible = (sub != "")
	_banner_timer = 2.6


func _process(delta: float) -> void:
	if _banner_timer > 0.0:
		_banner_timer -= delta
		if _banner_timer <= 0.0:
			_banner_label.visible = false
			_banner_sub_label.visible = false

	if _player_ref != null:
		var d_ratio := _player_ref.get_dodge_cooldown_ratio()
		_dodge_btn.disabled = d_ratio > 0.0
		_dodge_btn.text = "DODGE" if d_ratio <= 0.0 else "%.1fs" % (_player_ref.dodge_cd * d_ratio)

		var s_ratio := _player_ref.get_skill_cooldown_ratio()
		_skill_btn.disabled = s_ratio > 0.0
		_skill_btn.text = _skill_title if s_ratio <= 0.0 else "%.1fs" % (_player_ref.skill_cd * s_ratio)


func _on_mute_pressed() -> void:
	AudioManager.set_muted(not AudioManager.muted)
	_mute_btn.text = "AUDIO: OFF" if AudioManager.muted else "AUDIO: ON"


func _make_panel_style(bg_col: Color, border_col: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.border_color = border_col
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb


func _make_circle_btn_style(col: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.border_color = Color(0.9, 0.95, 0.92, 0.65)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(64)
	return sb


func _make_pill_btn_style(col: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.border_color = Color(1.0, 0.96, 0.72, 0.90)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(18)
	return sb
