class_name CreateWorldMenu
extends Node

var _bg: MenuBackground3D = null
var _ui_layer: CanvasLayer = null
var _name_input: LineEdit = null
var _seed_input: LineEdit = null
var _cam_btn: Button = null
var _hero_btn: Button = null
var _status_lbl: Label = null
var _fade_curtain: ColorRect = null

var _selected_cam: String = "TPP"
var _selected_hero: String = "Assassin"
var _hero_order: Array[String] = ["Assassin", "Knight", "Ranger", "Barbarian", "Mage", "Rogue", "Rogue_Hooded"]
var _built: bool = false
var _transitioning: bool = false


func _ready() -> void:
	ensure_built()
	var sess := get_node_or_null("/root/GameSession")
	if sess != null and sess.has_method("ensure_initialized"):
		sess.call("ensure_initialized")
		if sess.game_settings != null:
			_selected_cam = sess.game_settings.default_camera_mode
			_selected_hero = sess.game_settings.selected_hero_id
		if sess.world_registry != null:
			var n := (sess.world_registry as WorldRegistry).get_world_count() + 1
			_name_input.text = "Bonefall Realm %d" % n
	_randomize_seed()
	_sync_selectors()
	MenuTheme.fade_in(self, _fade_curtain, 0.30)


func ensure_built() -> void:
	if _built:
		return
	_built = true

	_bg = MenuBackground3D.new()
	_bg.name = "MenuBackground3D"
	add_child(_bg)
	_bg.ensure_built()

	_ui_layer = CanvasLayer.new()
	_ui_layer.layer = 5
	add_child(_ui_layer)

	var backdrop := ColorRect.new()
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.02, 0.04, 0.04, 0.62)
	_ui_layer.add_child(backdrop)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui_layer.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(620, 440)
	panel.add_theme_stylebox_override("panel", MenuTheme.panel_box(Color(0.05, 0.09, 0.09, 0.95), MenuTheme.BORDER_GOLD, 14, 26, 20))
	center.add_child(panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	panel.add_child(v)

	var title := Label.new()
	title.text = "CREATE NEW REALM — BONEFALL GROVE"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 25)
	title.add_theme_color_override("font_color", MenuTheme.TEXT_TITLE)
	v.add_child(title)

	# World Name
	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 12)
	v.add_child(name_row)

	var name_lbl := Label.new()
	name_lbl.custom_minimum_size = Vector2(140, 0)
	name_lbl.text = "World Name:"
	name_lbl.add_theme_font_size_override("font_size", 16)
	name_row.add_child(name_lbl)

	_name_input = LineEdit.new()
	_name_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_input.custom_minimum_size = Vector2(0, 42)
	_name_input.placeholder_text = "Enter your world name..."
	_name_input.text = "Bonefall Realm 1"
	_name_input.add_theme_font_size_override("font_size", 16)
	name_row.add_child(_name_input)

	# World Seed
	var seed_row := HBoxContainer.new()
	seed_row.add_theme_constant_override("separation", 10)
	v.add_child(seed_row)

	var seed_lbl := Label.new()
	seed_lbl.custom_minimum_size = Vector2(140, 0)
	seed_lbl.text = "World Seed:"
	seed_lbl.add_theme_font_size_override("font_size", 16)
	seed_row.add_child(seed_lbl)

	_seed_input = LineEdit.new()
	_seed_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_seed_input.custom_minimum_size = Vector2(0, 42)
	_seed_input.placeholder_text = "Leave blank for random seed"
	_seed_input.add_theme_font_size_override("font_size", 16)
	seed_row.add_child(_seed_input)

	var rand_btn := Button.new()
	rand_btn.custom_minimum_size = Vector2(120, 42)
	rand_btn.text = "RANDOM"
	MenuTheme.style_button(rand_btn, MenuTheme.BG_CARD, MenuTheme.BORDER_SUBTLE, 14, 42)
	rand_btn.pressed.connect(_randomize_seed)
	seed_row.add_child(rand_btn)

	# Perspective & Hero Row
	var opt_row := HBoxContainer.new()
	opt_row.add_theme_constant_override("separation", 12)
	v.add_child(opt_row)

	_cam_btn = Button.new()
	_cam_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cam_btn.text = "Camera: Third Person (TPP)"
	MenuTheme.style_button(_cam_btn, MenuTheme.BG_CARD, MenuTheme.BORDER_SUBTLE, 15, 44)
	_cam_btn.pressed.connect(func():
		_selected_cam = "FPP" if _selected_cam == "TPP" else "TPP"
		_sync_selectors()
	)
	opt_row.add_child(_cam_btn)

	_hero_btn = Button.new()
	_hero_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hero_btn.text = "Adventurer: Hooded Assassin"
	MenuTheme.style_button(_hero_btn, MenuTheme.BG_CARD, MenuTheme.BORDER_SUBTLE, 15, 44)
	_hero_btn.pressed.connect(func():
		var idx := _hero_order.find(_selected_hero)
		_selected_hero = _hero_order[(idx + 1) % _hero_order.size()]
		_sync_selectors()
	)
	opt_row.add_child(_hero_btn)

	_status_lbl = Label.new()
	_status_lbl.text = "Dark Fantasy Open World • 8 Biomes • Persistent Delta Saves"
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_lbl.add_theme_font_size_override("font_size", 13)
	_status_lbl.add_theme_color_override("font_color", MenuTheme.TEXT_MUTED)
	v.add_child(_status_lbl)

	# Footer Actions
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 12)
	v.add_child(foot)

	var cancel_btn := Button.new()
	cancel_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cancel_btn.text = "CANCEL"
	MenuTheme.style_button(cancel_btn, MenuTheme.BG_CARD, MenuTheme.BORDER_SUBTLE, 16, 50)
	cancel_btn.pressed.connect(func(): _go_to("res://scenes/MainMenu.tscn"))
	foot.add_child(cancel_btn)

	var create_btn := Button.new()
	create_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	create_btn.text = "CREATE & PLAY"
	MenuTheme.style_primary_button(create_btn, 18, 50)
	create_btn.pressed.connect(_on_create_and_play)
	foot.add_child(create_btn)

	_fade_curtain = MenuTheme.create_fade_curtain(_ui_layer)


func _randomize_seed() -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	if _seed_input != null:
		_seed_input.text = str(rng.randi_range(100000, 99999999))


func _sync_selectors() -> void:
	if _cam_btn != null:
		_cam_btn.text = "Camera: " + ("First Person (FPP)" if _selected_cam == "FPP" else "Third Person (TPP)")
	if _hero_btn != null:
		var dname := _selected_hero
		var gc := get_node_or_null("/root/GameConfig")
		if gc != null and (gc.HEROES as Dictionary).has(_selected_hero):
			dname = String(((gc.HEROES as Dictionary)[_selected_hero] as Dictionary).get("display_name", _selected_hero))
		_hero_btn.text = "Adventurer: " + dname
	if _bg != null:
		_bg.set_preview_hero(_selected_hero)


func _parse_seed_text(txt: String) -> int:
	var s := txt.strip_edges()
	if s == "":
		return 0
	if s.is_valid_int():
		return int(s)
	return abs(hash(s))


func _on_create_and_play() -> void:
	if _transitioning:
		return
	var sess := get_node_or_null("/root/GameSession")
	if sess == null:
		return
	var wname := _name_input.text.strip_edges()
	if wname == "":
		wname = "Bonefall Realm"
	var wseed := _parse_seed_text(_seed_input.text)
	var entry: Dictionary = sess.call("create_and_select_world", wname, wseed, _selected_hero, _selected_cam) as Dictionary
	if entry.is_empty():
		_status_lbl.text = "Failed to create world file!"
		return
	if sess.game_settings != null:
		sess.game_settings.set_selected_hero_id(_selected_hero)
		sess.game_settings.set_default_camera_mode(_selected_cam)
		sess.game_settings.save_settings()

	_transitioning = true
	var wid: String = String(entry.get("id", ""))
	MenuTheme.fade_out_and_call(self, _fade_curtain, func():
		sess.call("launch_world", wid)
	)


func _go_to(scene_path: String) -> void:
	if _transitioning:
		return
	_transitioning = true
	var sess := get_node_or_null("/root/GameSession")
	MenuTheme.fade_out_and_call(self, _fade_curtain, func():
		if sess != null:
			sess.call("open_scene", scene_path)
		elif is_inside_tree() and get_tree() != null:
			get_tree().change_scene_to_file(scene_path)
	)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var kev := event as InputEventKey
		if kev.pressed and not kev.echo and kev.keycode == KEY_ESCAPE:
			_go_to("res://scenes/MainMenu.tscn")
