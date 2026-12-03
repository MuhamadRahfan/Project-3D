class_name LoadingScreen
extends Node

const TARGET_SCENE := "res://scenes/Main.tscn"

const TIPS: Array[String] = [
	"Tip: Build a Campfire near your shelter to heal and stay safe at night.",
	"Tip: Use the Axe for bonus Wood, the Pickaxe for Stone & Ore, and the Sword for combat.",
	"Tip: Press V (or tap CAM) anytime to smoothly switch between First Person and Third Person.",
	"Tip: Open Control Settings in the Pause Menu to resize, reposition, or tune touch controls.",
	"Tip: Forage wild berries in grasslands and dense forests to restore Food and HP.",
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
	bg.color = Color(0.04, 0.07, 0.07, 1.0)
	_ui_layer.add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui_layer.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(580, 290)
	panel.add_theme_stylebox_override("panel", MenuTheme.panel_box(Color(0.06, 0.11, 0.10, 0.96), MenuTheme.BORDER_GOLD, 16, 28, 24))
	center.add_child(panel)

	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 14)
	panel.add_child(v)

	var title := Label.new()
	title.text = "BONEFALLGROVE"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", MenuTheme.TEXT_TITLE)
	v.add_child(title)

	_world_lbl = Label.new()
	_world_lbl.text = "Loading Survival World..."
	_world_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_world_lbl.add_theme_font_size_override("font_size", 16)
	_world_lbl.add_theme_color_override("font_color", Color(0.84, 0.95, 0.88))
	v.add_child(_world_lbl)

	_progress_bar = ProgressBar.new()
	_progress_bar.custom_minimum_size = Vector2(480, 22)
	_progress_bar.min_value = 0.0
	_progress_bar.max_value = 100.0
	_progress_bar.value = 5.0
	_progress_bar.show_percentage = false
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.32, 0.82, 0.50, 0.98)
	fill.set_corner_radius_all(8)
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.11, 0.16, 0.15, 0.96)
	track.border_color = MenuTheme.BORDER_SUBTLE
	track.set_border_width_all(2)
	track.set_corner_radius_all(8)
	_progress_bar.add_theme_stylebox_override("fill", fill)
	_progress_bar.add_theme_stylebox_override("background", track)
	v.add_child(_progress_bar)

	var prog_row := HBoxContainer.new()
	v.add_child(prog_row)

	_stage_lbl = Label.new()
	_stage_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stage_lbl.text = "Preparing World Systems..."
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
	_tip_lbl.add_theme_color_override("font_color", Color(0.76, 0.86, 0.82))
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	_tip_lbl.text = TIPS[rng.randi_range(0, TIPS.size() - 1)]
	v.add_child(_tip_lbl)

	_fade_curtain = MenuTheme.create_fade_curtain(_ui_layer)


func _populate_world_header() -> void:
	var sess := get_node_or_null("/root/GameSession")
	if sess != null and sess.has_method("get_selected_world"):
		var w: Dictionary = sess.call("get_selected_world") as Dictionary
		if not w.is_empty() and _world_lbl != null:
			_world_lbl.text = "Entering: %s  (Seed %d)" % [
				String(w.get("name", "Survival World")),
				int(w.get("seed", 0))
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
					_stage_lbl.text = "Loading World Scene & Assets..."
			ResourceLoader.THREAD_LOAD_LOADED:
				var res := ResourceLoader.load_threaded_get(TARGET_SCENE)
				if res is PackedScene:
					_loaded_scene = res as PackedScene
				_target_progress = 1.0
				if _stage_lbl != null:
					_stage_lbl.text = "Generating Spawn Terrain & Biomes..."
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
