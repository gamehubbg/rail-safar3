class_name RailSound
extends Node
## All sounds are generated at startup; no audio files.

const RATE: int = 22050
var engine: AudioStreamPlayer
var horn: AudioStreamPlayer
var clack: AudioStreamPlayer
var chime: AudioStreamPlayer
var bell: AudioStreamPlayer
var travelled: float = 0.0

func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var state: Array = [0.0]
	engine = _player(_wave(1.0, func(t: float) -> float:
		state[0] = lerpf(state[0], rng.randf_range(-1.0, 1.0), 0.09)
		var throb: float = 0.75 + 0.25 * sin(TAU * 12.0 * t)
		return (sin(TAU * 48.0 * t) * 0.45 + sin(TAU * 96.0 * t) * 0.2 + state[0] * 0.7) * throb * 0.45, true), -12.0)
	horn = _player(_wave(1.4, func(t: float) -> float:
		var envelope: float = minf(t * 14.0, 1.0) * minf((1.4 - t) * 5.0, 1.0)
		var tone: float = 0.0
		for f in [311.0, 370.0, 466.0]:
			tone += sin(TAU * f * t) + sin(TAU * f * 2.0 * t) * 0.35
		return tone * 0.13 * envelope), -4.0)
	clack = _player(_wave(0.3, func(t: float) -> float:
		var hit: float = exp(-t * 55.0) + (exp(-(t - 0.13) * 55.0) if t > 0.13 else 0.0)
		return (rng.randf_range(-1.0, 1.0) * 0.5 + sin(TAU * 130.0 * t)) * hit * 0.5), -9.0)
	chime = _player(_wave(1.2, func(t: float) -> float:
		var note: float = 659.0 if t < 0.35 else (523.0 if t < 0.7 else 784.0)
		return sin(TAU * note * t) * 0.35 * minf((1.2 - t) * 3.0, 1.0)), -8.0)

func _wave(seconds: float, sample: Callable, loop: bool = false) -> AudioStreamWAV:
	var count: int = int(seconds * RATE)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in range(count):
		data.encode_s16(i * 2, int(clampf(sample.call(i / float(RATE)), -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.mix_rate = RATE
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.data = data
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = count
	return wav

func _player(stream: AudioStreamWAV, volume: float) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = volume
	add_child(player)
	return player

func update(train: TrainController, delta: float) -> void:
	if not train.active:
		engine.stop()
		return
	if not engine.playing:
		engine.play()
	var load_level: float = train.throttle / 5.0
	engine.pitch_scale = 0.75 + load_level * 0.55 + train.speed * 0.008
	engine.volume_db = -16.0 + load_level * 8.0
	travelled += train.speed * delta
	if travelled >= 13.0:
		travelled = 0.0
		clack.pitch_scale = 0.85 + train.speed * 0.01
		clack.play()

func ring(on: bool) -> void:
	if bell == null:
		bell = _player(_wave(0.5, func(t: float) -> float:
			return (sin(TAU * 880.0 * t) + sin(TAU * 1320.0 * t) * 0.5) * exp(-t * 9.0) * 0.4, true), -14.0)
	if on and not bell.playing:
		bell.play()
	elif not on and bell.playing:
		bell.stop()
