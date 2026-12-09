extends Node
## Procedural Web & Desktop-Safe Audio Synthesizer (Per-Act Music Themes + Combat SFX).
## Uses lightweight AudioStreamWAV buffers generated in-memory so zero external audio files are required,
## and works identically on macOS, Windows, and single-threaded Safari/Chrome/Firefox Web exports!

const SAMPLE_RATE := 22050
var muted: bool = false
var _sfx_cache: Dictionary = {}
var _bgm_timer: float = 0.0
var _bgm_step: int = 0
var _bgm_theme: String = "hub"
var _players: Array[AudioStreamPlayer] = []
var _player_idx: int = 0

const THEME_CONFIGS: Dictionary = {
	"hub": {"notes": [293.66, 369.99, 440.0, 587.33, 523.25, 440.0, 329.63, 440.0], "step_dur": 0.72, "wave": "sine", "vol": -18.0},
	"amon_hen": {"notes": [220.0, 261.63, 293.66, 329.63, 261.63, 220.0, 196.0, 246.94], "step_dur": 0.56, "wave": "triangle", "vol": -18.5},
	"weathertop": {"notes": [196.0, 233.08, 261.63, 293.66, 233.08, 196.0, 174.61, 207.65], "step_dur": 0.54, "wave": "sine", "vol": -18.0},
	"isengard": {"notes": [146.83, 146.83, 174.61, 164.81, 146.83, 220.0, 196.0, 164.81], "step_dur": 0.42, "wave": "triangle", "vol": -17.5},
	"mordor": {"notes": [110.0, 116.54, 146.83, 110.0, 130.81, 116.54, 98.0, 110.0], "step_dur": 0.36, "wave": "triangle", "vol": -17.0},
	"hobbit": {"notes": [392.0, 440.0, 493.88, 587.33, 493.88, 440.0, 392.0, 329.63], "step_dur": 0.58, "wave": "sine", "vol": -18.0},
	"boss": {"notes": [130.81, 155.56, 196.0, 185.0, 130.81, 155.56, 207.65, 196.0], "step_dur": 0.32, "wave": "triangle", "vol": -16.5},
}


func _ready() -> void:
	for i in range(12):
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_players.append(p)
	_prebake_sfx()


func _process(delta: float) -> void:
	if muted or _bgm_theme.is_empty():
		return
	_bgm_timer -= delta
	if _bgm_timer <= 0.0:
		_play_theme_note()


func set_theme(theme_name: String) -> void:
	if _bgm_theme == theme_name:
		return
	_bgm_theme = theme_name
	_bgm_step = 0
	_bgm_timer = 0.2


func toggle_mute() -> bool:
	muted = not muted
	var master_idx := AudioServer.get_bus_index("Master")
	if master_idx >= 0:
		AudioServer.set_bus_mute(master_idx, muted)
	return muted


func play_sfx(sfx_id: String, pitch_jitter: float = 0.06, volume_db: float = -6.0) -> void:
	if muted or not _sfx_cache.has(sfx_id):
		return
	var p := _players[_player_idx]
	_player_idx = (_player_idx + 1) % _players.size()
	p.stream = _sfx_cache[sfx_id]
	p.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	p.volume_db = volume_db
	p.play()


func _play_theme_note() -> void:
	var cfg: Dictionary = THEME_CONFIGS.get(_bgm_theme, THEME_CONFIGS["hub"])
	var notes: Array = cfg["notes"]
	var freq: float = float(notes[_bgm_step % notes.size()])
	_bgm_step += 1
	var step_dur: float = float(cfg["step_dur"])
	_bgm_timer = step_dur
	var wav := _make_tone_wav(freq, freq * 1.003, step_dur * 1.25, 0.13, String(cfg["wave"]))
	var p := _players[_player_idx]
	_player_idx = (_player_idx + 1) % _players.size()
	p.stream = wav
	p.pitch_scale = 1.0
	p.volume_db = float(cfg["vol"])
	p.play()


func _prebake_sfx() -> void:
	_sfx_cache["ui_click"] = _make_tone_wav(520.0, 760.0, 0.08, 0.28, "triangle")
	_sfx_cache["boon"] = _make_chord_wav([440.0, 554.37, 659.25, 880.0], 0.36, 0.26)
	_sfx_cache["slash"] = _make_sweep_noise_wav(460.0, 140.0, 0.14, 0.35)
	_sfx_cache["heavy_slash"] = _make_sweep_noise_wav(290.0, 75.0, 0.24, 0.45)
	_sfx_cache["bow"] = _make_tone_wav(780.0, 290.0, 0.12, 0.3, "triangle")
	_sfx_cache["beam"] = _make_sweep_noise_wav(920.0, 220.0, 0.38, 0.48)
	_sfx_cache["magic"] = _make_chord_wav([330.0, 495.0, 740.0], 0.32, 0.32)
	_sfx_cache["slam"] = _make_sweep_noise_wav(160.0, 38.0, 0.36, 0.55)
	_sfx_cache["dash"] = _make_sweep_noise_wav(380.0, 160.0, 0.11, 0.24)
	_sfx_cache["hit"] = _make_sweep_noise_wav(260.0, 95.0, 0.09, 0.34)
	_sfx_cache["crit"] = _make_chord_wav([620.0, 930.0, 1240.0], 0.18, 0.34)
	_sfx_cache["charge_ready"] = _make_tone_wav(660.0, 1180.0, 0.15, 0.28, "sine")
	_sfx_cache["pickup"] = _make_tone_wav(740.0, 1120.0, 0.11, 0.24, "sine")
	_sfx_cache["heal"] = _make_chord_wav([523.25, 659.25, 783.99], 0.32, 0.24)
	_sfx_cache["hurt"] = _make_sweep_noise_wav(180.0, 62.0, 0.18, 0.42)
	_sfx_cache["door_open"] = _make_chord_wav([293.66, 440.0, 587.33], 0.48, 0.26)
	_sfx_cache["barrel_boom"] = _make_sweep_noise_wav(190.0, 32.0, 0.42, 0.58)
	_sfx_cache["boss_roar"] = _make_sweep_noise_wav(140.0, 46.0, 0.55, 0.52)
	_sfx_cache["victory"] = _make_chord_wav([392.0, 493.88, 587.33, 783.99], 0.65, 0.32)
	_sfx_cache["defeat"] = _make_chord_wav([220.0, 261.63, 196.0], 0.65, 0.30)


func _make_tone_wav(f0: float, f1: float, dur: float, amp: float, wave: String) -> AudioStreamWAV:
	var frames := int(SAMPLE_RATE * dur)
	var data := PackedByteArray()
	data.resize(frames * 2)
	var phase := 0.0
	for i in range(frames):
		var t := float(i) / float(frames)
		var freq := lerpf(f0, f1, t)
		phase += TAU * freq / float(SAMPLE_RATE)
		var env := minf(1.0, t * 22.0) * pow(1.0 - t, 1.8)
		var s := sin(phase) if wave == "sine" else (2.0 / PI) * asin(sin(phase))
		var sample := int(clampf(s * env * amp, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, sample)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.data = data
	return wav


func _make_chord_wav(freqs: Array[float], dur: float, amp: float) -> AudioStreamWAV:
	var frames := int(SAMPLE_RATE * dur)
	var data := PackedByteArray()
	data.resize(frames * 2)
	for i in range(frames):
		var t := float(i) / float(frames)
		var env := minf(1.0, t * 18.0) * pow(1.0 - t, 1.5)
		var acc := 0.0
		for f in freqs:
			acc += sin(TAU * f * (float(i) / float(SAMPLE_RATE)))
		acc /= float(maxi(1, freqs.size()))
		var sample := int(clampf(acc * env * amp, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, sample)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.data = data
	return wav


func _make_sweep_noise_wav(f0: float, f1: float, dur: float, amp: float) -> AudioStreamWAV:
	var frames := int(SAMPLE_RATE * dur)
	var data := PackedByteArray()
	data.resize(frames * 2)
	var phase := 0.0
	for i in range(frames):
		var t := float(i) / float(frames)
		var freq := lerpf(f0, f1, t)
		phase += TAU * freq / float(SAMPLE_RATE)
		var env := minf(1.0, t * 35.0) * pow(1.0 - t, 2.0)
		var tone := sin(phase) * 0.65
		var noise := randf_range(-1.0, 1.0) * 0.35
		var sample := int(clampf((tone + noise) * env * amp, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, sample)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.data = data
	return wav
