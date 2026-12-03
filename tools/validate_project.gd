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
	"res://systems/world_registry.gd",
	"res://systems/game_session.gd",
	"res://world/biome_manager.gd",
	"res://world/terrain_generator.gd",
	"res://world/chunk_generator.gd",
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
	"res://ui/world_select.gd",
	"res://ui/create_world.gd",
	"res://ui/settings_menu.gd",
	"res://ui/loading_screen.gd",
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
	"res://scenes/WorldSelect.tscn",
	"res://scenes/CreateWorld.tscn",
	"res://scenes/Settings.tscn",
	"res://scenes/LoadingScreen.tscn",
	"res://scenes/Main.tscn",
	"res://scenes/world/OpenWorld.tscn",
	"res://scenes/chunks/WorldChunk.tscn",
	"res://scenes/environment/WorldEnvironmentRig.tscn",
	"res://scenes/player/SurvivalPlayer.tscn",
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

	print("=== Validation Complete (ok=%s) ===" % str(ok))
	quit(0 if ok else 1)
