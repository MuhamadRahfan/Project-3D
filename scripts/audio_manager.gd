extends Node

const POOL_SIZE := 14
const BGM_PATH := "res://assets/audio/bgm_grove.ogg"
const SYNTH_RATE := 11025

const SFX_PATHS := {
	"swing": "res://assets/audio/swing.mp3",
	"bow": "res://assets/audio/bow.mp3",
	"magic": "res://assets/audio/magic.mp3",
	"shield": "res://assets/audio/shield.mp3",
	"hit": "res://assets/audio/hit.ogg",
	"hurt": "res://assets/audio/hurt.ogg",
	"enemy_die": "res://assets/audio/enemy_die.ogg",
	"dodge": "res://assets/audio/dodge.ogg",
	"pickup": "res://assets/audio/pickup.ogg",
	"upgrade": "res://assets/audio/upgrade.ogg",
	"explosion": "res://assets/audio/explosion.ogg",
	"game_over": "res://assets/audio/game_over.ogg",
	"spawn": "res://assets/audio/spawn.ogg",
	"click": "res://assets/audio/click.ogg",
}

var _players: Array[AudioStreamPlayer] = []
var _bgm_player: AudioStreamPlayer = null
var _wind_player: AudioStreamPlayer = null
var _forest_player: AudioStreamPlayer = null
var _water_player: AudioStreamPlayer = null
var _streams: Dictionary = {}
var _next_idx: int = 0
var muted: bool = false
var sfx_volume_linear: float = 0.85
var music_volume_linear: float = 0.65
var _base_bgm_db: float = -14.0

var _wind_db: float = -42.0
var _forest_db: float = -42.0
var _water_db: float = -42.0
var _initialized: bool = false
var _synth_stage: int = 0


func _ready() -> void:
	if _initialized:
		return
	_initialized = true
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_players.append(p)

	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.bus = "Master"
	_apply_bgm_volume()
	add_child(_bgm_player)

	for key in SFX_PATHS.keys():
		var path: String = String(SFX_PATHS[key])
		if ResourceLoader.exists(path):
			_streams[key] = load(path)

	if ResourceLoader.exists(BGM_PATH):
		var bgm := load(BGM_PATH) as AudioStream
		if bgm != null:
			if bgm is AudioStreamOggVorbis:
				(bgm as AudioStreamOggVorbis).loop = true
			_bgm_player.stream = bgm
			_bgm_player.finished.connect(_on_bgm_finished)
			_bgm_player.play()


func _process(_delta: float) -> void:
	# Incremental non-blocking procedural audio warmup (1 small buffer per frame -> zero startup stall on Android!)
	if _synth_stage > 12:
		set_process(false)
		return
	match _synth_stage:
		0: _streams["step_grass"] = _synth_footstep(0.09, 130.0, 0.72, 0.35)
		1: _streams["step_stone"] = _synth_footstep(0.07, 340.0, 0.25, 0.85)
		2: _streams["step_sand"] = _synth_footstep(0.10, 95.0, 0.90, 0.15)
		3: _streams["step_wood"] = _synth_footstep(0.08, 185.0, 0.30, 0.75)
		4: _streams["step_water"] = _synth_water_splash(0.16)
		5: _streams["grass_rustle"] = _synth_rustle(0.14)
		6: _streams["axe_chop"] = _synth_axe_chop(0.14)
		7: _streams["tree_fall"] = _synth_tree_fall(0.40)
		8: _streams["mining_hit"] = _synth_mining_clink(0.18)
		9: _streams["pickup_chime"] = _synth_pickup_chime(0.18)
		10: _wind_player = _make_loop_player(_synth_ambient_loop(1.4, "wind"), _wind_db)
		11: _forest_player = _make_loop_player(_synth_ambient_loop(1.6, "forest"), _forest_db)
		12: _water_player = _make_loop_player(_synth_ambient_loop(1.4, "water"), _water_db)
	_synth_stage += 1


func _on_bgm_finished() -> void:
	if not muted and _bgm_player.stream != null:
		_bgm_player.play()


func set_bgm_volume(vol_db: float) -> void:
	_base_bgm_db = vol_db
	_apply_bgm_volume()


func set_music_volume_linear(linear_val: float) -> void:
	music_volume_linear = clampf(linear_val, 0.0, 1.0)
	_apply_bgm_volume()


func set_sfx_volume_linear(linear_val: float) -> void:
	sfx_volume_linear = clampf(linear_val, 0.0, 1.0)


func _apply_bgm_volume() -> void:
	if _bgm_player == null:
		return
	if music_volume_linear <= 0.005:
		_bgm_player.volume_db = -80.0
	else:
		_bgm_player.volume_db = _base_bgm_db + linear_to_db(music_volume_linear)


func set_muted(is_muted: bool) -> void:
	muted = is_muted
	if _bgm_player != null:
		_bgm_player.stream_paused = muted
	if _wind_player != null:
		_wind_player.stream_paused = muted
	if _forest_player != null:
		_forest_player.stream_paused = muted
	if _water_player != null:
		_water_player.stream_paused = muted


func play_sfx(key: String, volume_db: float = -4.0, pitch_jitter: float = 0.08) -> void:
	if muted or sfx_volume_linear <= 0.005:
		return
	var stream := _streams.get(key) as AudioStream
	if stream == null:
		return

	var player: AudioStreamPlayer = _players[_next_idx]
	_next_idx = (_next_idx + 1) % POOL_SIZE
	player.stream = stream
	player.volume_db = volume_db + linear_to_db(sfx_volume_linear)
	player.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter) if pitch_jitter > 0.0 else 1.0
	player.play()


func play_footstep(surface: String, sprinting: bool = false) -> void:
	var key := "step_" + surface
	if not _streams.has(key):
		key = "step_grass"
	var base_db := -9.0 if sprinting else -13.0
	play_sfx(key, base_db, 0.16)
	if surface == "grass" and randf() < 0.45:
		play_sfx("grass_rustle", -18.0 if sprinting else -22.0, 0.18)


func update_ambient(delta: float, biome_id: int, wind_strength: float, night_factor: float, near_water: bool) -> void:
	if muted or _wind_player == null or _forest_player == null or _water_player == null:
		return
	var t := minf(1.0, delta * 2.2)

	# Wind scales continuously with WeatherManager wind strength
	var wind_norm := clampf((wind_strength - 0.8) / 4.2, 0.0, 1.0)
	var target_wind_db := lerpf(-30.0, -14.0, wind_norm)
	if biome_id == BiomeData.BiomeId.CAVE:
		target_wind_db = -38.0
	_wind_db = lerpf(_wind_db, target_wind_db, t)
	_wind_player.volume_db = _wind_db

	# Forest birds & gentle foliage ambience during daytime in lush biomes
	var is_forest := (biome_id == BiomeData.BiomeId.DENSE_FOREST or biome_id == BiomeData.BiomeId.GRASSLAND)
	var target_forest_db := lerpf(-18.0, -34.0, night_factor) if is_forest else -46.0
	_forest_db = lerpf(_forest_db, target_forest_db, t)
	_forest_player.volume_db = _forest_db

	# Water stream / shoreline ambience near rivers, lakes, beaches, or standing in water
	var is_water_biome := (
		near_water
		or biome_id == BiomeData.BiomeId.RIVER
		or biome_id == BiomeData.BiomeId.LAKE
		or biome_id == BiomeData.BiomeId.BEACH
	)
	var target_water_db := (-15.0 if near_water else -21.0) if is_water_biome else -48.0
	_water_db = lerpf(_water_db, target_water_db, t)
	_water_player.volume_db = _water_db


func _make_loop_player(wav: AudioStreamWAV, init_db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = "Master"
	p.stream = wav
	p.volume_db = init_db
	add_child(p)
	if not muted:
		p.play()
	return p


func _pack_wav(samples: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var n := samples.size()
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	for i in n:
		var s := clampi(int(samples[i] * 32767.0), -32768, 32767)
		bytes[i * 2] = s & 0xFF
		bytes[i * 2 + 1] = (s >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SYNTH_RATE
	wav.stereo = false
	wav.data = bytes
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = n
	return wav


func _synth_footstep(dur: float, tone_hz: float, noise_mix: float, punch: float) -> AudioStreamWAV:
	var n := int(dur * SYNTH_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(tone_hz * 100.0)
	var lp := 0.0
	for i in n:
		var t := float(i) / float(SYNTH_RATE)
		var env := pow(1.0 - float(i) / float(n), 2.2)
		var raw := rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, raw, 0.25 + punch * 0.45)
		var tone := sin(TAU * tone_hz * t * (1.0 - t * 2.5)) * exp(-t * 32.0)
		buf[i] = clampf((lp * noise_mix + tone * punch) * env * 0.72, -1.0, 1.0)
	return _pack_wav(buf)


func _synth_water_splash(dur: float) -> AudioStreamWAV:
	var n := int(dur * SYNTH_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4041
	var lp := 0.0
	for i in n:
		var t := float(i) / float(SYNTH_RATE)
		var env := sin(minf(1.0, t / 0.04) * PI * 0.5) * exp(-t * 9.0)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.35)
		var bubble := sin(TAU * (420.0 + t * 1400.0) * t) * 0.22
		buf[i] = clampf((lp * 0.75 + bubble) * env * 0.78, -1.0, 1.0)
	return _pack_wav(buf)


func _synth_rustle(dur: float) -> AudioStreamWAV:
	var n := int(dur * SYNTH_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5051
	var prev := 0.0
	for i in n:
		var u := float(i) / float(n)
		var env := sin(u * PI)
		var raw := rng.randf_range(-1.0, 1.0)
		var hp := raw - prev * 0.65
		prev = raw
		buf[i] = clampf(hp * env * 0.32, -1.0, 1.0)
	return _pack_wav(buf)


func _synth_axe_chop(dur: float) -> AudioStreamWAV:
	var n := int(dur * SYNTH_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 6061
	for i in n:
		var t := float(i) / float(SYNTH_RATE)
		var thud := sin(TAU * (155.0 - t * 380.0) * t) * exp(-t * 24.0)
		var crack := rng.randf_range(-1.0, 1.0) * exp(-t * 42.0) * 0.55
		buf[i] = clampf((thud * 0.85 + crack) * 0.82, -1.0, 1.0)
	return _pack_wav(buf)


func _synth_tree_fall(dur: float) -> AudioStreamWAV:
	var n := int(dur * SYNTH_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7071
	var lp := 0.0
	for i in n:
		var t := float(i) / float(SYNTH_RATE)
		var u := float(i) / float(n)
		var creak := sin(TAU * (240.0 - u * 150.0) * t) * (1.0 - u) * 0.35
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.16)
		var impact := 0.0
		if u > 0.55:
			var it := (u - 0.55) / 0.45
			impact = (sin(TAU * 68.0 * it) * 0.7 + lp * 0.9) * exp(-it * 5.0)
		buf[i] = clampf((creak + impact) * 0.78, -1.0, 1.0)
	return _pack_wav(buf)


func _synth_mining_clink(dur: float) -> AudioStreamWAV:
	var n := int(dur * SYNTH_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 8081
	for i in n:
		var t := float(i) / float(SYNTH_RATE)
		var ring := (sin(TAU * 1380.0 * t) * 0.55 + sin(TAU * 2140.0 * t) * 0.35) * exp(-t * 16.0)
		var chip := rng.randf_range(-1.0, 1.0) * exp(-t * 48.0) * 0.45
		buf[i] = clampf((ring + chip) * 0.72, -1.0, 1.0)
	return _pack_wav(buf)


func _synth_pickup_chime(dur: float) -> AudioStreamWAV:
	var n := int(dur * SYNTH_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	for i in n:
		var t := float(i) / float(SYNTH_RATE)
		var freq := 660.0 if t < 0.09 else 990.0
		var env := exp(-t * 11.0)
		buf[i] = clampf((sin(TAU * freq * t) * 0.65 + sin(TAU * freq * 1.5 * t) * 0.25) * env * 0.65, -1.0, 1.0)
	return _pack_wav(buf)


func _synth_ambient_loop(dur: float, kind: String) -> AudioStreamWAV:
	var n := int(dur * SYNTH_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9001 if kind == "wind" else (9002 if kind == "forest" else 9003)
	var lp1 := 0.0
	var lp2 := 0.0
	for i in n:
		var t := float(i) / float(SYNTH_RATE)
		var u := float(i) / float(n)
		var raw := rng.randf_range(-1.0, 1.0)
		var s := 0.0
		if kind == "wind":
			lp1 = lerpf(lp1, raw, 0.06)
			lp2 = lerpf(lp2, lp1, 0.08)
			var swell := 0.65 + 0.35 * sin(TAU * u)
			s = lp2 * swell * 0.95
		elif kind == "forest":
			lp1 = lerpf(lp1, raw, 0.10)
			s = lp1 * 0.22
			# Two gentle stylized bird chirps inside the seamless loop
			if u > 0.18 and u < 0.28:
				var cu := (u - 0.18) / 0.10
				s += sin(TAU * (1850.0 + sin(cu * PI) * 620.0) * t) * sin(cu * PI) * 0.18
			elif u > 0.64 and u < 0.72:
				var cu2 := (u - 0.64) / 0.08
				s += sin(TAU * (2200.0 - cu2 * 480.0) * t) * sin(cu2 * PI) * 0.14
		else:
			lp1 = lerpf(lp1, raw, 0.22)
			var flow := 0.72 + 0.28 * sin(TAU * u * 2.0)
			s = lp1 * flow * 0.55
		# Smooth loop seam crossfade at edges
		var edge := 1.0
		if u < 0.04:
			edge = u / 0.04
		elif u > 0.96:
			edge = (1.0 - u) / 0.04
		buf[i] = clampf(s * edge, -1.0, 1.0)
	return _pack_wav(buf, true)
