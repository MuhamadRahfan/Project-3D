extends Node
## Dark-fantasy audio engine for ETERNAL RUIN.
## Manages multi-bus mixing (Master + Limiter, Music, Ambient, SFX, Combat3D + Reverb),
## non-repeating multi-variant CC0 SFX pools, 3D spatial combat/enemy/boss cues,
## distance-gated 3D environmental loops, and biome/weather adaptive ambience.

const POOL_2D_SIZE := 12
const POOL_3D_SIZE := 12
const MAX_CONCURRENT_SFX := 12

const BUS_MASTER := "Master"
const BUS_MUSIC := "Music"
const BUS_AMBIENT := "Ambient"
const BUS_SFX := "SFX"
const BUS_COMBAT_3D := "Combat3D"

## Maps semantic SFX keys (including legacy aliases) to arrays of audio paths.
## If a variant path exists on disk or in ResourceLoader, it is added to that key's pool.
const SFX_VARIANT_PATHS := {
	# ── Player & Steel Combat ──
	"sword_swing": [
		"res://assets/audio/combat/sword_swing_1.ogg",
		"res://assets/audio/combat/sword_swing_2.ogg",
		"res://assets/audio/combat/sword_swing_3.ogg",
		"res://assets/audio/combat/sword_swing_4.ogg",
	],
	"swing": [
		"res://assets/audio/combat/sword_swing_1.ogg",
		"res://assets/audio/combat/sword_swing_2.ogg",
		"res://assets/audio/combat/sword_swing_3.ogg",
		"res://assets/audio/combat/sword_swing_4.ogg",
	],
	"sword_heavy": [
		"res://assets/audio/combat/sword_heavy_1.ogg",
		"res://assets/audio/combat/sword_heavy_2.ogg",
	],
	"sword_draw": [
		"res://assets/audio/combat/sword_draw_1.ogg",
		"res://assets/audio/combat/sword_draw_2.ogg",
	],
	"sword_impact": [
		"res://assets/audio/combat/sword_impact_1.ogg",
		"res://assets/audio/combat/sword_impact_2.ogg",
		"res://assets/audio/combat/sword_impact_3.ogg",
		"res://assets/audio/combat/sword_impact_4.ogg",
	],
	"hit": [
		"res://assets/audio/combat/sword_impact_1.ogg",
		"res://assets/audio/combat/sword_impact_2.ogg",
		"res://assets/audio/combat/sword_impact_3.ogg",
		"res://assets/audio/combat/sword_impact_4.ogg",
	],
	"hit_armor": [
		"res://assets/audio/combat/hit_armor_1.ogg",
		"res://assets/audio/combat/hit_armor_2.ogg",
		"res://assets/audio/combat/hit_armor_3.ogg",
		"res://assets/audio/combat/hit_armor_4.ogg",
	],
	"hit_flesh": [
		"res://assets/audio/combat/hit_flesh_1.ogg",
		"res://assets/audio/combat/hit_flesh_2.ogg",
		"res://assets/audio/combat/hit_flesh_3.ogg",
		"res://assets/audio/combat/hit_flesh_4.ogg",
	],
	"hurt": [
		"res://assets/audio/combat/hit_flesh_1.ogg",
		"res://assets/audio/combat/hit_flesh_2.ogg",
		"res://assets/audio/combat/hit_flesh_3.ogg",
		"res://assets/audio/combat/hit_flesh_4.ogg",
	],
	"block": [
		"res://assets/audio/combat/block_parry_1.ogg",
		"res://assets/audio/combat/block_parry_2.ogg",
		"res://assets/audio/combat/block_parry_3.ogg",
		"res://assets/audio/combat/block_parry_4.ogg",
	],
	"shield": [
		"res://assets/audio/combat/block_parry_1.ogg",
		"res://assets/audio/combat/block_parry_2.ogg",
		"res://assets/audio/combat/block_parry_3.ogg",
		"res://assets/audio/combat/block_parry_4.ogg",
	],
	"dodge": [
		"res://assets/audio/combat/dodge_1.ogg",
		"res://assets/audio/combat/dodge_2.ogg",
		"res://assets/audio/combat/dodge_3.ogg",
		"res://assets/audio/combat/dodge_4.ogg",
	],
	"bow": ["res://assets/audio/bow.mp3"],
	"magic": ["res://assets/audio/magic.mp3"],

	# ── Enemy & Boss Audio ──
	"goblin_voice": [
		"res://assets/audio/enemies/goblin_voice_1.wav",
		"res://assets/audio/enemies/goblin_voice_2.wav",
		"res://assets/audio/enemies/goblin_voice_3.wav",
		"res://assets/audio/enemies/goblin_voice_4.wav",
	],
	"goblin_attack": [
		"res://assets/audio/enemies/goblin_attack_1.wav",
		"res://assets/audio/enemies/goblin_attack_2.wav",
		"res://assets/audio/enemies/goblin_attack_3.wav",
	],
	"goblin_die": [
		"res://assets/audio/enemies/goblin_die_1.wav",
		"res://assets/audio/enemies/goblin_die_2.wav",
	],
	"monster_growl": [
		"res://assets/audio/enemies/monster_growl_1.wav",
		"res://assets/audio/enemies/monster_growl_2.wav",
		"res://assets/audio/enemies/monster_growl_3.wav",
		"res://assets/audio/enemies/monster_growl_1.ogg",
		"res://assets/audio/enemies/monster_growl_2.ogg",
		"res://assets/audio/enemies/monster_growl_3.ogg",
	],
	"monster_attack": [
		"res://assets/audio/enemies/monster_attack_1.wav",
		"res://assets/audio/enemies/monster_attack_2.wav",
		"res://assets/audio/enemies/monster_attack_1.ogg",
		"res://assets/audio/enemies/monster_attack_2.ogg",
	],
	"monster_die": [
		"res://assets/audio/enemies/monster_die_1.wav",
		"res://assets/audio/enemies/monster_die_2.wav",
		"res://assets/audio/enemies/monster_die_1.ogg",
		"res://assets/audio/enemies/monster_die_2.ogg",
	],
	"enemy_die": [
		"res://assets/audio/enemies/monster_die_1.wav",
		"res://assets/audio/enemies/monster_die_2.wav",
		"res://assets/audio/enemies/monster_die_1.ogg",
		"res://assets/audio/enemies/monster_die_2.ogg",
		"res://assets/audio/enemies/goblin_die_1.wav",
	],
	"boss_intro": [
		"res://assets/audio/enemies/boss_intro.wav",
		"res://assets/audio/enemies/boss_intro.ogg",
		"res://assets/audio/spawn.ogg",
	],
	"spawn": [
		"res://assets/audio/enemies/boss_intro.wav",
		"res://assets/audio/enemies/boss_intro.ogg",
		"res://assets/audio/spawn.ogg",
	],
	"boss_attack": [
		"res://assets/audio/enemies/boss_attack_1.wav",
		"res://assets/audio/enemies/boss_attack_2.wav",
		"res://assets/audio/enemies/boss_attack_1.ogg",
		"res://assets/audio/enemies/boss_attack_2.ogg",
	],
	"boss_die": [
		"res://assets/audio/enemies/boss_die.wav",
		"res://assets/audio/enemies/boss_die.ogg",
		"res://assets/audio/explosion.ogg",
	],
	"boss_phase": [
		"res://assets/audio/enemies/boss_intro.wav",
		"res://assets/audio/enemies/boss_intro.ogg",
		"res://assets/audio/explosion.ogg",
	],
	"explosion": [
		"res://assets/audio/explosion.ogg",
	],

	# ── Surface Footsteps & Foliage ──
	"step_grass": [
		"res://assets/audio/footsteps/step_grass_1.ogg",
		"res://assets/audio/footsteps/step_grass_2.ogg",
		"res://assets/audio/footsteps/step_grass_3.ogg",
		"res://assets/audio/footsteps/step_grass_4.ogg",
	],
	"step_dirt": [
		"res://assets/audio/footsteps/step_dirt_1.ogg",
		"res://assets/audio/footsteps/step_dirt_2.ogg",
		"res://assets/audio/footsteps/step_dirt_3.ogg",
		"res://assets/audio/footsteps/step_dirt_4.ogg",
	],
	"step_stone": [
		"res://assets/audio/footsteps/step_stone_1.ogg",
		"res://assets/audio/footsteps/step_stone_2.ogg",
		"res://assets/audio/footsteps/step_stone_3.ogg",
		"res://assets/audio/footsteps/step_stone_4.ogg",
	],
	"step_wood": [
		"res://assets/audio/footsteps/step_wood_1.ogg",
		"res://assets/audio/footsteps/step_wood_2.ogg",
		"res://assets/audio/footsteps/step_wood_3.ogg",
		"res://assets/audio/footsteps/step_wood_4.ogg",
	],
	"step_sand": [
		"res://assets/audio/footsteps/step_sand_1.ogg",
		"res://assets/audio/footsteps/step_sand_2.ogg",
		"res://assets/audio/footsteps/step_sand_3.ogg",
		"res://assets/audio/footsteps/step_sand_4.ogg",
	],
	"step_water": [
		"res://assets/audio/footsteps/step_water_1.wav",
		"res://assets/audio/footsteps/step_water_2.wav",
		"res://assets/audio/footsteps/step_water_1.ogg",
		"res://assets/audio/footsteps/step_water_2.ogg",
	],
	"grass_rustle": [
		"res://assets/audio/footsteps/leaves_rustle_1.ogg",
		"res://assets/audio/footsteps/leaves_rustle_2.ogg",
		"res://assets/audio/footsteps/leaves_rustle_3.ogg",
	],
	"leaves_rustle": [
		"res://assets/audio/footsteps/leaves_rustle_1.ogg",
		"res://assets/audio/footsteps/leaves_rustle_2.ogg",
		"res://assets/audio/footsteps/leaves_rustle_3.ogg",
	],

	# ── Gathering, Village & Weather One-Shots ──
	"anvil_clink": [
		"res://assets/audio/env/anvil_clink_1.ogg",
		"res://assets/audio/env/anvil_clink_2.ogg",
		"res://assets/audio/env/anvil_clink_3.ogg",
		"res://assets/audio/env/anvil_clink_4.ogg",
	],
	"axe_chop": [
		"res://assets/audio/combat/sword_impact_1.ogg",
		"res://assets/audio/combat/sword_impact_2.ogg",
	],
	"tree_fall": [
		"res://assets/audio/footsteps/leaves_rustle_1.ogg",
		"res://assets/audio/explosion.ogg",
	],
	"mining_hit": [
		"res://assets/audio/env/anvil_clink_1.ogg",
		"res://assets/audio/env/anvil_clink_2.ogg",
		"res://assets/audio/env/anvil_clink_3.ogg",
		"res://assets/audio/env/anvil_clink_4.ogg",
	],
	"thunder": [
		"res://assets/audio/env/thunder_1.ogg",
		"res://assets/audio/env/thunder_2.ogg",
		"res://assets/audio/env/thunder_1.wav",
	],

	# ── UI & Progression ──
	"click": [
		"res://assets/audio/ui/ui_click_1.ogg",
		"res://assets/audio/ui/ui_click_2.ogg",
		"res://assets/audio/ui/ui_click_3.ogg",
	],
	"ui_click": [
		"res://assets/audio/ui/ui_click_1.ogg",
		"res://assets/audio/ui/ui_click_2.ogg",
		"res://assets/audio/ui/ui_click_3.ogg",
	],
	"ui_confirm": ["res://assets/audio/ui/ui_confirm.ogg"],
	"pickup": [
		"res://assets/audio/ui/pickup_coins_1.ogg",
		"res://assets/audio/ui/pickup_coins_2.ogg",
	],
	"pickup_chime": [
		"res://assets/audio/ui/quest_chime.ogg",
		"res://assets/audio/ui/pickup_coins_1.ogg",
	],
	"upgrade": ["res://assets/audio/ui/forge_upgrade.ogg"],
	"forge_upgrade": ["res://assets/audio/ui/forge_upgrade.ogg"],
	"game_over": ["res://assets/audio/game_over.ogg"],
}

## Loopable ambient streams (each value lists preferred paths in order).
const AMBIENT_LOOP_PATHS := {
	"wind": [
		"res://assets/audio/env/wind_loop.ogg",
	],
	"forest": [
		"res://assets/audio/env/forest_birds_loop.mp3",
		"res://assets/audio/env/forest_birds_loop.ogg",
	],
	"rain": [
		"res://assets/audio/env/rain_loop.ogg",
		"res://assets/audio/env/rain_loop.wav",
	],
	"water": [
		"res://assets/audio/env/river_loop.mp3",
		"res://assets/audio/env/river_loop.ogg",
	],
	"campfire": [
		"res://assets/audio/env/campfire_loop.ogg",
		"res://assets/audio/env/campfire_loop.wav",
	],
}

## Minimum millisecond cooldown per key to prevent audio crowding / flanging.
const KEY_COOLDOWNS_MS := {
	"step_grass": 115,
	"step_dirt": 115,
	"step_stone": 115,
	"step_wood": 115,
	"step_sand": 115,
	"step_water": 130,
	"grass_rustle": 220,
	"leaves_rustle": 220,
	"sword_swing": 85,
	"swing": 85,
	"sword_heavy": 110,
	"sword_impact": 55,
	"hit": 55,
	"hit_armor": 55,
	"hit_flesh": 55,
	"block": 75,
	"goblin_voice": 1200,
	"monster_growl": 1400,
	"anvil_clink": 2000,
	"thunder": 5000,
	"click": 45,
	"ui_click": 45,
}

const HIGH_PRIORITY_PREFIXES := ["boss_", "hurt", "block", "game_over", "sword_impact", "thunder"]

var muted: bool = false
var sfx_volume_linear: float = 0.85
var music_volume_linear: float = 0.65

var _sfx_pools: Dictionary = {}        # key -> Array[AudioStream]
var _ambient_streams: Dictionary = {}  # loop_key -> AudioStream
var _last_variant_idx: Dictionary = {} # key -> int
var _last_played_ms: Dictionary = {}   # key -> int
var _rng := RandomNumberGenerator.new()

var _pool_2d: Array[AudioStreamPlayer] = []
var _pool_3d: Array[AudioStreamPlayer3D] = []
var _pool_2d_idx: int = 0
var _pool_3d_idx: int = 0

var _bgm_player: AudioStreamPlayer = null
var _amb_wind: AudioStreamPlayer = null
var _amb_forest: AudioStreamPlayer = null
var _amb_rain: AudioStreamPlayer = null
var _amb_water: AudioStreamPlayer = null
var _amb_village: AudioStreamPlayer = null

var _amb_wind_db: float = -45.0
var _amb_forest_db: float = -45.0
var _amb_rain_db: float = -50.0
var _amb_water_db: float = -50.0
var _amb_village_db: float = -50.0

var _combat_reverb: AudioEffectReverb = null
var _target_reverb_wet: float = 0.14
var _leaves_timer: float = 4.5
var _thunder_timer: float = 9.0
var _anvil_timer: float = 5.0
var _spatial_loops: Array[Dictionary] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	_setup_audio_buses()
	_preload_sfx_pools()
	_setup_player_pools()
	_setup_ambient_and_music()


func _setup_audio_buses() -> void:
	# Configure Master limiter cleanly (safe if already added in scene reload/test).
	var master_idx := AudioServer.get_bus_index(BUS_MASTER)
	if master_idx >= 0:
		var has_limiter := false
		for i in AudioServer.get_bus_effect_count(master_idx):
			if AudioServer.get_bus_effect(master_idx, i) is AudioEffectLimiter:
				has_limiter = true
				break
		if not has_limiter:
			var limiter := AudioEffectLimiter.new()
			limiter.ceiling_db = -0.6
			limiter.threshold_db = -2.0
			limiter.soft_clip_db = 2.0
			AudioServer.add_bus_effect(master_idx, limiter)

	_ensure_bus(BUS_MUSIC, BUS_MASTER)
	_ensure_bus(BUS_AMBIENT, BUS_MASTER)
	_ensure_bus(BUS_SFX, BUS_MASTER)
	var combat_idx := _ensure_bus(BUS_COMBAT_3D, BUS_SFX)
	if combat_idx >= 0:
		for i in AudioServer.get_bus_effect_count(combat_idx):
			var eff := AudioServer.get_bus_effect(combat_idx, i)
			if eff is AudioEffectReverb:
				_combat_reverb = eff as AudioEffectReverb
				break
		if _combat_reverb == null:
			_combat_reverb = AudioEffectReverb.new()
			_combat_reverb.room_size = 0.42
			_combat_reverb.damping = 0.55
			_combat_reverb.spread = 0.72
			_combat_reverb.wet = 0.14
			_combat_reverb.dry = 0.92
			AudioServer.add_bus_effect(combat_idx, _combat_reverb)


func _ensure_bus(bus_name: String, send_to: String) -> int:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx == -1:
		idx = AudioServer.bus_count
		AudioServer.add_bus(idx)
		AudioServer.set_bus_name(idx, bus_name)
		AudioServer.set_bus_send(idx, send_to)
	return idx


func _load_audio_stream(res_path: String) -> AudioStream:
	if ResourceLoader.exists(res_path):
		var res := ResourceLoader.load(res_path)
		if res is AudioStream:
			return res as AudioStream
	var abs_path := ProjectSettings.globalize_path(res_path)
	if not FileAccess.file_exists(abs_path):
		return null
	var ext := res_path.get_extension().to_lower()
	match ext:
		"ogg":
			return AudioStreamOggVorbis.load_from_file(abs_path)
		"wav":
			return AudioStreamWAV.load_from_file(abs_path)
		"mp3":
			return AudioStreamMP3.load_from_file(abs_path)
	return null


func _ensure_stream_looping(stream: AudioStream) -> void:
	if stream == null:
		return
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	elif stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = true
	elif stream is AudioStreamWAV:
		var w := stream as AudioStreamWAV
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD


func _preload_sfx_pools() -> void:
	_sfx_pools.clear()
	for key in SFX_VARIANT_PATHS:
		var variants: Array[AudioStream] = []
		var candidate_paths: Array = SFX_VARIANT_PATHS[key]
		for p in candidate_paths:
			var st := _load_audio_stream(String(p))
			if st != null:
				variants.append(st)
		if not variants.is_empty():
			_sfx_pools[key] = variants

	# Load ambient loop streams with clean minimal fallback only if disk asset missing
	_ambient_streams.clear()
	for loop_key in AMBIENT_LOOP_PATHS:
		var st: AudioStream = null
		for p in AMBIENT_LOOP_PATHS[loop_key]:
			st = _load_audio_stream(String(p))
			if st != null:
				_ensure_stream_looping(st)
				break
		if st == null:
			st = _make_fallback_ambient_wav(loop_key)
		_ambient_streams[loop_key] = st


func _make_fallback_ambient_wav(kind: String) -> AudioStreamWAV:
	# Ultra-low-footprint safety loop used only if an environment file is absent on disk.
	var sr := 11025
	var samples := sr * 2
	var bytes := PackedByteArray()
	bytes.resize(samples * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(kind) + 17
	var lp := 0.0
	for i in samples:
		var n := rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, n, 0.06 if kind == "wind" else 0.14)
		var v := clampf(lp * 0.28, -0.95, 0.95)
		var pcm := int(v * 32767.0)
		bytes[i * 2] = pcm & 0xFF
		bytes[i * 2 + 1] = (pcm >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sr
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = samples
	wav.data = bytes
	return wav


func _setup_player_pools() -> void:
	for p in _pool_2d:
		if is_instance_valid(p):
			p.queue_free()
	_pool_2d.clear()
	for p3 in _pool_3d:
		if is_instance_valid(p3):
			p3.queue_free()
	_pool_3d.clear()

	for _i in POOL_2D_SIZE:
		var ap := AudioStreamPlayer.new()
		ap.bus = BUS_SFX
		add_child(ap)
		_pool_2d.append(ap)

	for _j in POOL_3D_SIZE:
		var ap3 := AudioStreamPlayer3D.new()
		ap3.bus = BUS_COMBAT_3D
		ap3.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		ap3.unit_size = 4.5
		ap3.max_distance = 42.0
		ap3.max_db = 2.5
		ap3.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
		add_child(ap3)
		_pool_3d.append(ap3)


func _setup_ambient_and_music() -> void:
	var bgm := _load_audio_stream("res://assets/audio/bgm_grove.ogg")
	if bgm != null:
		_ensure_stream_looping(bgm)
	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.bus = BUS_MUSIC
	_bgm_player.stream = bgm
	_bgm_player.volume_db = -12.0
	add_child(_bgm_player)
	if bgm != null and _bgm_player.is_inside_tree():
		_bgm_player.play()

	_amb_wind = _make_ambient_player(_ambient_streams.get("wind", null), -45.0)
	_amb_forest = _make_ambient_player(_ambient_streams.get("forest", null), -45.0)
	_amb_rain = _make_ambient_player(_ambient_streams.get("rain", null), -50.0)
	_amb_water = _make_ambient_player(_ambient_streams.get("water", null), -50.0)
	_amb_village = _make_ambient_player(_ambient_streams.get("campfire", null), -50.0)
	_apply_bus_volumes()


func _make_ambient_player(stream: AudioStream, start_db: float) -> AudioStreamPlayer:
	var ap := AudioStreamPlayer.new()
	ap.bus = BUS_AMBIENT
	ap.stream = stream
	ap.volume_db = start_db
	add_child(ap)
	return ap


func _apply_bus_volumes() -> void:
	var sfx_db := -80.0 if (muted or sfx_volume_linear <= 0.001) else linear_to_db(sfx_volume_linear)
	var amb_db := -80.0 if (muted or sfx_volume_linear <= 0.001) else linear_to_db(sfx_volume_linear * 0.92)
	var mus_db := -80.0 if (muted or music_volume_linear <= 0.001) else linear_to_db(music_volume_linear)

	var sfx_idx := AudioServer.get_bus_index(BUS_SFX)
	if sfx_idx >= 0:
		AudioServer.set_bus_volume_db(sfx_idx, sfx_db)
	var amb_idx := AudioServer.get_bus_index(BUS_AMBIENT)
	if amb_idx >= 0:
		AudioServer.set_bus_volume_db(amb_idx, amb_db)
	var mus_idx := AudioServer.get_bus_index(BUS_MUSIC)
	if mus_idx >= 0:
		AudioServer.set_bus_volume_db(mus_idx, mus_db)


func set_bgm_volume(vol_db: float) -> void:
	if _bgm_player != null:
		_bgm_player.volume_db = -80.0 if muted else vol_db


func set_music_volume_linear(linear_val: float) -> void:
	music_volume_linear = clampf(linear_val, 0.0, 1.0)
	if _bgm_player != null:
		var d := -12.0 + linear_to_db(maxf(0.001, music_volume_linear))
		_bgm_player.volume_db = -80.0 if (muted or music_volume_linear <= 0.001) else d
	_apply_bus_volumes()


func set_sfx_volume_linear(linear_val: float) -> void:
	sfx_volume_linear = clampf(linear_val, 0.0, 1.0)
	_apply_bus_volumes()


func set_muted(is_muted: bool) -> void:
	muted = is_muted
	if muted:
		if _bgm_player != null:
			_bgm_player.volume_db = -80.0
		for p in _pool_2d:
			if p.playing:
				p.stop()
		for p3 in _pool_3d:
			if p3.playing:
				p3.stop()
	else:
		set_music_volume_linear(music_volume_linear)
	_apply_bus_volumes()


func _is_high_priority(key: String) -> bool:
	for p in HIGH_PRIORITY_PREFIXES:
		if key.begins_with(String(p)):
			return true
	return false


func _can_trigger_key(key: String) -> bool:
	var now := Time.get_ticks_msec()
	var cd := int(KEY_COOLDOWNS_MS.get(key, 35))
	var prev := int(_last_played_ms.get(key, -999999))
	if now - prev < cd:
		return false
	# Polyphony check across 2D and 3D SFX pools
	var active := 0
	for p in _pool_2d:
		if p.playing:
			active += 1
	for p3 in _pool_3d:
		if p3.playing:
			active += 1
	if active >= MAX_CONCURRENT_SFX and not _is_high_priority(key):
		return false
	_last_played_ms[key] = now
	return true


func _pick_variant_stream(key: String) -> AudioStream:
	if not _sfx_pools.has(key):
		return null
	var arr: Array = _sfx_pools[key]
	var n := arr.size()
	if n == 0:
		return null
	if n == 1:
		return arr[0] as AudioStream
	var prev := int(_last_variant_idx.get(key, -1))
	var idx := _rng.randi_range(0, n - 1)
	if idx == prev:
		idx = (idx + _rng.randi_range(1, n - 1)) % n
	_last_variant_idx[key] = idx
	return arr[idx] as AudioStream


func _acquire_player_2d() -> AudioStreamPlayer:
	if _pool_2d.is_empty():
		return null
	for i in POOL_2D_SIZE:
		var idx := (_pool_2d_idx + i) % POOL_2D_SIZE
		if not _pool_2d[idx].playing:
			_pool_2d_idx = (idx + 1) % POOL_2D_SIZE
			return _pool_2d[idx]
	var stolen := _pool_2d[_pool_2d_idx]
	_pool_2d_idx = (_pool_2d_idx + 1) % POOL_2D_SIZE
	return stolen


func _acquire_player_3d() -> AudioStreamPlayer3D:
	if _pool_3d.is_empty():
		return null
	for i in POOL_3D_SIZE:
		var idx := (_pool_3d_idx + i) % POOL_3D_SIZE
		if not _pool_3d[idx].playing:
			_pool_3d_idx = (idx + 1) % POOL_3D_SIZE
			return _pool_3d[idx]
	var stolen := _pool_3d[_pool_3d_idx]
	_pool_3d_idx = (_pool_3d_idx + 1) % POOL_3D_SIZE
	return stolen


func play_sfx(key: String, volume_db: float = -4.0, pitch_jitter: float = 0.08) -> void:
	if muted or sfx_volume_linear <= 0.001:
		return
	var stream := _pick_variant_stream(key)
	if stream == null:
		return
	if not _can_trigger_key(key):
		return
	var p := _acquire_player_2d()
	if p == null or not p.is_inside_tree():
		return
	p.stream = stream
	p.volume_db = volume_db + _rng.randf_range(-0.8, 0.8)
	p.pitch_scale = clampf(1.0 + _rng.randf_range(-pitch_jitter, pitch_jitter), 0.72, 1.38)
	p.play()


func play_sfx_3d(key: String, world_pos: Vector3, volume_db: float = -3.0, pitch_jitter: float = 0.08, max_distance: float = 40.0) -> void:
	if muted or sfx_volume_linear <= 0.001:
		return
	var stream := _pick_variant_stream(key)
	if stream == null:
		return
	if not _can_trigger_key(key):
		return
	var p3 := _acquire_player_3d()
	if p3 == null or not p3.is_inside_tree():
		return
	p3.stream = stream
	p3.global_position = world_pos
	p3.max_distance = maxf(10.0, max_distance)
	p3.volume_db = volume_db + _rng.randf_range(-0.7, 0.7)
	p3.pitch_scale = clampf(1.0 + _rng.randf_range(-pitch_jitter, pitch_jitter), 0.72, 1.38)
	p3.play()


func play_footstep(surface: String, sprinting: bool = false) -> void:
	var key := "step_" + surface
	if not _sfx_pools.has(key):
		key = "step_grass"
	var vol := -7.5 if sprinting else -11.5
	var jitter := 0.11 if sprinting else 0.08
	play_sfx(key, vol, jitter)
	if surface == "grass" and _rng.randf() < (0.45 if sprinting else 0.22):
		play_sfx("grass_rustle", -15.0 if sprinting else -19.0, 0.14)


func register_spatial_loop(parent: Node3D, key: String, local_pos: Vector3 = Vector3.ZERO, volume_db: float = -10.0, max_distance: float = 20.0) -> AudioStreamPlayer3D:
	if parent == null or not is_instance_valid(parent):
		return null
	var st: AudioStream = _ambient_streams.get(key, null)
	if st == null:
		st = _pick_variant_stream(key)
	if st == null:
		return null
	_ensure_stream_looping(st)
	var ap := AudioStreamPlayer3D.new()
	ap.bus = BUS_AMBIENT
	ap.stream = st
	ap.position = local_pos
	ap.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	ap.unit_size = maxf(2.5, max_distance * 0.22)
	ap.max_distance = maxf(8.0, max_distance)
	ap.volume_db = volume_db
	ap.max_db = 0.0
	ap.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
	parent.add_child(ap)
	_spatial_loops.append({
		"player": ap,
		"base_vol": volume_db,
		"max_dist": max_distance,
	})
	return ap


func update_ambient(
	delta: float,
	biome_id: int,
	wind_strength: float,
	night_factor: float,
	near_water: bool,
	rain_intensity: float = 0.0,
	player_pos: Vector3 = Vector3.ZERO,
	in_sanctuary: bool = false,
	is_storm: bool = false
) -> void:
	if muted or sfx_volume_linear <= 0.001:
		for ap in [_amb_wind, _amb_forest, _amb_rain, _amb_water, _amb_village]:
			if ap != null and ap.playing:
				ap.stop()
		for entry in _spatial_loops:
			var sp := entry["player"] as AudioStreamPlayer3D
			if sp != null and is_instance_valid(sp) and sp.playing:
				sp.stop()
		return

	# Ensure core ambient players are active
	for ap in [_amb_wind, _amb_forest, _amb_rain, _amb_water, _amb_village]:
		if ap != null and ap.stream != null and ap.is_inside_tree() and not ap.playing:
			ap.play()

	# BiomeId (resources/biomes/biome_data.gd):
	# 0=DENSE_FOREST, 1=GRASSLAND, 2=MOUNTAIN, 3=RIVER, 4=LAKE, 5=BEACH, 6=CAVE, 7=ABANDONED_AREA
	var is_mountain := biome_id == 2
	var is_forest := biome_id == 0 or biome_id == 1 or biome_id == 3
	var is_cave_or_ruin := biome_id == 6 or biome_id == 7
	var alt_wind_boost := clampf((player_pos.y - 12.0) * 0.14, 0.0, 3.5)

	var target_wind_db := lerpf(-28.0, -13.0, clampf((wind_strength - 1.0) / 3.8, 0.0, 1.0)) + (3.2 if is_mountain else 0.0) + alt_wind_boost
	var forest_activity := (1.0 - night_factor * 0.72) * (1.0 - clampf(rain_intensity * 0.85, 0.0, 0.85))
	if in_sanctuary:
		forest_activity *= 0.45
	var target_forest_db := (lerpf(-31.0, -15.5, clampf(forest_activity, 0.0, 1.0))) if (is_forest and not is_mountain and not is_cave_or_ruin) else -44.0
	var target_rain_db := lerpf(-52.0, -11.0, clampf(rain_intensity, 0.0, 1.0)) if rain_intensity > 0.03 else -52.0
	var target_water_db := -17.0 if (near_water or biome_id == 3 or biome_id == 4) else -50.0
	var target_village_db := -18.5 if in_sanctuary else -52.0

	var k := clampf(delta * 2.2, 0.0, 1.0)
	_amb_wind_db = lerpf(_amb_wind_db, target_wind_db, k)
	_amb_forest_db = lerpf(_amb_forest_db, target_forest_db, k)
	_amb_rain_db = lerpf(_amb_rain_db, target_rain_db, k)
	_amb_water_db = lerpf(_amb_water_db, target_water_db, k)
	_amb_village_db = lerpf(_amb_village_db, target_village_db, k)

	if _amb_wind != null:
		_amb_wind.volume_db = _amb_wind_db
	if _amb_forest != null:
		_amb_forest.volume_db = _amb_forest_db
	if _amb_rain != null:
		_amb_rain.volume_db = _amb_rain_db
	if _amb_water != null:
		_amb_water.volume_db = _amb_water_db
	if _amb_village != null:
		_amb_village.volume_db = _amb_village_db

	# Dynamic spatial reverb by biome
	if _combat_reverb != null:
		if is_mountain or is_cave_or_ruin:
			_target_reverb_wet = 0.25
		elif biome_id == 0:
			_target_reverb_wet = 0.16
		else:
			_target_reverb_wet = 0.10
		_combat_reverb.wet = lerpf(_combat_reverb.wet, _target_reverb_wet, clampf(delta * 1.5, 0.0, 1.0))

	# Dynamic one-shot atmospheric accents (leaves/twigs, distant thunder, Sanctuary blacksmith)
	if biome_id == 0 and not in_sanctuary and wind_strength > 1.7:
		_leaves_timer -= delta
		if _leaves_timer <= 0.0:
			_leaves_timer = _rng.randf_range(5.5, 11.5)
			var angle := _rng.randf_range(0.0, TAU)
			var offset := Vector3(cos(angle), 1.5, sin(angle)) * _rng.randf_range(5.0, 12.0)
			play_sfx_3d("leaves_rustle", player_pos + offset, -15.0, 0.14, 24.0)

	if is_storm or rain_intensity > 0.72:
		_thunder_timer -= delta
		if _thunder_timer <= 0.0:
			_thunder_timer = _rng.randf_range(10.0, 22.0)
			play_sfx("thunder", -6.5 if is_storm else -11.5, 0.10)

	if in_sanctuary:
		_anvil_timer -= delta
		if _anvil_timer <= 0.0:
			_anvil_timer = _rng.randf_range(7.0, 14.0)
			# Hammer cadence near Sanctuary Smithy (26.5, player_y, 12.0)
			play_sfx_3d("anvil_clink", Vector3(26.5, player_pos.y + 1.1, 12.0), -11.0, 0.09, 34.0)

	# Distance-gated 3D spatial loops (campfires, river bridges) to keep CPU lean on mobile
	var i := _spatial_loops.size() - 1
	while i >= 0:
		var sp := _spatial_loops[i]["player"] as AudioStreamPlayer3D
		if sp == null or not is_instance_valid(sp):
			_spatial_loops.remove_at(i)
			i -= 1
			continue
		if not sp.is_inside_tree():
			i -= 1
			continue
		var max_d := float(_spatial_loops[i]["max_dist"]) + 5.0
		var d_sq := sp.global_position.distance_squared_to(player_pos)
		if d_sq <= max_d * max_d:
			if not sp.playing:
				sp.play()
		else:
			if sp.playing:
				sp.stop()
		i -= 1


func get_audio_stats() -> Dictionary:
	var active_2d := 0
	for p in _pool_2d:
		if p.playing:
			active_2d += 1
	var active_3d := 0
	for p3 in _pool_3d:
		if p3.playing:
			active_3d += 1
	return {
		"sfx_keys": _sfx_pools.size(),
		"ambient_streams": _ambient_streams.size(),
		"pool_2d": _pool_2d.size(),
		"pool_3d": _pool_3d.size(),
		"active_2d": active_2d,
		"active_3d": active_3d,
		"spatial_loops": _spatial_loops.size(),
		"buses": AudioServer.bus_count,
	}
