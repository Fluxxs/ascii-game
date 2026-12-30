extends Node
## Sound hooks. A file at res://audio/<hook>.ogg (or .wav) overrides the synthesized placeholder.

const RATE := 22050
const VOICES := 12

## hook: [wave, start_hz, end_hz, seconds, volume, noise_mix, min_interval_ms]
const SFX := {
	"rifle": ["square", 420.0, 120.0, 0.07, 0.22, 0.5, 60],
	"shotgun": ["square", 200.0, 50.0, 0.18, 0.4, 0.8, 90],
	"minigun": ["square", 520.0, 180.0, 0.04, 0.16, 0.6, 55],
	"rpg": ["saw", 160.0, 60.0, 0.30, 0.35, 0.6, 90],
	"plasma": ["sine", 900.0, 200.0, 0.16, 0.3, 0.0, 80],
	"rail": ["saw", 1800.0, 80.0, 0.35, 0.35, 0.2, 90],
	"ice": ["sine", 1200.0, 1700.0, 0.14, 0.22, 0.15, 90],
	"hit": ["square", 300.0, 150.0, 0.04, 0.14, 0.7, 45],
	"crit": ["square", 700.0, 250.0, 0.08, 0.25, 0.4, 70],
	"enemy_die": ["saw", 240.0, 40.0, 0.16, 0.22, 0.6, 50],
	"spit": ["sine", 260.0, 500.0, 0.14, 0.2, 0.3, 150],
	"explosion": ["sine", 110.0, 28.0, 0.55, 0.6, 0.8, 90],
	"hurt": ["saw", 180.0, 70.0, 0.22, 0.45, 0.35, 250],
	"pickup": ["sine", 880.0, 1320.0, 0.07, 0.18, 0.0, 40],
	"coin": ["square", 1100.0, 1650.0, 0.10, 0.14, 0.0, 60],
	"heal": ["sine", 440.0, 880.0, 0.25, 0.3, 0.0, 100],
	"levelup": ["square", 440.0, 1320.0, 0.45, 0.25, 0.0, 200],
	"chest": ["square", 330.0, 990.0, 0.6, 0.3, 0.0, 200],
	"boss": ["saw", 70.0, 45.0, 1.4, 0.55, 0.25, 500],
	"ui": ["sine", 660.0, 660.0, 0.05, 0.2, 0.0, 40],
	"die": ["saw", 330.0, 30.0, 1.2, 0.5, 0.2, 500],
}

var _streams := {}
var _players: Array[AudioStreamPlayer] = []
var _last := {}
var _next := 0
var _music: AudioStreamPlayer
var _ambient: AudioStreamPlayer
var _loops := {}
var enabled := true

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	enabled = DisplayServer.get_name() != "headless"
	if not enabled:
		return
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	_music = AudioStreamPlayer.new()
	_ambient = AudioStreamPlayer.new()
	add_child(_music)
	add_child(_ambient)
	for hook in SFX:
		_streams[hook] = _load_or(hook, _synth.bind(hook))

func _load_or(hook: String, fallback: Callable) -> AudioStream:
	for ext in ["ogg", "wav"]:
		var path := "res://audio/%s.%s" % [hook, ext]
		if ResourceLoader.exists(path):
			return load(path)
	return fallback.call()

func _wav(samples: PackedByteArray, loop: bool) -> AudioStreamWAV:
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = samples
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = samples.size() / 2
	return w

func _synth(hook: String) -> AudioStream:
	var d: Array = SFX[hook]
	var n := int(float(d[3]) * RATE)
	var out := PackedByteArray()
	out.resize(n * 2)
	var phase := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(hook)
	var held := 0.0
	for i in n:
		var t := float(i) / n
		phase = fmod(phase + lerpf(d[1], d[2], t) / RATE, 1.0)
		var s := 0.0
		match d[0]:
			"square": s = 0.6 if phase < 0.5 else -0.6
			"saw": s = phase * 2.0 - 1.0
			_: s = sin(phase * TAU)
		if i % 3 == 0:
			held = rng.randf_range(-1.0, 1.0)
		s = lerpf(s, held, d[5])
		var env := (1.0 - t) * (1.0 - t) * minf(1.0, i / 80.0)
		out.encode_s16(i * 2, int(clampf(s * env * float(d[4]), -1.0, 1.0) * 32767.0))
	return _wav(out, false)

## Seamless looping pad / arpeggio built from the planet's root note.
func _synth_loop(root: float, music: bool) -> AudioStreamWAV:
	var seconds := 8.0 if music else 4.0
	var n := int(seconds * RATE)
	var out := PackedByteArray()
	out.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(root * 10)
	var scale := [1.0, 1.1892, 1.3348, 1.4983, 1.7818, 2.0]
	var notes := []
	for i in 32:
		notes.append(root * 2.0 * float(scale[rng.randi() % scale.size()]))
	var low := 0.0
	for i in n:
		var t := float(i) / RATE
		var s := 0.0
		if music:
			var step := int(t * 4.0) % 32
			var lt := fmod(t * 4.0, 1.0)
			s = sin(t * TAU * float(notes[step])) * exp(-lt * 4.0) * minf(1.0, lt * 40.0) * 0.16
			var beat := fmod(t * 2.0, 1.0)
			s += sin(beat * 0.5 * TAU * 55.0 * exp(-beat * 3.0)) * exp(-beat * 9.0) * 0.3
			# whole cycles per loop keeps the drone click free
			var drone := roundf(root * 0.5 * seconds) / seconds
			s += sin(t * TAU * drone) * 0.12
		else:
			low = lerpf(low, rng.randf_range(-1.0, 1.0), 0.02)
			var swell := 0.55 + 0.45 * sin(t / seconds * TAU)
			s = low * swell * 0.7 * minf(1.0, minf(t * 8.0, (seconds - t) * 8.0))
		out.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 32767.0))
	return _wav(out, true)

func play(hook: String, pitch := 1.0) -> void:
	if not enabled or not _streams.has(hook):
		return
	var now := Time.get_ticks_msec()
	if now - int(_last.get(hook, -10000)) < int(SFX[hook][6]):
		return
	_last[hook] = now
	var vol := float(Save.setting("master")) * float(Save.setting("sfx"))
	if vol <= 0.001:
		return
	var p := _players[_next]
	_next = (_next + 1) % VOICES
	p.stream = _streams[hook]
	p.volume_db = linear_to_db(vol)
	p.pitch_scale = pitch * randf_range(0.94, 1.06)
	p.play()

func play_environment(planet_id: String, root_hz: float) -> void:
	if not enabled:
		return
	if not _loops.has(planet_id):
		_loops[planet_id] = [
			_load_or("music_" + planet_id, _synth_loop.bind(root_hz, true)),
			_load_or("ambient_" + planet_id, _synth_loop.bind(root_hz, false)),
		]
	if _music.stream != _loops[planet_id][0]:
		_music.stream = _loops[planet_id][0]
		_ambient.stream = _loops[planet_id][1]
		_music.play()
		_ambient.play()
	update_volumes()

func update_volumes() -> void:
	if not enabled:
		return
	var m := float(Save.setting("master")) * float(Save.setting("music"))
	_music.volume_db = linear_to_db(maxf(m * 0.7, 0.0001))
	_ambient.volume_db = linear_to_db(maxf(float(Save.setting("master")) * float(Save.setting("sfx")) * 0.5, 0.0001))
