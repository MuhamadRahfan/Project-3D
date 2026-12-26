extends SceneTree

const SCRIPTS_TO_CHECK: Array[String] = [
	"res://resources/biomes/biome_data.gd",
	"res://resources/terrain/terrain_config.gd",
	"res://resources/vegetation/vegetation_config.gd",
	"res://systems/performance_manager.gd",
	"res://systems/object_pool.gd",
	"res://systems/save_system.gd",
	"res://systems/vfx_manager.gd",
	"res://systems/control_settings.gd",
	"res://systems/game_settings.gd",
	"res://systems/game_session.gd",
	"res://systems/character_visual_helper.gd",
	"res://systems/weapon_visual_helper.gd",
	"res://world/biome_manager.gd",
	"res://world/terrain_generator.gd",
	"res://world/chunk_generator.gd",
	"res://world/medieval_builder.gd",
	"res://world/vegetation_manager.gd",
	"res://world/world_chunk.gd",
	"res://world/chunk_manager.gd",
	"res://world/weather_manager.gd",
	"res://world/environment_manager.gd",
	"res://world/survival_enemy.gd",
	"res://world/world_manager.gd",
	"res://player/camera_manager.gd",
	"res://player/hotbar_icon.gd",
	"res://player/modern_touch_button.gd",
	"res://player/touch_look_pad.gd",
	"res://player/player_controller.gd",
	"res://player/survival_hud.gd",
	"res://rpg/rpg_stats.gd",
	"res://rpg/rpg_equipment.gd",
	"res://rpg/rpg_skill_tree.gd",
	"res://rpg/rpg_quest_system.gd",
	"res://rpg/rpg_npc.gd",
	"res://rpg/dungeon_manager.gd",
	"res://rpg/rpg_ui_panels.gd",
	"res://ui/menu_theme.gd",
	"res://ui/menu_background_3d.gd",
	"res://ui/MainMenu.gd",
	"res://ui/settings_menu.gd",
	"res://ui/loading_screen.gd",
	"res://ui/startup_loading.gd",
	"res://scripts/game_config.gd",
	"res://scripts/audio_manager.gd",
	"res://scripts/combat.gd",
	"res://scripts/joystick.gd",
	"res://scripts/main.gd",
]

const SHADERS_TO_CHECK: Array[String] = [
	"res://shaders/stylized_terrain.gdshader",
	"res://shaders/stylized_water.gdshader",
	"res://shaders/foliage_wind.gdshader",
]

const SCENES_TO_CHECK: Array[String] = [
	"res://scenes/MainMenu.tscn",
	"res://scenes/Settings.tscn",
	"res://scenes/LoadingScreen.tscn",
	"res://scenes/Main.tscn",
	"res://scenes/world/OpenWorld.tscn",
	"res://scenes/chunks/WorldChunk.tscn",
	"res://scenes/environment/WorldEnvironmentRig.tscn",
	"res://scenes/player/SurvivalPlayer.tscn",
	"res://ui_asset_pack/scenes/main_menu.tscn",
	"res://ui_asset_pack/scenes/game_hud.tscn",
	"res://ui_asset_pack/scenes/inventory.tscn",
	"res://ui_asset_pack/scenes/character_status.tscn",
	"res://ui_asset_pack/scenes/journal.tscn",
	"res://ui_asset_pack/scenes/settings.tscn",
	"res://ui_asset_pack/scenes/npc_dialogue.tscn",
]

const UI_TEXTURES_TO_CHECK: Array[String] = [
	"panel_dark_gold",
	"panel_wide",
	"panel_dialogue",
	"button_normal",
	"button_hover",
	"button_pressed",
]

const UI_ICONS_TO_CHECK: Array[String] = [
	"attack", "dialogue", "dodge", "exit", "heart",
	"inventory", "journal", "jump", "lock_on", "map",
	"potion", "settings", "stamina", "status", "sword",
]


func _initialize() -> void:
	print("=== Open World Survival: Project, Script, Shader & Scene Validation ===")
	var ok := true
	for sp: String in SCRIPTS_TO_CHECK:
		var scr := ResourceLoader.load(sp) as GDScript
		if scr == null or not scr.can_instantiate():
			push_error("Script failed to load/compile: " + sp)
			ok = false
		else:
			print("[OK] ", sp)

	for sh_path: String in SHADERS_TO_CHECK:
		var sh := ResourceLoader.load(sh_path) as Shader
		if sh == null:
			push_error("Shader failed to load: " + sh_path)
			ok = false
		else:
			print("[OK] ", sh_path)

	for sc_path: String in SCENES_TO_CHECK:
		var packed := ResourceLoader.load(sc_path) as PackedScene
		if packed == null:
			push_error("Failed to load scene: " + sc_path)
			ok = false
		else:
			print("[OK] ", sc_path)

	for tname: String in UI_TEXTURES_TO_CHECK:
		var tex := MenuTheme.load_ui_texture("res://ui_asset_pack/textures/%s.png" % tname)
		if tex == null:
			push_error("Failed to load UI texture: " + tname)
			ok = false
		else:
			print("[OK] ui_texture: ", tname)

	for iname: String in UI_ICONS_TO_CHECK:
		var itex := MenuTheme.get_icon(iname)
		if itex == null:
			push_error("Failed to load UI icon: " + iname)
			ok = false
		else:
			print("[OK] ui_icon: ", iname)

	var audio_required: Array[String] = [
		"res://assets/audio/combat/sword_swing_1.ogg",
		"res://assets/audio/combat/sword_heavy_1.ogg",
		"res://assets/audio/combat/sword_impact_1.ogg",
		"res://assets/audio/combat/block_parry_1.ogg",
		"res://assets/audio/combat/hit_armor_1.ogg",
		"res://assets/audio/combat/hit_flesh_1.ogg",
		"res://assets/audio/combat/dodge_1.ogg",
		"res://assets/audio/combat/sword_draw_1.ogg",
		"res://assets/audio/footsteps/step_grass_1.ogg",
		"res://assets/audio/footsteps/step_dirt_1.ogg",
		"res://assets/audio/footsteps/step_stone_1.ogg",
		"res://assets/audio/footsteps/step_wood_1.ogg",
		"res://assets/audio/footsteps/step_sand_1.ogg",
		"res://assets/audio/footsteps/step_water_1.wav",
		"res://assets/audio/footsteps/leaves_rustle_1.ogg",
		"res://assets/audio/enemies/goblin_voice_1.wav",
		"res://assets/audio/enemies/goblin_attack_1.wav",
		"res://assets/audio/enemies/goblin_die_1.wav",
		"res://assets/audio/enemies/monster_growl_1.ogg",
		"res://assets/audio/enemies/monster_attack_1.ogg",
		"res://assets/audio/enemies/monster_die_1.ogg",
		"res://assets/audio/enemies/boss_intro.ogg",
		"res://assets/audio/enemies/boss_attack_1.ogg",
		"res://assets/audio/enemies/boss_die.ogg",
		"res://assets/audio/env/wind_loop.ogg",
		"res://assets/audio/env/forest_birds_loop.mp3",
		"res://assets/audio/env/rain_loop.ogg",
		"res://assets/audio/env/thunder_1.ogg",
		"res://assets/audio/env/river_loop.ogg",
		"res://assets/audio/env/campfire_loop.ogg",
		"res://assets/audio/env/anvil_clink_1.ogg",
		"res://assets/audio/ui/ui_click_1.ogg",
		"res://assets/audio/ui/forge_upgrade.ogg",
	]
	for apath: String in audio_required:
		var abs_a := ProjectSettings.globalize_path(apath)
		if not ResourceLoader.exists(apath) and not FileAccess.file_exists(abs_a):
			push_error("Missing required audio asset: " + apath)
			ok = false
		else:
			print("[OK] audio: ", apath)

	var monster_required: Array[String] = [
		"res://assets/monsters/ultimate/Orc.gltf",
		"res://assets/monsters/ultimate/BlueDemon.gltf",
		"res://assets/monsters/ultimate/Demon.gltf",
		"res://assets/monsters/ultimate/LICENSE.txt",
	]
	for mpath: String in monster_required:
		var abs_m := ProjectSettings.globalize_path(mpath)
		if not ResourceLoader.exists(mpath) and not FileAccess.file_exists(abs_m):
			push_error("Missing required monster asset: " + mpath)
			ok = false
		else:
			print("[OK] monster_asset: ", mpath)

	var equipment_required: Array[String] = [
		"res://assets/weapons/pbr/antique_estoc/antique_estoc_1k.gltf",
		"res://assets/weapons/pbr/kite_shield/kite_shield_1k.gltf",
		"res://assets/weapons/pbr/ornate_war_hammer/ornate_war_hammer_1k.gltf",
		"res://assets/weapons/pbr/ornate_medieval_dagger/ornate_medieval_dagger_1k.gltf",
		"res://assets/weapons/pbr/wooden_handle_saber/wooden_handle_saber_1k.gltf",
		"res://assets/weapons/pbr/medieval-longsword.glb",
		"res://assets/weapons/pbr/cursed-claymore.glb",
		"res://assets/weapons/pbr/runic-fantasy-sword.glb",
		"res://assets/weapons/pbr/dark-knight-halberd.glb",
		"res://assets/weapons/pbr/viking-round-shield.glb",
		"res://assets/weapons/pbr/knight-shield.glb",
		"res://assets/weapons/pbr/fallen-black-knight-shield.glb",
		"res://assets/weapons/pbr/skeleton_gear/Skeleton_Shield_Large_A.gltf",
		"res://assets/weapons/pbr/skeleton_gear/Skeleton_Shield_Small_A.gltf",
		"res://assets/weapons/pbr/skeleton_gear/Skeleton_Blade.gltf",
		"res://assets/weapons/pbr/LICENSE.txt",
		"res://assets/characters/armors/knight-great-helm.glb",
		"res://assets/characters/armors/dwarven-helmet-hammered.glb",
		"res://assets/characters/armors/warlord-draconic-helm.glb",
		"res://assets/characters/armors/ubc_armor_knight.gltf",
		"res://assets/characters/armors/ubc_armor_dark_knight.gltf",
		"res://assets/characters/armors/ubc_armor_ancient_guardian.gltf",
		"res://assets/characters/armors/LICENSE.txt",
		"res://assets/textures/armor/Chainmail004_1K-JPG_Color.jpg",
		"res://assets/textures/armor/Metal055A_1K-JPG_Color.jpg",
		"res://assets/textures/armor/Metal046B_1K-JPG_Color.jpg",
		"res://assets/textures/armor/Leather034C_1K-JPG_Color.jpg",
		"res://assets/textures/armor/LICENSE.txt",
	]
	for epath: String in equipment_required:
		var abs_e := ProjectSettings.globalize_path(epath)
		if not ResourceLoader.exists(epath) and not FileAccess.file_exists(abs_e):
			push_error("Missing required equipment asset: " + epath)
			ok = false
		else:
			print("[OK] equipment_asset: ", epath)

	print("=== Validation Complete (ok=%s) ===" % str(ok))
	quit(0 if ok else 1)
