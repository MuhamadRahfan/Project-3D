extends Node

var _world: WorldManager = null
var _hud: SurvivalHUD = null
var _rpg_ui: RPGUIPanels = null
var _control_settings: ControlSettings = null
var _game_settings: GameSettings = null
var _respawn_layer: CanvasLayer = null
var _fade_layer: CanvasLayer = null
var _fade_curtain: ColorRect = null


func _ready() -> void:
	ControlSettings.ensure_input_map()

	var sess := get_node_or_null("/root/GameSession")
	if sess != null and sess.has_method("ensure_initialized"):
		sess.call("ensure_initialized")
		_control_settings = sess.control_settings as ControlSettings
		_game_settings = sess.game_settings as GameSettings
	if _control_settings == null:
		_control_settings = ControlSettings.new()
		_control_settings.load_settings()
	if _game_settings == null:
		_game_settings = GameSettings.new()
		_game_settings.load_settings()

	var world_sc := load("res://scenes/world/OpenWorld.tscn") as PackedScene
	_world = world_sc.instantiate() as WorldManager if world_sc != null else WorldManager.new()
	_world.name = "OpenWorld"
	add_child(_world)

	_hud = SurvivalHUD.new()
	_hud.name = "SurvivalHUD"
	_hud.layer = 2
	add_child(_hud)

	_rpg_ui = RPGUIPanels.new()
	_rpg_ui.name = "RPGUIPanels"
	_rpg_ui.layer = 6
	add_child(_rpg_ui)

	_fade_layer = CanvasLayer.new()
	_fade_layer.layer = 20
	add_child(_fade_layer)
	_fade_curtain = MenuTheme.create_fade_curtain(_fade_layer)

	_build_respawn_ui()
	_connect_signals()

	# Load the exact selected world from GameSession (never silently create a new world if one is selected!)
	var loaded_registered := false
	if sess != null and sess.has_method("get_selected_world"):
		var selected_world: Dictionary = sess.call("get_selected_world") as Dictionary
		if not selected_world.is_empty():
			loaded_registered = _world.load_registered_world(selected_world, _game_settings)
	if not loaded_registered:
		if _world.performance_manager != null and _game_settings != null:
			_world.performance_manager.apply_game_settings(_game_settings)
		_world.load_or_start_world(20261203)

	_hud.bind_world(_world)
	_rpg_ui.bind_world(_world)
	_hud.bind_control_settings(_control_settings)
	if _world.quest_system != null:
		_hud.set_quest_tracker(_world.quest_system.get_tracked_quest_info())
	if _world.player != null:
		_world.player.apply_control_settings(_control_settings)
		if _world.player.camera_manager != null:
			_world.player.camera_manager.external_touch_pad_active = true
	AudioManager.set_bgm_volume(-14.0)
	if sess != null and sess.has_method("apply_global_settings"):
		sess.call("apply_global_settings")
	elif _game_settings != null:
		_game_settings.apply_to_engine(get_viewport(), AudioManager)

	MenuTheme.fade_in(self, _fade_curtain, 0.35)

	# Capture mouse automatically on desktop PC platforms
	if not (OS.has_feature("android") or OS.has_feature("ios") or OS.has_feature("mobile")) and DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func _connect_signals() -> void:
	var p := _world.player
	var cam := p.camera_manager

	_hud.attack_pressed.connect(p.trigger_manual_attack)
	_hud.heavy_attack_pressed.connect(p.trigger_heavy_attack)
	_hud.lock_on_pressed.connect(p.toggle_lock_on)
	_hud.interact_pressed.connect(p.trigger_interact)
	_hud.jump_pressed.connect(p.trigger_jump)
	_hud.sprint_held_changed.connect(p.set_mobile_sprint_held)
	_hud.touch_look_dragged.connect(cam.apply_touch_look)
	_hud.camera_toggle_pressed.connect(func():
		var m := cam.toggle_camera_mode()
		_hud.show_toast("Camera: " + m)
	)
	_hud.swap_weapon_pressed.connect(p.swap_weapon)
	_hud.hotbar_slot_selected.connect(func(idx: int): p.select_hotbar_slot(idx, true))
	_hud.hotbar_item_assigned.connect(p.assign_item_to_hotbar)
	_hud.eat_pressed.connect(p.use_health_potion)
	_hud.skill_1_pressed.connect(p.trigger_skill_1)
	_hud.skill_2_pressed.connect(p.trigger_skill_2)
	_hud.skill_3_pressed.connect(p.trigger_skill_3)
	_hud.rpg_menu_requested.connect(func():
		if _rpg_ui != null:
			_rpg_ui.open_rpg_hub("character", _world)
	)
	_hud.build_campfire_pressed.connect(func(): p.try_build_structure("campfire"))
	_hud.build_shelter_pressed.connect(func(): p.try_build_structure("shelter"))
	_hud.control_settings_changed.connect(func(settings: ControlSettings):
		p.apply_control_settings(settings)
	)
	_hud.return_to_menu_requested.connect(_on_return_to_main_menu)

	_hud.save_requested.connect(func(): _world.save_current_world())
	_hud.load_requested.connect(func():
		var sess := get_node_or_null("/root/GameSession")
		var reloaded := false
		if sess != null and sess.has_method("get_selected_world"):
			var sw: Dictionary = sess.call("get_selected_world") as Dictionary
			if not sw.is_empty():
				reloaded = _world.load_registered_world(sw, _game_settings)
		if not reloaded:
			_world.load_or_start_world(20261203)
		_hud.bind_world(_world)
		_rpg_ui.bind_world(_world)
		if _world.quest_system != null:
			_hud.set_quest_tracker(_world.quest_system.get_tracked_quest_info())
		if _world.player != null and _control_settings != null:
			_world.player.apply_control_settings(_control_settings)
	)
	_hud.new_seed_requested.connect(func(new_seed: int):
		_world.start_new_world(new_seed)
		_hud.bind_world(_world)
		_rpg_ui.bind_world(_world)
		if _world.quest_system != null:
			_hud.set_quest_tracker(_world.quest_system.get_tracked_quest_info())
		if _world.player != null and _control_settings != null:
			_world.player.apply_control_settings(_control_settings)
		_hud.show_toast("New Realm Seed: %d" % new_seed)
	)
	_hud.preset_selected.connect(func(pname: String):
		_world.performance_manager.apply_preset_by_name(pname)
		if _game_settings != null:
			_game_settings.set_graphics_quality(pname)
			_game_settings.save_settings()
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
	p.sprint_state_changed.connect(_hud.set_sprint_active)
	p.rpg_state_changed.connect(_hud.set_rpg_state)
	p.skill_cooldowns_changed.connect(_hud.set_skill_cooldowns)
	p.lock_on_changed.connect(_hud.set_lock_on_state)
	p.action_message.connect(_hud.show_toast)
	p.hit_confirmed.connect(_hud.flash_hitmarker)
	p.damaged_flash.connect(_hud.flash_damage)
	p.player_died.connect(_on_player_died)
	cam.camera_mode_changed.connect(_hud.set_camera_mode)

	_world.biome_changed.connect(_hud.set_biome)
	_world.toast_message.connect(_hud.show_toast)
	_world.quest_tracker_updated.connect(_hud.set_quest_tracker)
	_world.boss_hp_changed.connect(_hud.set_boss_bar)
	_world.npc_interaction_requested.connect(func(npc_id: String):
		if _rpg_ui != null:
			_rpg_ui.open_npc_dialogue(npc_id, _world)
	)


func _process(_delta: float) -> void:
	if _world != null and _world.player != null and not get_tree().paused:
		if _hud != null and _hud.joystick != null:
			_world.player.move_input = _hud.joystick.output
			_world.player.joystick_auto_sprint = _hud.joystick.is_auto_sprinting
		if _world.player.camera_manager != null:
			var cam_y := _world.player.camera_manager.get_camera_world_position().y
			var sub_depth := _world.get_sea_level() - cam_y
			_hud.set_underwater_depth(sub_depth)
			if _world.environment_manager != null:
				_world.environment_manager.set_underwater_state(sub_depth > 0.04)


func _input(event: InputEvent) -> void:
	if _world == null or _world.player == null or _hud == null:
		return

	# Handle Esc & Tab & K in _input so UI focus traversal never swallows them
	if event.is_action_pressed("pause_menu", false):
		if _rpg_ui != null and _rpg_ui.is_any_open():
			_rpg_ui.close_all()
		elif _hud.is_layout_editor_open():
			_hud.close_layout_editor(false)
		elif _hud.is_control_settings_open():
			_hud.close_control_settings(true)
		elif _hud.is_inventory_open():
			_hud.close_inventory()
		elif _hud.is_menu_open():
			_hud.close_menu()
		else:
			_hud.open_menu()
		get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("rpg_codex", false):
		if _rpg_ui != null and not _hud.is_any_modal_open():
			if _rpg_ui.is_any_open():
				_rpg_ui.close_all()
			else:
				var tab := "quests" if (event is InputEventKey and (event as InputEventKey).physical_keycode == KEY_J) else "character"
				_rpg_ui.open_rpg_hub(tab, _world)
			get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("inventory", false):
		if (_rpg_ui == null or not _rpg_ui.is_any_open()) and not _hud.is_menu_open() and not _hud.is_control_settings_open() and not _hud.is_layout_editor_open():
			_hud.toggle_inventory()
			get_viewport().set_input_as_handled()
		return


func _unhandled_input(event: InputEvent) -> void:
	if _world == null or _world.player == null or _hud == null:
		return
	if get_tree().paused or _hud.is_any_modal_open() or (_rpg_ui != null and _rpg_ui.is_any_open()):
		return

	if event is InputEventKey:
		var kev := event as InputEventKey
		if not kev.pressed or kev.echo:
			return
		for slot_idx in range(9):
			if event.is_action_pressed("hotbar_%d" % (slot_idx + 1), false):
				_world.player.select_hotbar_slot(slot_idx, false)
				return
		if event.is_action_pressed("jump", false):
			_world.player.trigger_jump()
		elif event.is_action_pressed("interact", false):
			_world.player.trigger_interact()
		elif event.is_action_pressed("switch_camera", false):
			var m := _world.player.camera_manager.toggle_camera_mode()
			_hud.show_toast("Camera: " + m)
		elif event.is_action_pressed("rpg_skill_1", false):
			_world.player.trigger_skill_1()
		elif event.is_action_pressed("rpg_skill_2", false):
			_world.player.trigger_skill_2()
		elif event.is_action_pressed("rpg_skill_3", false):
			_world.player.trigger_dodge_roll()
		elif event.is_action_pressed("lock_on", false):
			_world.player.toggle_lock_on()
		elif event.is_action_pressed("heavy_attack", false):
			_world.player.trigger_heavy_attack()
		elif event.is_action_pressed("swap_weapon", false):
			_world.player.swap_weapon()
		elif event.is_action_pressed("quick_eat", false):
			_world.player.use_health_potion()
		elif event.is_action_pressed("quick_campfire", false):
			_world.player.try_build_structure("campfire")
		elif event.is_action_pressed("quick_shelter", false):
			_world.player.try_build_structure("shelter")
		elif event.is_action_pressed("quick_save", false):
			_world.save_current_world()
		elif event.is_action_pressed("sprint", false) and _control_settings != null and _control_settings.sprint_mode == ControlSettings.SprintMode.TOGGLE:
			_world.player.toggle_sprint()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed:
			if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
				_world.player.cycle_hotbar(-1)
			elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				_world.player.cycle_hotbar(1)
			elif event.is_action_pressed("lock_on", false) or mb.button_index == MOUSE_BUTTON_MIDDLE:
				_world.player.toggle_lock_on()
			elif event.is_action_pressed("heavy_attack", false) or mb.button_index == MOUSE_BUTTON_RIGHT:
				if not (OS.has_feature("android") or OS.has_feature("ios") or OS.has_feature("mobile")):
					_world.player.trigger_heavy_attack()
			elif event.is_action_pressed("attack", false) or mb.button_index == MOUSE_BUTTON_LEFT:
				if not (OS.has_feature("android") or OS.has_feature("ios") or OS.has_feature("mobile")):
					if Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED:
						Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
					_world.player.trigger_manual_attack()


func _on_player_died() -> void:
	if _rpg_ui != null:
		_rpg_ui.close_all()
	_respawn_layer.visible = true
	get_tree().paused = true
	if not (OS.has_feature("android") or OS.has_feature("ios") or OS.has_feature("mobile")):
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
	title.text = "YOU FELL IN BATTLE"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 46)
	title.add_theme_color_override("font_color", Color(0.96, 0.34, 0.32))
	vbox.add_child(title)

	var btn := Button.new()
	btn.custom_minimum_size = Vector2(300, 58)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.text = "REVIVE AT WAYSTONE"
	btn.add_theme_font_size_override("font_size", 20)
	btn.pressed.connect(func():
		_respawn_layer.visible = false
		get_tree().paused = false
		if _world.dungeon_manager != null and _world.dungeon_manager.is_in_dungeon:
			_world.dungeon_manager.exit_dungeon(_world.player)
		_hud.set_boss_bar("", 0.0, 1.0, 1, false)
		_world.player.hp = _world.player.max_hp
		_world.player.hunger = 100.0
		_world.player.stamina = _world.player.max_stamina
		_world.player.ensure_rpg_initialized()
		if _world.player.rpg_equipment.potions < 2:
			_world.player.rpg_equipment.potions = 2
		var respawn_pos := _world.get_active_waystone_position()
		_world.player.global_position = respawn_pos
		_world.player.setup_player(_world, _world.player.serialize_state())
		if _control_settings != null:
			_world.player.apply_control_settings(_control_settings)
		if not (OS.has_feature("android") or OS.has_feature("ios") or OS.has_feature("mobile")):
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	)
	vbox.add_child(btn)


func _on_return_to_main_menu() -> void:
	if _world != null:
		_world.save_current_world()
	get_tree().paused = false
	if not (OS.has_feature("android") or OS.has_feature("ios") or OS.has_feature("mobile")) and DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	var sess := get_node_or_null("/root/GameSession")
	MenuTheme.fade_out_and_call(self, _fade_curtain, func():
		if sess != null and sess.has_method("return_to_main_menu"):
			sess.call("return_to_main_menu")
		elif is_inside_tree() and get_tree() != null:
			get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")
	, 0.25)

