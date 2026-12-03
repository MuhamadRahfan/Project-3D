extends Node

var _arena: Arena = null
var _hud: GameHUD = null
var _hero_select: HeroSelectUI = null
var _upgrade_panel: UpgradePanelUI = null
var _shop_panel: ShopPanelUI = null
var _world_map: WorldMapUI = null
var _game_over_layer: CanvasLayer = null
var _go_stats_label: Label = null
var _go_unlock_label: Label = null
var _victory_layer: CanvasLayer = null
var _vic_stats_label: Label = null
var _vic_unlock_label: Label = null
var _vic_ascend_btn: Button = null

var _current_hero_id: String = "Knight"
var _in_run: bool = false


func _ready() -> void:
	_arena = Arena.new()
	_arena.name = "Arena"
	add_child(_arena)

	_hud = GameHUD.new()
	_hud.name = "HUD"
	_hud.layer = 1
	_hud.visible = false
	add_child(_hud)
	_hud.bind_arena(_arena)

	_upgrade_panel = UpgradePanelUI.new()
	_upgrade_panel.name = "UpgradePanel"
	_upgrade_panel.layer = 5
	add_child(_upgrade_panel)

	_shop_panel = ShopPanelUI.new()
	_shop_panel.name = "ShopPanel"
	_shop_panel.layer = 7
	add_child(_shop_panel)

	_world_map = WorldMapUI.new()
	_world_map.name = "WorldMap"
	_world_map.layer = 8
	add_child(_world_map)
	_world_map.bind_arena(_arena)

	_hero_select = HeroSelectUI.new()
	_hero_select.name = "HeroSelect"
	_hero_select.layer = 15
	add_child(_hero_select)

	_build_game_over_ui()
	_game_over_layer.layer = 10

	_build_victory_ui()
	_victory_layer.layer = 11

	_connect_signals()


func _connect_signals() -> void:
	_hero_select.hero_chosen.connect(_start_game_with_hero)
	_hud.dodge_pressed.connect(func(): _arena.player.trigger_dodge())
	_hud.skill_pressed.connect(func(): _arena.player.trigger_skill())
	_hud.ult_pressed.connect(func(): _arena.player.trigger_ultimate())
	_hud.swap_weapon_pressed.connect(func(): _arena.player.swap_weapon())
	_hud.interact_pressed.connect(func(): _arena.trigger_interact())
	_hud.world_map_pressed.connect(_open_world_map)

	_arena.player.hp_changed.connect(_hud.set_hp)
	_arena.player.xp_changed.connect(_hud.set_xp)
	_arena.player.leveled_up.connect(_on_player_leveled_up)
	_arena.player.loadout_changed.connect(_hud.set_loadout)
	_arena.player.ult_changed.connect(_hud.set_ult)
	_arena.score_changed.connect(_hud.set_score)
	_arena.gold_changed.connect(_hud.set_gold)
	_arena.boss_hp_changed.connect(_hud.set_boss_hp)
	_arena.biome_changed.connect(_hud.set_biome)
	_arena.time_of_day_changed.connect(_hud.set_time_of_day)
	_arena.interactable_prompt_changed.connect(_hud.set_interact_prompt)
	_arena.forge_requested.connect(_on_forge_requested)
	_arena.banner_requested.connect(func(msg: String): _hud.show_banner(msg))
	_arena.player_died.connect(_on_player_died)

	_arena.quest_manager.quest_updated.connect(_hud.set_quest)
	_arena.quest_manager.world_cleansed.connect(_on_world_cleansed)
	_upgrade_panel.upgrade_selected.connect(_on_upgrade_selected)

	_shop_panel.item_purchased.connect(_on_shop_purchase)
	_shop_panel.shop_closed.connect(func():
		_hud.visible = true
		AudioManager.set_bgm_volume(-11.0)
	)

	_world_map.resume_requested.connect(func():
		_hud.visible = true
		AudioManager.set_bgm_volume(-11.0)
	)
	_world_map.fast_travel_requested.connect(func():
		_hud.visible = true
		AudioManager.set_bgm_volume(-11.0)
		_arena.fast_travel_to_sanctuary()
	)
	_world_map.hero_select_requested.connect(_return_to_hero_select)


func _unhandled_key_input(event: InputEvent) -> void:
	if not _in_run or _arena.player == null:
		return
	if event is InputEventKey:
		var kev := event as InputEventKey
		if kev.pressed and not kev.echo:
			if kev.keycode == KEY_M or kev.keycode == KEY_ESCAPE:
				if not get_tree().paused:
					_open_world_map()
			elif not get_tree().paused:
				if kev.keycode == KEY_Q:
					_arena.player.trigger_skill()
				elif kev.keycode == KEY_F:
					_arena.player.trigger_ultimate()
				elif kev.keycode == KEY_R or kev.keycode == KEY_TAB:
					_arena.player.swap_weapon()
				elif kev.keycode == KEY_E:
					_arena.trigger_interact()


func _process(_delta: float) -> void:
	if _in_run and not get_tree().paused and _arena.player != null:
		_arena.player.move_input = _hud.joystick.output


func _start_game_with_hero(hero_id: String) -> void:
	_current_hero_id = hero_id
	_in_run = true
	get_tree().paused = false
	_hero_select.visible = false
	_game_over_layer.visible = false
	_victory_layer.visible = false
	_upgrade_panel.visible = false
	_shop_panel.visible = false
	_world_map.visible = false
	_hud.visible = true
	AudioManager.set_bgm_volume(-11.0)

	_hud.bind_player(_arena.player, hero_id, 1)
	_arena.start_run(hero_id, 1)


func _open_world_map() -> void:
	if not _in_run or get_tree().paused:
		return
	AudioManager.play_sfx("click", -4.0, 0.04)
	_hud.visible = false
	AudioManager.set_bgm_volume(-16.0)
	_world_map.open_map()


func _on_forge_requested(cur_gold: int, dmg_ranks: int, armor_ranks: int) -> void:
	if not _in_run or get_tree().paused:
		return
	_hud.visible = false
	AudioManager.set_bgm_volume(-15.0)
	_shop_panel.open_shop(cur_gold, dmg_ranks, armor_ranks)


func _on_shop_purchase(item_id: String, cost: int) -> void:
	var msg := _arena.purchase_forge_item(item_id, cost)
	_shop_panel.refresh_gold(_arena.gold, _arena.forge_dmg_ranks, _arena.forge_armor_ranks, msg)


func _return_to_hero_select() -> void:
	_in_run = false
	get_tree().paused = false
	_hud.visible = false
	_game_over_layer.visible = false
	_victory_layer.visible = false
	_shop_panel.visible = false
	_world_map.visible = false
	_arena.reset_run()
	_hero_select.refresh()
	_hero_select.visible = true


func _on_player_leveled_up(new_level: int) -> void:
	if not _in_run or not _arena.player.is_alive():
		return
	SaveManager.record_run(new_level, _arena.world_tier, _arena.score)
	_hud.visible = false
	AudioManager.set_bgm_volume(-16.0)
	_upgrade_panel.show_choices(new_level)


func _on_upgrade_selected(upgrade_id: String) -> void:
	_hud.visible = true
	AudioManager.set_bgm_volume(-11.0)
	_arena.player.apply_upgrade(upgrade_id)


func _on_world_cleansed(cleared_tier: int) -> void:
	if not _in_run or _arena.player == null:
		return
	var newly_unlocked := SaveManager.record_run(_arena.player.level, cleared_tier, _arena.score)
	_hud.visible = false
	get_tree().paused = true
	AudioManager.set_bgm_volume(-15.0)

	_vic_stats_label.text = "World Tier %d Cleansed!\nHero Level: %d   |   Gold: %d G   |   Score: %d\nShrines: %d/%d   |   Guardians: %d/%d   |   Relics: %d/%d" % [
		cleared_tier,
		_arena.player.level,
		_arena.gold,
		_arena.score,
		_arena.quest_manager.shrines_cleansed,
		_arena.quest_manager.shrines_total,
		_arena.quest_manager.guardians_defeated,
		_arena.quest_manager.guardians_total,
		_arena.quest_manager.relics_collected,
		_arena.quest_manager.relics_total,
	]
	if newly_unlocked.is_empty():
		_vic_unlock_label.visible = false
	else:
		_vic_unlock_label.text = "NEW HERO UNLOCKED: %s!" % ", ".join(newly_unlocked)
		_vic_unlock_label.visible = true
	_vic_ascend_btn.text = "ASCEND TO TIER %d (NG+)" % (cleared_tier + 1)
	_victory_layer.visible = true


func _on_player_died(level_reached: int, tier_reached: int, final_score: int) -> void:
	_in_run = false
	_hud.visible = false
	AudioManager.set_bgm_volume(-16.0)
	var newly_unlocked := SaveManager.record_run(level_reached, tier_reached, final_score)

	_go_stats_label.text = "Hero Level: %d   |   World Tier: %d   |   Score: %d\nBest Level: %d   |   Best Tier: %d   |   Best Score: %d" % [
		level_reached,
		tier_reached,
		final_score,
		SaveManager.best_level,
		SaveManager.best_tier,
		SaveManager.best_score,
	]
	if newly_unlocked.is_empty():
		_go_unlock_label.visible = false
	else:
		_go_unlock_label.text = "NEW HERO UNLOCKED: %s!" % ", ".join(newly_unlocked)
		_go_unlock_label.visible = true
	_game_over_layer.visible = true


func _build_victory_ui() -> void:
	_victory_layer = CanvasLayer.new()
	_victory_layer.process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	_victory_layer.visible = false
	add_child(_victory_layer)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.04, 0.09, 0.06, 0.84)
	_victory_layer.add_child(bg)

	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 20)
	_victory_layer.add_child(vbox)

	var title := Label.new()
	title.text = "NECROMANCER DEFEATED!"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 48)
	title.add_theme_color_override("font_color", Color(0.98, 0.88, 0.36))
	vbox.add_child(title)

	_vic_stats_label = Label.new()
	_vic_stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_vic_stats_label.add_theme_font_size_override("font_size", 22)
	vbox.add_child(_vic_stats_label)

	_vic_unlock_label = Label.new()
	_vic_unlock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_vic_unlock_label.add_theme_font_size_override("font_size", 26)
	_vic_unlock_label.add_theme_color_override("font_color", Color(0.45, 0.96, 0.62))
	_vic_unlock_label.visible = false
	vbox.add_child(_vic_unlock_label)

	var hbox := HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 18)
	vbox.add_child(hbox)

	_vic_ascend_btn = Button.new()
	_vic_ascend_btn.custom_minimum_size = Vector2(280, 62)
	_vic_ascend_btn.text = "ASCEND TO TIER 2 (NG+)"
	_vic_ascend_btn.add_theme_font_size_override("font_size", 20)
	_vic_ascend_btn.pressed.connect(func():
		AudioManager.play_sfx("upgrade", -3.0, 0.05)
		_victory_layer.visible = false
		get_tree().paused = false
		_hud.visible = true
		AudioManager.set_bgm_volume(-11.0)
		_arena.advance_world_tier()
		_hud.set_world_tier(_arena.world_tier)
	)
	hbox.add_child(_vic_ascend_btn)

	var roam_btn := Button.new()
	roam_btn.custom_minimum_size = Vector2(210, 62)
	roam_btn.text = "KEEP EXPLORING"
	roam_btn.add_theme_font_size_override("font_size", 20)
	roam_btn.pressed.connect(func():
		AudioManager.play_sfx("click", -4.0, 0.04)
		_victory_layer.visible = false
		get_tree().paused = false
		_hud.visible = true
		AudioManager.set_bgm_volume(-11.0)
	)
	hbox.add_child(roam_btn)

	var menu_btn := Button.new()
	menu_btn.custom_minimum_size = Vector2(190, 62)
	menu_btn.text = "HERO SELECT"
	menu_btn.add_theme_font_size_override("font_size", 20)
	menu_btn.pressed.connect(func():
		AudioManager.play_sfx("click", -4.0, 0.04)
		_return_to_hero_select()
	)
	hbox.add_child(menu_btn)


func _build_game_over_ui() -> void:
	_game_over_layer = CanvasLayer.new()
	_game_over_layer.visible = false
	add_child(_game_over_layer)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.05, 0.04, 0.05, 0.84)
	_game_over_layer.add_child(bg)

	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 20)
	_game_over_layer.add_child(vbox)

	var title := Label.new()
	title.text = "DEFEATED"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 52)
	title.add_theme_color_override("font_color", Color(0.95, 0.35, 0.32))
	vbox.add_child(title)

	_go_stats_label = Label.new()
	_go_stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_go_stats_label.add_theme_font_size_override("font_size", 22)
	vbox.add_child(_go_stats_label)

	_go_unlock_label = Label.new()
	_go_unlock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_go_unlock_label.add_theme_font_size_override("font_size", 28)
	_go_unlock_label.add_theme_color_override("font_color", Color(0.98, 0.88, 0.35))
	_go_unlock_label.visible = false
	vbox.add_child(_go_unlock_label)

	var hbox := HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 24)
	vbox.add_child(hbox)

	var retry_btn := Button.new()
	retry_btn.custom_minimum_size = Vector2(220, 64)
	retry_btn.text = "PLAY AGAIN"
	retry_btn.add_theme_font_size_override("font_size", 22)
	retry_btn.pressed.connect(func():
		AudioManager.play_sfx("click", -4.0, 0.04)
		_start_game_with_hero(_current_hero_id)
	)
	hbox.add_child(retry_btn)

	var menu_btn := Button.new()
	menu_btn.custom_minimum_size = Vector2(220, 64)
	menu_btn.text = "HERO SELECT"
	menu_btn.add_theme_font_size_override("font_size", 22)
	menu_btn.pressed.connect(func():
		AudioManager.play_sfx("click", -4.0, 0.04)
		_return_to_hero_select()
	)
	hbox.add_child(menu_btn)
