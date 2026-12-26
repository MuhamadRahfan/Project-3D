class_name StartupLoadingOverlay
extends CanvasLayer

signal loading_finished

const STARTUP_BG_PATH := "res://assets/branding/startup_loading_bg.jpg"
const GAME_LOGO_PATH := "res://assets/branding/game_logo.png"

const PRELOAD_QUEUE: Array[Dictionary] = [
	{"path": "res://scenes/environment/WorldEnvironmentRig.tscn", "stage": "Loading world environment..."},
	{"path": "res://assets/characters/ubc/Superhero_Male_FullBody.gltf", "stage": "Loading hero model..."},
	{"path": "res://assets/anim_generated/UBC_Male.res", "stage": "Loading combat animations..."},
	{"path": "res://assets/weapons/sword_A.gltf", "stage": "Loading armory assets..."},
	{"path": "res://shaders/stylized_terrain.gdshader", "stage": "Loading terrain shaders..."},
	{"path": "res://shaders/stylized_water.gdshader", "stage": "Loading water shaders..."},
	{"path": "res://shaders/foliage_wind.gdshader", "stage": "Loading foliage shaders..."},
	{"path": "res://scenes/world/OpenWorld.tscn", "stage": "Preparing Eternal Ruin realm..."},
]

var _root: Control = null
var _progress_bar: ProgressBar = null
var _status_lbl: Label = null
var _pct_lbl: Label = null
var _built: bool = false

var _active_paths: Array[String] = []
var _active_stages: Array[String] = []
var _item_done: Array[bool] = []
var _loaded_refs: Array[Resource] = []
var _real_progress: float = 0.0
var _display_progress: float = 0.0
var _elapsed: float = 0.0
var _finishing: bool = false


func _ready() -> void:
	layer = 18
	process_mode = Node.PROCESS_MODE_ALWAYS
	ensure_built()
	start_loading()


func ensure_built() -> void:
	if _built:
		return
	_built = true

	_root = Control.new()
	_root.name = "StartupLoadingRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)

	# Deep obsidian fallback backdrop
	var base_bg := ColorRect.new()
	base_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	base_bg.color = Color(0.02, 0.022, 0.028, 1.0)
	base_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(base_bg)

	# Realistic medieval dark-fantasy landscape artwork
	var bg_tex := MenuTheme.load_ui_texture(STARTUP_BG_PATH)
	if bg_tex != null:
		var bg_rect := TextureRect.new()
		bg_rect.name = "StartupBackdrop"
		bg_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		bg_rect.texture = bg_tex
		bg_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		bg_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_root.add_child(bg_rect)

	# Subtle dark cinematic vignette for crisp gold typography and bar readability
	var dim_veil := ColorRect.new()
	dim_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim_veil.color = Color(0.02, 0.022, 0.03, 0.44)
	dim_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(dim_veil)

	var bottom_scrim := ColorRect.new()
	bottom_scrim.anchor_left = 0.0
	bottom_scrim.anchor_right = 1.0
	bottom_scrim.anchor_top = 0.66
	bottom_scrim.anchor_bottom = 1.0
	bottom_scrim.color = Color(0.015, 0.017, 0.024, 0.72)
	bottom_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(bottom_scrim)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 42)
	margin.add_theme_constant_override("margin_right", 42)
	margin.add_theme_constant_override("margin_top", 28)
	margin.add_theme_constant_override("margin_bottom", 34)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(margin)

	var layout := VBoxContainer.new()
	layout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.alignment = BoxContainer.ALIGNMENT_CENTER
	layout.add_theme_constant_override("separation", 10)
	layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(layout)

	var top_spacer := Control.new()
	top_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	top_spacer.size_flags_stretch_ratio = 0.55
	top_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout.add_child(top_spacer)

	# Existing ETERNAL RUIN logo + subtitle
	var logo_tex := MenuTheme.load_ui_texture(GAME_LOGO_PATH)
	if logo_tex != null:
		var logo_rect := TextureRect.new()
		logo_rect.name = "StartupLogo"
		logo_rect.texture = logo_tex
		logo_rect.custom_minimum_size = Vector2(220, 220)
		logo_rect.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		logo_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		logo_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		logo_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layout.add_child(logo_rect)

	var title_lbl := Label.new()
	title_lbl.text = "ETERNAL RUIN: THE LAST AGE"
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.add_theme_font_size_override("font_size", 22)
	title_lbl.add_theme_color_override("font_color", Color(0.90, 0.78, 0.50, 1.0))
	title_lbl.add_theme_color_override("font_outline_color", Color(0.01, 0.01, 0.02, 0.96))
	title_lbl.add_theme_constant_override("outline_size", 5)
	title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout.add_child(title_lbl)

	var mid_spacer := Control.new()
	mid_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid_spacer.size_flags_stretch_ratio = 1.0
	mid_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout.add_child(mid_spacer)

	# Bottom centered gold loading bar dock
	var bar_holder := VBoxContainer.new()
	bar_holder.custom_minimum_size = Vector2(520, 0)
	bar_holder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	bar_holder.add_theme_constant_override("separation", 7)
	bar_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout.add_child(bar_holder)

	var txt_row := HBoxContainer.new()
	txt_row.add_theme_constant_override("separation", 10)
	txt_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_holder.add_child(txt_row)

	_status_lbl = Label.new()
	_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_lbl.text = "Loading..."
	_status_lbl.add_theme_font_size_override("font_size", 14)
	_status_lbl.add_theme_color_override("font_color", Color(0.86, 0.80, 0.68, 0.96))
	_status_lbl.add_theme_color_override("font_outline_color", Color(0.01, 0.01, 0.02, 0.92))
	_status_lbl.add_theme_constant_override("outline_size", 3)
	_status_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	txt_row.add_child(_status_lbl)

	_pct_lbl = Label.new()
	_pct_lbl.text = "0%"
	_pct_lbl.add_theme_font_size_override("font_size", 14)
	_pct_lbl.add_theme_color_override("font_color", Color(0.92, 0.78, 0.46, 1.0))
	_pct_lbl.add_theme_color_override("font_outline_color", Color(0.01, 0.01, 0.02, 0.92))
	_pct_lbl.add_theme_constant_override("outline_size", 3)
	_pct_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	txt_row.add_child(_pct_lbl)

	_progress_bar = ProgressBar.new()
	_progress_bar.name = "StartupProgressBar"
	_progress_bar.custom_minimum_size = Vector2(520, 12)
	_progress_bar.min_value = 0.0
	_progress_bar.max_value = 100.0
	_progress_bar.value = 0.0
	_progress_bar.show_percentage = false
	_progress_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.82, 0.66, 0.34, 1.0)
	fill.border_color = Color(0.98, 0.88, 0.58, 0.95)
	fill.border_width_top = 1
	fill.set_corner_radius_all(4)

	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.04, 0.045, 0.055, 0.94)
	track.border_color = Color(0.62, 0.50, 0.28, 0.92)
	track.set_border_width_all(1)
	track.set_corner_radius_all(4)

	_progress_bar.add_theme_stylebox_override("fill", fill)
	_progress_bar.add_theme_stylebox_override("background", track)
	bar_holder.add_child(_progress_bar)


func start_loading() -> void:
	ensure_built()
	_active_paths.clear()
	_active_stages.clear()
	_item_done.clear()
	_loaded_refs.clear()
	_real_progress = 0.0
	_display_progress = 0.0
	_elapsed = 0.0
	_finishing = false

	for entry in PRELOAD_QUEUE:
		var path := String(entry["path"])
		if not ResourceLoader.exists(path):
			continue
		var err := ResourceLoader.load_threaded_request(path)
		if err == OK:
			_active_paths.append(path)
			_active_stages.append(String(entry["stage"]))
			_item_done.append(false)

	if _active_paths.is_empty():
		_real_progress = 1.0
		_display_progress = 1.0
		_finish_loading()


func get_real_progress() -> float:
	return _real_progress


func is_finishing() -> bool:
	return _finishing


func _process(delta: float) -> void:
	if _finishing:
		return
	_elapsed += delta

	var total := _active_paths.size()
	if total == 0:
		_real_progress = 1.0
	else:
		var sum_p := 0.0
		var all_done := true
		var cur_stage := "Loading..."
		for i in total:
			if _item_done[i]:
				sum_p += 1.0
				continue
			var path := _active_paths[i]
			var prog: Array = []
			var st := ResourceLoader.load_threaded_get_status(path, prog)
			match st:
				ResourceLoader.THREAD_LOAD_LOADED:
					var res := ResourceLoader.load_threaded_get(path)
					if res != null:
						_loaded_refs.append(res)
					_item_done[i] = true
					sum_p += 1.0
				ResourceLoader.THREAD_LOAD_IN_PROGRESS:
					all_done = false
					var p_val := float(prog[0]) if not prog.is_empty() else 0.0
					sum_p += clampf(p_val, 0.0, 0.99)
					if cur_stage == "Loading...":
						cur_stage = _active_stages[i]
				_:
					# Failed or invalid resource — mark done so startup never stalls
					_item_done[i] = true
					sum_p += 1.0
		_real_progress = clampf(sum_p / float(total), 0.0, 1.0)
		if _status_lbl != null:
			_status_lbl.text = "Loading complete..." if all_done else ("Loading  •  " + cur_stage)

	_display_progress = lerpf(_display_progress, _real_progress, minf(1.0, delta * 12.0))
	if absf(_real_progress - _display_progress) < 0.008:
		_display_progress = _real_progress

	if _progress_bar != null:
		_progress_bar.value = _display_progress * 100.0
	if _pct_lbl != null:
		_pct_lbl.text = "%d%%" % roundi(_display_progress * 100.0)

	# Transition immediately once real resource loading hits 100% (no artificial stall)
	if _real_progress >= 0.999 and _display_progress >= 0.985:
		_finish_loading()


func _finish_loading() -> void:
	if _finishing:
		return
	_finishing = true
	if _progress_bar != null:
		_progress_bar.value = 100.0
	if _pct_lbl != null:
		_pct_lbl.text = "100%"
	if _status_lbl != null:
		_status_lbl.text = "Entering Eternal Ruin..."

	var sess := get_node_or_null("/root/GameSession") if is_inside_tree() else null
	if sess != null:
		sess.set("startup_loading_completed", true)

	# Release temporary preload references so RAM stays lean on Android 6 GB
	_loaded_refs.clear()
	loading_finished.emit()

	if is_inside_tree() and _root != null and DisplayServer.get_name() != "headless":
		var tw := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_property(_root, "modulate:a", 0.0, 0.32).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.tween_callback(queue_free)
	else:
		queue_free()
