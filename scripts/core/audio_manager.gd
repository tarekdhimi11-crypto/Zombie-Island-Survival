extends Node
## Offline audio system: procedural ambience/SFX (zero external assets) plus
## optional recorded English dialogue files in res://audio/voice/<line_id>.ogg.
## Autoload: AudioManager.

const SAMPLE_RATE := 22050
const VOICE_DIR := "res://audio/voice/"

var _cache: Dictionary = {}  # sound_id -> AudioStreamWAV
var _players: Array[AudioStreamPlayer] = []
var _ambience: AudioStreamPlayer
var _music: AudioStreamPlayer
var _voice: AudioStreamPlayer
var _settings: Node = null
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_ambience = AudioStreamPlayer.new()
	_ambience.name = "Ambience"
	_ambience.bus = "Master"
	add_child(_ambience)
	_music = AudioStreamPlayer.new()
	_music.name = "Music"
	add_child(_music)
	_voice = AudioStreamPlayer.new()
	_voice.name = "Voice"
	add_child(_voice)
	for i in range(6):
		var player := AudioStreamPlayer.new()
		player.name = "SfxPool%d" % i
		add_child(player)
		_players.append(player)
	apply_settings()
	play_ambience()


func apply_settings() -> void:
	if _ambience == null:
		return
	_settings = get_node_or_null("/root/SettingsManager")
	if _settings == null:
		return
	var master := float(_settings.master_volume)
	_ambience.volume_db = linear_to_db(maxf(master * 0.35, 0.001))
	_music.volume_db = linear_to_db(maxf(master * float(_settings.music_volume) * 0.5, 0.001))
	_voice.volume_db = linear_to_db(maxf(master * float(_settings.voice_volume), 0.001))
	for player in _players:
		player.volume_db = linear_to_db(maxf(master * float(_settings.sfx_volume) * 0.7, 0.001))


func play_ambience() -> void:
	_ambience.stream = _get_stream(&"wind_ambience")
	_ambience.play()
	_music.stream = _get_stream(&"cinematic_drone")
	_music.play()


func play_sfx(sound_id: StringName, pitch: float = 1.0) -> void:
	var player := _get_free_player()
	if player == null:
		return
	player.stream = _get_stream(sound_id)
	if player.stream == null:
		return
	player.pitch_scale = pitch
	player.play()


func play_voice_line(line_id: StringName) -> bool:
	var path := "%s%s.ogg" % [VOICE_DIR, String(line_id)]
	if not ResourceLoader.exists(path):
		path = "%s%s.wav" % [VOICE_DIR, String(line_id)]
	if not ResourceLoader.exists(path):
		return false
	var stream := load(path) as AudioStream
	if stream == null:
		return false
	_voice.stream = stream
	_voice.play()
	return true


func stop_voice() -> void:
	_voice.stop()


func _get_free_player() -> AudioStreamPlayer:
	for player in _players:
		if not player.playing:
			return player
	return _players[0]


func _get_stream(sound_id: StringName) -> AudioStreamWAV:
	if _cache.has(sound_id):
		return _cache[sound_id]
	var stream: AudioStreamWAV
	match sound_id:
		&"wind_ambience":
			stream = _make_wind(2.0 if OS.has_feature("mobile") else 4.0, true)
		&"cinematic_drone":
			stream = _make_drone(4.0 if OS.has_feature("mobile") else 8.0, true)
		&"gunshot":
			stream = _make_gunshot(0.28, 1100.0, 130.0)
		&"rifle_shot":
			stream = _make_gunshot(0.38, 700.0, 95.0)
		&"reload":
			stream = _make_clicks(0.55, 4, 520.0)
		&"melee":
			stream = _make_noise_burst(0.18, 0.45, 420.0, 0.6)
		&"footstep":
			stream = _make_noise_burst(0.09, 0.35, 260.0, 0.5)
		&"zombie_groan":
			stream = _make_groan(0.9)
		&"zombie_hit":
			stream = _make_noise_burst(0.16, 0.5, 220.0, 0.7)
		&"door":
			stream = _make_creak(0.65)
		&"pickup":
			stream = _make_tone(0.22, 620.0, 880.0)
		&"ui_click":
			stream = _make_tone(0.08, 420.0, 520.0)
		&"hurt":
			stream = _make_tone(0.26, 210.0, 110.0)
		&"bridge_collapse":
			stream = _make_noise_burst(1.5, 0.85, 120.0, 1.0)
		&"suv_engine":
			stream = _make_drone(1.6, false)
		_:
			stream = _make_tone(0.1, 440.0, 440.0)
	_cache[sound_id] = stream
	return stream


func _new_wav(frames: int, loop: bool) -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.stereo = false
	var data := PackedByteArray()
	data.resize(frames * 2)
	if loop:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = frames
	stream.data = data
	return stream


## Encodes float samples into the stream. IMPORTANT: samples are encoded
## into a LOCAL PackedByteArray which is then assigned to `stream.data`.
## Writing via `stream.data.encode_s16(...)` mutates a copy-on-write
## temporary and silently loses every sample — all procedural audio was
## silence on Godot 4.4 (verified by probe).
func _encode_samples(stream: AudioStreamWAV, values: PackedFloat32Array) -> void:
	var data := PackedByteArray()
	data.resize(values.size() * 2)
	for i in range(values.size()):
		data.encode_s16(i * 2, clampi(int(values[i] * 30000.0), -32767, 32767))
	stream.data = data


## Gunshot: initial crack transient + low-passed noise body + sine thump,
## peak-normalised so shots cut through ambience on phone speakers.
func _make_gunshot(seconds: float, cutoff: float, thump_hz: float) -> AudioStreamWAV:
	var frames := int(seconds * SAMPLE_RATE)
	var stream := _new_wav(frames, false)
	var values := PackedFloat32Array()
	values.resize(frames)
	var rng := RandomNumberGenerator.new()
	rng.seed = 12345
	var lp := 0.0
	var alpha := clampf(cutoff / float(SAMPLE_RATE), 0.02, 0.6)
	var peak := 0.0
	for i in range(frames):
		var t := float(i) / float(SAMPLE_RATE)
		var noise := rng.randf_range(-1.0, 1.0)
		lp += alpha * (noise - lp)
		var env := exp(-t * 26.0)
		var crack := 1.0 if i < 90 else 0.0
		var thump := sin(TAU * thump_hz * t) * exp(-t * 16.0) * 0.8
		var v := lp * env * 1.6 + crack * noise * 0.9 + thump
		values[i] = v
		peak = maxf(peak, absf(v))
	var gain := 0.62 / maxf(peak, 0.001)
	for i in range(frames):
		values[i] *= gain
	_encode_samples(stream, values)
	return stream


func _make_wind(seconds: float, loop: bool) -> AudioStreamWAV:
	var frames := int(seconds * SAMPLE_RATE)
	# Generate a short tail past the loop point and crossfade it into the
	# head, so the wrap is continuous. Without this the low-pass state
	# reset at every loop boundary as an audible click/zap (every 2 s on
	# mobile, where the ambience loop is 2 s long).
	var fade_frames: int = int(0.3 * SAMPLE_RATE) if loop else 0
	var total := frames + fade_frames
	var stream := _new_wav(frames, loop)
	var values := PackedFloat32Array()
	values.resize(total)
	var low := 0.0
	for i in range(total):
		var t := float(i) / SAMPLE_RATE
		var white := _rng.randf_range(-1.0, 1.0)
		low = lerpf(low, white, 0.02)
		var gust := 0.55 + 0.45 * sin(t * 0.9) * sin(t * 0.23 + 1.1)
		values[i] = low * 1.6 * gust
	if loop:
		for i in range(fade_frames):
			var w := float(i) / float(maxi(fade_frames, 1))
			values[i] = lerpf(values[frames + i], values[i], w)
		values.resize(frames)
	_encode_samples(stream, values)
	return stream


func _make_drone(seconds: float, loop: bool) -> AudioStreamWAV:
	var frames := int(seconds * SAMPLE_RATE)
	var stream := _new_wav(frames, loop)
	# Loop-seamless: quantize every oscillator (and the FM wobble) to an
	# integer number of cycles per loop. Non-integer cycles made the phase
	# jump at the wrap point and click every loop (4 s on mobile).
	var f1 := _loop_freq(55.0, seconds, loop)
	var f2 := _loop_freq(82.4, seconds, loop)
	var f3 := _loop_freq(110.0, seconds, loop)
	var values := PackedFloat32Array()
	values.resize(frames)
	for i in range(frames):
		var t := float(i) / SAMPLE_RATE
		var value := sin(t * TAU * f1) * 0.32 + sin(t * TAU * f2) * 0.16
		var wobble: float = sin(TAU * 2.0 * t / seconds) if loop else sin(t * 0.4)
		value += sin(t * TAU * f3 + wobble) * 0.09
		var fade := 1.0
		if not loop:
			fade = minf(1.0, t * 4.0) * minf(1.0, (seconds - t) * 4.0)
		values[i] = value * fade
	_encode_samples(stream, values)
	return stream


func _loop_freq(freq: float, seconds: float, loop: bool) -> float:
	if not loop:
		return freq
	return maxf(1.0, roundf(freq * seconds)) / seconds


func _make_noise_burst(seconds: float, decay: float, cutoff: float, gain: float) -> AudioStreamWAV:
	var frames := int(seconds * SAMPLE_RATE)
	var stream := _new_wav(frames, false)
	var values := PackedFloat32Array()
	values.resize(frames)
	var filtered := 0.0
	var alpha := clampf(cutoff / float(SAMPLE_RATE), 0.01, 0.9)
	for i in range(frames):
		var t := float(i) / SAMPLE_RATE
		filtered = lerpf(filtered, _rng.randf_range(-1.0, 1.0), alpha)
		var env := pow(maxf(0.0, 1.0 - t / seconds), decay * 3.0)
		values[i] = filtered * env * gain
	_encode_samples(stream, values)
	return stream


func _make_clicks(seconds: float, count: int, freq: float) -> AudioStreamWAV:
	var frames := int(seconds * SAMPLE_RATE)
	var stream := _new_wav(frames, false)
	var values := PackedFloat32Array()
	values.resize(frames)
	for i in range(frames):
		var t := float(i) / SAMPLE_RATE
		var pulse := fposmod(t / seconds * float(count), 1.0)
		var env := exp(-pulse * 22.0) * minf(1.0, pulse * 60.0)
		var noise := _rng.randf_range(-1.0, 1.0)
		values[i] = (sin(t * TAU * freq) * 0.6 + noise * 0.4) * env * 0.5
	_encode_samples(stream, values)
	return stream


func _make_groan(seconds: float) -> AudioStreamWAV:
	var frames := int(seconds * SAMPLE_RATE)
	var stream := _new_wav(frames, false)
	var values := PackedFloat32Array()
	values.resize(frames)
	# Integrate the oscillator phase: evaluating sin(TAU * f(t) * t) with a
	# time-varying f produces phase jumps (audible crackle). Noise breath
	# is smoothed through a one-pole filter instead of per-sample white.
	var phase := 0.0
	var noise_state := 0.0
	for i in range(frames):
		var t := float(i) / SAMPLE_RATE
		var base := 88.0 + 18.0 * sin(t * 7.0) - 22.0 * (t / seconds)
		phase += TAU * base / SAMPLE_RATE
		noise_state = lerpf(noise_state, _rng.randf_range(-1.0, 1.0), 0.08)
		var env := sin(PI * t / seconds)
		var value := sin(phase) * 0.5 + sin(phase * 1.98) * 0.22 + noise_state * 0.10
		values[i] = value * env * 0.7
	_encode_samples(stream, values)
	return stream


func _make_creak(seconds: float) -> AudioStreamWAV:
	var frames := int(seconds * SAMPLE_RATE)
	var stream := _new_wav(frames, false)
	var values := PackedFloat32Array()
	values.resize(frames)
	# Integrated phase with a smoothed frequency track (the previous
	# per-sample random frequency inside sin(f * t) was pure crackle).
	var phase := 0.0
	var freq_smooth := 220.0
	for i in range(frames):
		var t := float(i) / SAMPLE_RATE
		var target := 220.0 + 140.0 * sin(t * 11.0) + _rng.randf_range(-24.0, 24.0)
		freq_smooth = lerpf(freq_smooth, target, 0.01)
		phase += TAU * freq_smooth / SAMPLE_RATE
		var env := sin(PI * t / seconds)
		values[i] = sin(phase) * env * 0.35
	_encode_samples(stream, values)
	return stream


func _make_tone(seconds: float, start_freq: float, end_freq: float) -> AudioStreamWAV:
	var frames := int(seconds * SAMPLE_RATE)
	var stream := _new_wav(frames, false)
	var values := PackedFloat32Array()
	values.resize(frames)
	var phase := 0.0
	for i in range(frames):
		var t := float(i) / SAMPLE_RATE
		var freq := lerpf(start_freq, end_freq, t / seconds)
		phase += TAU * freq / SAMPLE_RATE
		var env := minf(1.0, t * 30.0) * pow(maxf(0.0, 1.0 - t / seconds), 1.5)
		values[i] = sin(phase) * env * 0.5
	_encode_samples(stream, values)
	return stream
