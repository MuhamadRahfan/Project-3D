extends SceneTree

func _initialize() -> void:
	var ok := true

	# 1. Verify Boot Splash in project.godot & Android export preset
	var splash_img: String = String(ProjectSettings.get_setting("application/boot_splash/image", ""))
	var splash_bg: Color = ProjectSettings.get_setting("application/boot_splash/bg_color", Color.WHITE) as Color
	var splash_show: bool = bool(ProjectSettings.get_setting("application/boot_splash/show_image", false))
	if splash_img != "res://assets/branding/game_logo.png" or not splash_show or splash_bg.r > 0.08 or splash_bg.g > 0.08 or splash_bg.b > 0.08:
		push_error("FAIL: Boot splash misconfigured! img=%s show=%s bg=%s" % [splash_img, str(splash_show), str(splash_bg)])
		ok = false
	else:
		print("[OK] Boot splash configured to ETERNAL RUIN logo on dark obsidian background.")

	var export_cfg := FileAccess.get_file_as_string("res://export_presets.cfg")
	if not export_cfg.contains('splash_screen/icon="res://assets/branding/android_adaptive_fg_432.png"') or not export_cfg.contains("splash_screen/background_color=Color(0.02, 0.02, 0.025, 1)"):
		push_error("FAIL: Android export_presets.cfg missing custom splash_screen configuration!")
		ok = false
	else:
		print("[OK] Android export_presets.cfg splash_screen verified.")

	# 2. Verify all 13 weapon icons, 6 armor icons & cinematic startup background
	if MenuTheme.load_ui_texture("res://assets/branding/startup_loading_bg.jpg") == null:
		push_error("FAIL: Missing startup_loading_bg.jpg!")
		ok = false
	for wid in RPGEquipment.WEAPON_ORDER:
		if MenuTheme.load_ui_texture("res://assets/branding/weapons/%s.png" % wid) == null:
			push_error("FAIL: Missing weapon icon: " + wid)
			ok = false
	for aid in RPGEquipment.ARMOR_ORDER:
		if MenuTheme.load_ui_texture("res://assets/branding/armors/%s.png" % aid) == null:
			push_error("FAIL: Missing armor icon: " + aid)
			ok = false
	if ok:
		print("[OK] Startup backdrop, 13 weapon icons & 6 armor icons loaded cleanly.")

	# 3. Verify StartupLoadingOverlay real threaded resource loading
	var loader := StartupLoadingOverlay.new()
	root.add_child(loader)
	var finished_flag: Array[bool] = [false]
	loader.loading_finished.connect(func(): finished_flag[0] = true)
	var ticks := 0
	while not finished_flag[0] and ticks < 400:
		loader._process(0.05)
		OS.delay_msec(5)
		ticks += 1
	if not finished_flag[0] or loader.get_real_progress() < 0.99:
		push_error("FAIL: StartupLoadingOverlay did not complete real threaded load! prog=%.2f" % loader.get_real_progress())
		ok = false
	else:
		print("[OK] StartupLoadingOverlay completed real threaded resource loading (ticks=%d)." % ticks)
	if is_instance_valid(loader):
		loader.free()

	# 4. Verify MainMenu mounts StartupLoadingOverlay on initial boot
	var mm_sc := load("res://scenes/MainMenu.tscn") as PackedScene
	if mm_sc == null:
		push_error("FAIL: Could not load res://scenes/MainMenu.tscn!")
		ok = false
	else:
		var mm := mm_sc.instantiate()
		root.add_child(mm)
		var sess := root.get_node_or_null("GameSession")
		if sess != null:
			sess.set("startup_loading_completed", false)
		mm._ready()
		var mounted_loader := mm.get_node_or_null("StartupLoadingOverlay")
		if mounted_loader == null:
			push_error("FAIL: MainMenu did not mount StartupLoadingOverlay on initial boot!")
			ok = false
		else:
			print("[OK] MainMenu mounts StartupLoadingOverlay before Main Menu on initial launch.")
		mm.free()

	# 5. Verify Redesigned RPGUIPanels (all 4 tabs, 3D Character Preview, Forge Item Cards, Upgrades, Flask, Skills & Quests)
	var wm := WorldManager.new()
	root.add_child(wm)
	var p := PlayerController.new()
	p.name = "SurvivalPlayer"
	wm.add_child(p)
	p.ensure_rpg_initialized()
	wm.player = p

	var qs := RPGQuestSystem.new()
	qs.reset_new_story()
	wm.quest_system = qs

	p.rpg_equipment.add_gold(1500)
	p.rpg_equipment.add_essence(20)
	p.rpg_stats.skill_points = 2
	p.rpg_stats.attribute_points = 2

	var rpg_ui := RPGUIPanels.new()
	root.add_child(rpg_ui)
	rpg_ui.ensure_built()
	rpg_ui.bind_world(wm)

	# Open Status & Gear tab and verify 3D preview & gear cards
	rpg_ui.open_rpg_hub("character", wm)
	var char_ok := (
		rpg_ui.is_any_open()
		and rpg_ui._hub_tabs.size() == 4
		and rpg_ui._preview_vp != null
		and rpg_ui._preview_vp.own_world_3d
		and rpg_ui._preview_hero_model != null
		and rpg_ui._char_tab_split.visible
		and not rpg_ui._hub_scroll.visible
		and rpg_ui._char_right_content.get_child_count() > 0
	)
	if not char_ok:
		push_error("FAIL: RPGUIPanels Status & Gear tab or 3D Character Preview failed!")
		ok = false

	# Test equipping new weapon and armor updates 3D preview signature
	var sig_before := rpg_ui._preview_sig
	p.rpg_equipment.grant_weapon("sword_B", true)
	p.equip_rpg_weapon("sword_B")
	rpg_ui.open_rpg_hub("character", wm)
	if rpg_ui._preview_sig == sig_before:
		push_error("FAIL: 3D Character Preview did not update when switching weapon!")
		ok = false

	var sig_after_wpn := rpg_ui._preview_sig
	var cr_res := p.rpg_equipment.craft_armor("leather_jerkin")
	p.equip_rpg_armor("leather_jerkin")
	rpg_ui.open_rpg_hub("character", wm)
	if not bool(cr_res.get("ok", false)) or rpg_ui._preview_sig == sig_after_wpn:
		push_error("FAIL: 3D Character Preview did not update when switching armor!")
		ok = false

	# Test Skill Tree, Quest Journal, and Forge & Upgrade tabs
	for tab_id in ["skills", "quests", "forge"]:
		rpg_ui.open_rpg_hub(tab_id, wm)
		if not rpg_ui._hub_scroll.visible or rpg_ui._hub_content.get_child_count() == 0:
			push_error("FAIL: RPGUIPanels tab '%s' rendered empty!" % tab_id)
			ok = false

	# Verify Forge & Upgrade actions (upgrade weapon, upgrade armor, buy flask) remain functional
	var gold_before := p.rpg_equipment.gold
	var pots_before := p.rpg_equipment.potions
	rpg_ui._buy_health_potion()
	var up_wpn := p.rpg_equipment.upgrade_weapon("sword_B")
	var up_arm := p.rpg_equipment.upgrade_armor("leather_jerkin")
	if p.rpg_equipment.potions != pots_before + 1 or p.rpg_equipment.gold >= gold_before or not bool(up_wpn.get("ok", false)) or not bool(up_arm.get("ok", false)):
		push_error("FAIL: Forge / Upgrade / Buy Flask logic broken!")
		ok = false
	else:
		print("[OK] Redesigned RPGUIPanels (4 tabs, 3D Character Preview, Gear & Forge Cards, Upgrade, Craft & Flask) verified.")

	rpg_ui.close_all()
	rpg_ui.free()
	wm.free()

	if ok:
		print("=== RPG UI & STARTUP LOADING TEST PASSED ===")
		quit(0)
	else:
		push_error("=== RPG UI & STARTUP LOADING TEST FAILED ===")
		quit(1)
