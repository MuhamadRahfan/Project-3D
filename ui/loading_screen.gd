class_name LoadingScreen
extends Node

const TARGET_SCENE := "res://scenes/Main.tscn"

const TIPS: Array[String] = [
	"Tip: Rest at Waystones across Eternal Ruin to restore HP, Stamina, Flasks, and set your checkpoint.",
	"Tip: Time your Dodge Roll carefully — evasive rolls grant brief invulnerability frames (i-frames).",
	"Tip: Lock-On to dangerous foes so you can strafe and roll directionally around their strikes.",
	"Tip: Heavy Attacks deal staggering damage and consume more Stamina — watch enemy windups.",
	"Tip: Bring Gold and Monster Essence to Blacksmith Garrick at Sanctuary to temper your gear.",
]

var _ui_layer: CanvasLayer = null
var _world_lbl: Label = null
var _stage_lbl: Label = null
var _pct_lbl: Label = null
var _progress_bar: ProgressBar = null
var _tip_lbl: Label = null
var _fade_curtain: ColorRect = null

var _built: bool = false
var _load_requested: bool = false
var _display_progress: float = 0.0
var _target_progress: float = 0.08
var _min_display_timer: float = 0.0
var _finishing: bool = false
var _loaded_scene: PackedScene = null
var _anim_phase: float = 0.0


func _ready() -> void:
	ensure_built()
	_populate_world_header()
	MenuTheme.fade_in(self, _fade_curtain, 0.24)
	_start_threaded_load()


func ensure_built() -> void:
	if _built:
		return
	_built = true

	_ui_layer = CanvasLayer.new()
	_ui_layer.layer = 10
	add_child(_ui_layer)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.02, 0.022, 0.028, 1.0)
	_ui_layer.add_child(bg)

	var bg_tex := MenuTheme.load_ui_texture("res://assets/branding/startup_loading_bg.jpg")
	if bg_tex != null:
		var bg_img := TextureRect.new()
		bg_img.set_anchors_preset(Control.PRESET_FULL_RECT)
		bg_img.texture = bg_tex
		bg_img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg_img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		bg_img.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_ui_layer.add_child(bg_img)

		var veil := ColorRect.new()
		veil.set_anchors_preset(Control.PRESET_FULL_RECT)
		veil.color = Color(0.02, 0.022, 0.03, 0.56)
		veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_ui_layer.add_child(veil)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui_layer.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(580, 340)
	var p_sb := StyleBoxFlat.new()
	p_sb.bg_color = Color(0.04, 0.044, 0.054, 0.88)
	p_sb.border_color = Color(0.68, 0.56, 0.34, 0.90)
	p_sb.set_border_width_all(2)
	p_sb.set_corner_radius_all(8)
	p_sb.content_margin_left = 28
	p_sb.content_margin_right = 28
	p_sb.content_margin_top = 20
	p_sb.content_margin_bottom = 20
	panel.add_theme_stylebox_override("panel", p_sb)
	center.add_child(panel)

	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)

	var logo_tex := MenuTheme.load_ui_texture("res://assets/branding/game_logo.png")
	if logo_tex != null:
		var logo_r := TextureRect.new()
		logo_r.texture = logo_tex
		logo_r.custom_minimum_size = Vector2(124, 124)
		logo_r.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		logo_r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		logo_r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		v.add_child(logo_r)

	var title := Label.new()
	title.text = "ETERNAL RUIN: THE LAST AGE"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(0.90, 0.78, 0.50, 1.0))
	v.add_child(title)

	_world_lbl = Label.new()
	_world_lbl.text = "Entering Eternal Ruin..."
	_world_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_world_lbl.add_theme_font_size_override("font_size", 15)
	_world_lbl.add_theme_color_override("font_color", MenuTheme.TEXT_MAIN)
	v.add_child(_world_lbl)

	_progress_bar = ProgressBar.new()
	_progress_bar.custom_minimum_size = Vector2(480, 14)
	_progress_bar.min_value = 0.0
	_progress_bar.max_value = 100.0
	_progress_bar.value = 5.0
	_progress_bar.show_percentage = false
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.82, 0.66, 0.34, 1.0)
	fill.border_color = Color(0.98, 0.88, 0.58, 0.95)
	fill.border_width_top = 1
	fill.set_corner_radius_all(4)
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.04, 0.045, 0.055, 0.96)
	track.border_color = Color(0.62, 0.50, 0.28, 0.92)
	track.set_border_width_all(1)
	track.set_corner_radius_all(4)
	_progress_bar.add_theme_stylebox_override("fill", fill)
	_progress_bar.add_theme_stylebox_override("background", track)
	v.add_child(_progress_bar)

	var prog_row := HBoxContainer.new()
	v.add_child(prog_row)

	_stage_lbl = Label.new()
	_stage_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stage_lbl.text = "Awakening Eternal Ruin Sanctuary..."
	_stage_lbl.add_theme_font_size_override("font_size", 14)
	_stage_lbl.add_theme_color_override("font_color", MenuTheme.TEXT_MUTED)
	prog_row.add_child(_stage_lbl)

	_pct_lbl = Label.new()
	_pct_lbl.text = "5%"
	_pct_lbl.add_theme_font_size_override("font_size", 15)
	_pct_lbl.add_theme_color_override("font_color", MenuTheme.TEXT_TITLE)
	prog_row.add_child(_pct_lbl)

	_tip_lbl = Label.new()
	_tip_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tip_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip_lbl.add_theme_font_size_override("font_size", 13)
	_tip_lbl.add_theme_color_override("font_color", MenuTheme.TEXT_MUTED)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	_tip_lbl.text = TIPS[rng.randi_range(0, TIPS.size() - 1)]
	v.add_child(_tip_lbl)

	_fade_curtain = MenuTheme.create_fade_curtain(_ui_layer)


func _populate_world_header() -> void:
	var sess := get_node_or_null("/root/GameSession")
	if sess != null and sess.has_method("get_continue_summary"):
		var s: Dictionary = sess.call("get_continue_summary") as Dictionary
		if bool(s.get("exists", false)) and _world_lbl != null:
			_world_lbl.text = "Eternal Ruin  •  %s  •  Waystone: %s" % [
				String(s.get("chapter", "Prologue")),
				String(s.get("waystone_name", "Sanctuary Hearth"))
			]


func _start_threaded_load() -> void:
	if _load_requested:
		return
	_load_requested = true
	var err := ResourceLoader.load_threaded_request(TARGET_SCENE)
	if err != OK:
		_loaded_scene = load(TARGET_SCENE) as PackedScene
		_target_progress = 1.0


func _process(delta: float) -> void:
	_anim_phase += delta * 2.5
	_min_display_timer += delta

	if not _finishing and _load_requested and _loaded_scene == null:
		var prog: Array = []
		var status := ResourceLoader.load_threaded_get_status(TARGET_SCENE, prog)
		match status:
			ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				var p := float(prog[0]) if not prog.is_empty() else 0.35
				_target_progress = clampf(0.15 + p * 0.72, 0.15, 0.88)
				if _stage_lbl != null:
					_stage_lbl.text = "Loading Dark Fantasy Realm..."
			ResourceLoader.THREAD_LOAD_LOADED:
				var res := ResourceLoader.load_threaded_get(TARGET_SCENE)
				if res is PackedScene:
					_loaded_scene = res as PackedScene
				_target_progress = 1.0
				if _stage_lbl != null:
					_stage_lbl.text = "Preparing Sanctuary & Waystones..."
			_:
				_loaded_scene = load(TARGET_SCENE) as PackedScene
				_target_progress = 1.0

	_display_progress = lerpf(_display_progress, _target_progress, minf(1.0, delta * 7.5))
	if absf(_target_progress - _display_progress) < 0.01:
		_display_progress = _target_progress

	if _progress_bar != null:
		_progress_bar.value = _display_progress * 100.0
	if _pct_lbl != null:
		_pct_lbl.text = "%d%%" % roundi(_display_progress * 100.0)

	if not _finishing and _loaded_scene != null and _display_progress >= 0.96 and _min_display_timer >= 0.45:
		_finishing = true
		if _stage_lbl != null:
			_stage_lbl.text = "Entering World..."
		MenuTheme.fade_out_and_call(self, _fade_curtain, func():
			if is_inside_tree() and get_tree() != null:
				if _loaded_scene != null:
					get_tree().change_scene_to_packed(_loaded_scene)
				else:
					get_tree().change_scene_to_file(TARGET_SCENE)
		, 0.25)
