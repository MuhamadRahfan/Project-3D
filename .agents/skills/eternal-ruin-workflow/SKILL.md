---
name: eternal-ruin-workflow
description: Project-specific workflow, architecture, headless test suite, and Android/Windows build rules for ETERNAL RUIN (Godot 4.7.2, GL Compatibility). Activate when modifying game code, shaders, scenes, or CI builds in this repository.
---
# ETERNAL RUIN — Project Workflow & Guardrails

## Tech Stack & Constraints
- **Engine**: Godot `4.7.2` (`stable`), renderer **`GL Compatibility`** (`project.godot`).
- **Targets**: Android `arm64-v8a` (`com.rahnfan.arenasurvival`) and Windows Desktop.
- **Mobile Constraints**: Keep shaders in `shaders/` (`stylized_terrain.gdshader`, `stylized_water.gdshader`, `foliage_wind.gdshader`) compatible with OpenGL ES 3 / GL Compatibility, and respect the 6 GB RAM Android presets in `systems/performance_manager.gd`.

## Autoloads (`project.godot`)
- `GameConfig` -> `res://scripts/game_config.gd`
- `SaveManager` -> `res://scripts/save_manager.gd`
- `AudioManager` -> `res://scripts/audio_manager.gd`
- `GameSession` -> `res://systems/game_session.gd`

## Key Directories
- `player/` — `player_controller.gd`, `camera_manager.gd`, `survival_hud.gd`, touch controls
- `rpg/` — stats, equipment, skill tree, quests, NPCs, dungeon manager, RPG UI panels
- `world/` — chunk/terrain/biome/vegetation/weather/environment managers, `medieval_builder.gd`, `survival_enemy.gd`
- `systems/` — `performance_manager.gd`, `object_pool.gd`, `vfx_manager.gd`, `save_system.gd`, visual helpers
- `ui/` & `ui_asset_pack/` — menus, settings, loading screen, UI themes
- `tools/` — headless validation scripts, Blender rigging/retargeting scripts, APK manifest fixer

## Mandatory Headless Verification (Matches CI)
Before pushing or concluding code changes, run the headless checks from `.github/workflows/build-android.yml` when `godot` is available:
1. `godot --headless --path . --import`
2. `godot --headless --path . --script res://tools/anim_bridge.gd`
3. `godot --headless --path . --script res://tools/validate_project.gd`
4. `godot --headless --path . --script res://tools/test_audio_overhaul.gd`
5. `godot --headless --path . --script res://tools/test_terrain_integrity.gd`
6. `godot --headless --path . --script res://tools/test_jump_system.gd`
7. `godot --headless --path . --script res://tools/test_world_structure.gd`
8. `godot --headless --path . --script res://tools/smoke_test_open_world.gd`
9. 30-frame boot regression check on `res://scenes/MainMenu.tscn` and `res://scenes/Main.tscn` (`--quit-after 30`).

## Export & CI Notes
- Android APK exports require `python3 tools/fix_apk_manifest.py <apk>` before `zipalign` and `apksigner` (see `.github/workflows/build-android.yml`).
- Never overwrite `export_presets.cfg` package ID (`com.rahnfan.arenasurvival`) or Android keystore settings without explicit user approval.
