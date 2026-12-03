extends Node

var _world: WorldManager = null
var _hud: SurvivalHUD = null
var _respawn_layer: CanvasLayer = null


func _ready() -> void:
	var world_sc := load("res://scenes/world/OpenWorld.tscn") as PackedScene
	_world = world_sc.instantiate() as WorldManager if world_sc != null else WorldManager.new()
	_world.name = "OpenWorld"
	add_child(_world)

	_hud = SurvivalHUD.new()
	_hud.name = "SurvivalHUD"
	_hud.layer = 2
	add_child(_hud)

	_build_respawn_ui()
	_connect_signals()

	_world.load_or_start_world(20261203)
	_hud.bind_world(_world)
	AudioManager.set_bgm_volume(-14.0)

	# Capture mouse automatically on desktop PC platforms
	if not (OS.has_feature("android") or OS.has_feature("ios") or OS.has_feature("mobile")) and DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func _connect_signals() -> void:
	var p := _world.player
	var cam := p.camera_manager

	_hud.attack_pressed.connect(p.trigger_manual_attack)
	_hud.interact_pressed.connect(p.trigger_interact)
	_hud.jump_pressed.connect(p.trigger_jump)
	_hud.camera_toggle_pressed.connect(func():
		var m := cam.toggle_camera_mode()
		_hud.show_toast("Camera: " + m)
	)
	_hud.swap_weapon_pressed.connect(p.swap_weapon)
	_hud.hotbar_slot_selected.connect(func(idx: int): p.select_hotbar_slot(idx, true))
	_hud.hotbar_item_assigned.connect(p.assign_item_to_hotbar)
	_hud.eat_pressed.connect(p.eat_berry)
	_hud.build_campfire_pressed.connect(func(): p.try_build_structure("campfire"))
	_hud.build_shelter_pressed.connect(func(): p.try_build_structure("shelter"))

	_hud.save_requested.connect(func(): _world.save_current_world())
	_hud.load_requested.connect(func():
		_world.load_or_start_world(20261203)
		_hud.bind_world(_world)
	)
	_hud.new_seed_requested.connect(func(new_seed: int):
		_world.start_new_world(new_seed)
		_hud.bind_world(_world)
		_hud.show_toast("New World Seed: %d" % new_seed)
	)
	_hud.preset_selected.connect(func(pname: String):
		_world.performance_manager.apply_preset_by_name(pname)
		_hud.show_toast("Graphics Preset: " + pname)
	)
	_hud.weather_cycle_requested.connect(func():
		var wn := _world.environment_manager.weather_manager.cycle_weather()
		_hud.show_toast("Weather: " + wn)
	)

	p.stats_changed.connect(_hud.set_stats)
	p.inventory_changed.connect(_hud.set_inventory)
	p.resource_gained.connect(_hud.show_pickup_notice)
	p.loadout_changed.connect(_hud.set_loadout)
	p.hotbar_changed.connect(_hud.set_hotbar_state)
	p.action_message.connect(_hud.show_toast)
	p.hit_confirmed.connect(_hud.flash_hitmarker)
	p.damaged_flash.connect(_hud.flash_damage)
	p.player_died.connect(_on_player_died)
	cam.camera_mode_changed.connect(_hud.set_camera_mode)

	_world.biome_changed.connect(_hud.set_biome)
	_world.toast_message.connect(_hud.show_toast)


func _process(_delta: float) -> void:
	if _world != null and _world.player != null and not get_tree().paused:
		_world.player.move_input = _hud.joystick.output
		if _world.player.camera_manager != null:
			var cam_y := _world.player.camera_manager.get_camera_world_position().y
			var sub_depth := _world.get_sea_level() - cam_y
			_hud.set_underwater_depth(sub_depth)
			if _world.environment_manager != null:
				_world.environment_manager.set_underwater_state(sub_depth > 0.04)


func _unhandled_input(event: InputEvent) -> void:
	if _world == null or _world.player == null:
		return

	if event is InputEventKey:
		var kev := event as InputEventKey
		if kev.pressed and not kev.echo:
			if kev.keycode == KEY_ESCAPE:
				if _hud.is_inventory_open():
					_hud.close_inventory()
				elif _hud.is_menu_open():
					_hud.close_menu()
				else:
					_hud.open_menu()
				return
			if kev.keycode == KEY_I:
				if not _hud.is_menu_open():
					_hud.toggle_inventory()
				return
			if get_tree().paused:
				return
			match kev.keycode:
				KEY_1:
					_world.player.select_hotbar_slot(0, false)
				KEY_2:
					_world.player.select_hotbar_slot(1, false)
				KEY_3:
					_world.player.select_hotbar_slot(2, false)
				KEY_4:
					_world.player.select_hotbar_slot(3, false)
				KEY_5:
					_world.player.select_hotbar_slot(4, false)
				KEY_6:
					_world.player.select_hotbar_slot(5, false)
				KEY_7:
					_world.player.select_hotbar_slot(6, false)
				KEY_8:
					_world.player.select_hotbar_slot(7, false)
				KEY_9:
					_world.player.select_hotbar_slot(8, false)
				KEY_SPACE:
					_world.player.trigger_jump()
				KEY_E:
					_world.player.trigger_interact()
				KEY_V:
					var m := _world.player.camera_manager.toggle_camera_mode()
					_hud.show_toast("Camera: " + m)
				KEY_Q, KEY_R, KEY_TAB:
					_world.player.swap_weapon()
				KEY_F:
					_world.player.eat_berry()
				KEY_B:
					_world.player.try_build_structure("campfire")
				KEY_G:
					_world.player.try_build_structure("shelter")
				KEY_F5:
					_world.save_current_world()
	elif event is InputEventMouseButton:
		if get_tree().paused:
			return
		var mb := event as InputEventMouseButton
		if mb.pressed:
			if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
				_world.player.cycle_hotbar(-1)
			elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				_world.player.cycle_hotbar(1)
			elif mb.button_index == MOUSE_BUTTON_LEFT:
				if not (OS.has_feature("android") or OS.has_feature("ios")):
					if Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED:
						Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
					_world.player.trigger_manual_attack()


func _on_player_died() -> void:
	_respawn_layer.visible = true
	get_tree().paused = true
	if not (OS.has_feature("android") or OS.has_feature("ios")):
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func _build_respawn_ui() -> void:
	_respawn_layer = CanvasLayer.new()
	_respawn_layer.layer = 12
	_respawn_layer.process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	_respawn_layer.visible = false
	add_child(_respawn_layer)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.06, 0.03, 0.03, 0.82)
	_respawn_layer.add_child(bg)

	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 20)
	_respawn_layer.add_child(vbox)

	var title := Label.new()
	title.text = "YOU DIED"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 48)
	title.add_theme_color_override("font_color", Color(0.96, 0.34, 0.32))
	vbox.add_child(title)

	var btn := Button.new()
	btn.custom_minimum_size = Vector2(240, 58)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.text = "RESPAWN IN WORLD"
	btn.add_theme_font_size_override("font_size", 20)
	btn.pressed.connect(func():
		_respawn_layer.visible = false
		get_tree().paused = false
		_world.player.hp = _world.player.max_hp
		_world.player.hunger = 80.0
		_world.player.stamina = _world.player.max_stamina
		var sx := 0.0
		var sz := 0.0
		var sy := _world.sample_ground_height(sx, sz)
		_world.player.global_position = Vector3(sx, maxf(sy, _world.get_sea_level() + 0.5) + 1.5, sz)
		_world.player.setup_player(_world, _world.player.serialize_state())
		if not (OS.has_feature("android") or OS.has_feature("ios")):
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	)
	vbox.add_child(btn)
