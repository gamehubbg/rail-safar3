class_name RailSound
extends Node
## All sounds are generated at startup; no audio files.

const RATE: int = 22050
var engine: AudioStreamPlayer
var turbo: AudioStreamPlayer
var horn: AudioStreamPlayer
var far_horn: AudioStreamPlayer
var clack: AudioStreamPlayer
var chime: AudioStreamPlayer
var bell: AudioStreamPlayer
var bridge: AudioStreamPlayer
var passing: AudioStreamPlayer
var moo: AudioStreamPlayer
var crowd: AudioStreamPlayer
var travelled: float = 0.0

func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	# Diesel engine: firing thumps over a low growl. Two seconds, whole cycles, so it loops cleanly.
	var low: Array = [0.0]
	engine = _player(_wave(2.0, func(t: float) -> float:
		low[0] = lerpf(low[0], rng.randf_range(-1.0, 1.0), 0.06)
		var thump: float = pow(0.5 + 0.5 * sin(TAU * 14.0 * t), 3.0)
		var growl: float = sin(TAU * 42.0 * t) * 0.35 + sin(TAU * 63.0 * t) * 0.2 + sin(TAU * 126.0 * t) * 0.1
		return growl * (0.65 + 0.35 * thump) + low[0] * (0.5 + 1.6 * thump) * 0.45, true), -12.0)
	turbo = _player(_wave(1.0, func(t: float) -> float:
		return (sin(TAU * 620.0 * t) + sin(TAU * 931.0 * t) * 0.4) * 0.18 + rng.randf_range(-0.04, 0.04), true), -40.0)
	horn = _player(_wave(1.6, func(t: float) -> float:
		return _air_horn(t, 1.6, [311.0, 370.0, 466.0])), -3.0)
	far_horn = _player(_wave(1.8, func(t: float) -> float:
		return _air_horn(t, 1.8, [277.0, 349.0])), -12.0)
	clack = _player(_wave(0.42, func(t: float) -> float:
		var hit: float = 0.0
		for at in [0.0, 0.1, 0.24, 0.34]: # two bogies crossing a rail joint
			if t >= at:
				hit += exp(-(t - at) * 60.0)
		return (rng.randf_range(-1.0, 1.0) * 0.45 + sin(TAU * 110.0 * t) * 0.7) * hit * 0.45), -9.0)
	chime = _player(_wave(1.2, func(t: float) -> float:
		var note: float = 659.0 if t < 0.35 else (523.0 if t < 0.7 else 784.0)
		return sin(TAU * note * t) * 0.35 * minf((1.2 - t) * 3.0, 1.0)), -8.0)
	bell = _player(_wave(0.5, func(t: float) -> float:
		return (sin(TAU * 880.0 * t) + sin(TAU * 1320.0 * t) * 0.5) * exp(-t * 9.0) * 0.4, true), -14.0)
	# Steel bridge: a hollow roar with clanging girders.
	var deep: Array = [0.0]
	bridge = _player(_wave(2.0, func(t: float) -> float:
		deep[0] = lerpf(deep[0], rng.randf_range(-1.0, 1.0), 0.035)
		var beat: float = fmod(t, 0.25)
		var clang: float = exp(-beat * 22.0) * (sin(TAU * 196.0 * t) * 0.25 + sin(TAU * 292.0 * t) * 0.15)
		return deep[0] * 2.2 + sin(TAU * 55.0 * t) * 0.25 + clang, true), -40.0)
	# Another train going by: rushing air and rapid wheel beats.
	var air: Array = [0.0]
	passing = _player(_wave(2.0, func(t: float) -> float:
		air[0] = lerpf(air[0], rng.randf_range(-1.0, 1.0), 0.25)
		var beat: float = fmod(t, 0.2)
		var wheels: float = exp(-beat * 40.0) + (exp(-(beat - 0.07) * 40.0) if beat > 0.07 else 0.0)
		return air[0] * 0.55 + wheels * rng.randf_range(-0.5, 0.5), true), -40.0)
	moo = _player(_wave(1.4, func(t: float) -> float:
		var pitch: float = 150.0 - t * 35.0
		var shape: float = minf(t * 6.0, 1.0) * minf((1.4 - t) * 3.0, 1.0)
		return (sin(TAU * pitch * t) + sin(TAU * pitch * 2.0 * t) * 0.5 + sin(TAU * pitch * 3.0 * t) * 0.25) * 0.3 * shape), -6.0)

func crowd_on(on: bool) -> void:
	if crowd == null: # a murmur of many voices
		var rng := RandomNumberGenerator.new()
		rng.seed = 11
		var state: Array = [0.0, 0.0]
		crowd = _player(_wave(3.0, func(t: float) -> float:
			state[0] = lerpf(state[0], rng.randf_range(-1.0, 1.0), 0.18)
			state[1] = lerpf(state[1], state[0], 0.18)
			var swell: float = 0.6 + 0.25 * sin(TAU * 2.0 * t) + 0.15 * sin(TAU * 5.0 * t + 1.0)
			return (state[0] - state[1]) * 1.6 * swell, true), -12.0)
	_loop(crowd, on)

func _air_horn(t: float, seconds: float, notes: Array) -> float:
	var envelope: float = minf(t * 9.0, 1.0) * minf((seconds - t) * 4.0, 1.0)
	var tone: float = 0.0
	for f in notes:
		for harmonic in range(1, 5):
			tone += sin(TAU * f * harmonic * t) / harmonic
	return clampf(tone * 0.2, -0.85, 0.85) * envelope

func _wave(seconds: float, sample: Callable, loop: bool = false) -> AudioStreamWAV:
	var count: int = int(seconds * RATE)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in range(count):
		data.encode_s16(i * 2, int(clampf(sample.call(i / float(RATE)), -1.0, 1.0) * 32767.0))
	if loop: # ease the end into the start so the repeat does not tick
		for i in range(400):
			var at: int = (count - 400 + i) * 2
			data.encode_s16(at, int(lerpf(data.decode_s16(at), data.decode_s16(0), i / 399.0)))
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

func _loop(player: AudioStreamPlayer, on: bool) -> void:
	if on and not player.playing:
		player.play()
	elif not on and player.playing:
		player.stop()

func update(train: TrainController, delta: float) -> void:
	_loop(engine, train.active)
	_loop(turbo, train.active)
	if not train.active:
		bridge.stop()
		passing.stop()
		return
	var load_level: float = train.throttle / 5.0
	engine.pitch_scale = 0.8 + load_level * 0.5 + train.speed * 0.006
	engine.volume_db = -14.0 + load_level * 8.0
	turbo.pitch_scale = 0.7 + load_level * 0.5 + train.speed * 0.01
	turbo.volume_db = lerpf(-42.0, -22.0, load_level)
	travelled += train.speed * delta
	if travelled >= 13.0:
		travelled = 0.0
		clack.pitch_scale = 0.85 + train.speed * 0.01
		clack.play()

## on_bridge: any part of the train is on it. near: 0 (no other train) to 1 (alongside).
func ambience(speed: float, on_bridge: bool, near: float) -> void:
	_loop(bridge, on_bridge and speed > 0.5)
	bridge.volume_db = linear_to_db(clampf(speed / 14.0, 0.05, 1.0)) - 4.0
	bridge.pitch_scale = 0.8 + speed * 0.012
	_loop(passing, near > 0.02)
	passing.volume_db = linear_to_db(maxf(near, 0.02)) - 5.0

func ring(on: bool) -> void:
	_loop(bell, on)
