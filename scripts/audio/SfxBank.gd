class_name SfxBank
extends RefCounted

## Original sound effects synthesised in code (no audio files, no licences).
## Each sound is built once as a 16-bit mono AudioStreamWAV.

const RATE: int = 22050
static var _cache: Dictionary = {}

const NAMES: Array[String] = ["thud", "swing", "hit", "arrow", "kill", "horn", "win", "lose", "click", "coin"]


static func get_stream(name: String) -> AudioStreamWAV:
	if not _cache.has(name):
		_cache[name] = _make(_synth(name))
	return _cache[name] as AudioStreamWAV


static func _make(samples: PackedFloat32Array) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i: int in range(samples.size()):
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.stereo = false
	stream.data = bytes
	return stream


static func _buffer(seconds: float) -> PackedFloat32Array:
	var samples := PackedFloat32Array()
	samples.resize(int(seconds * float(RATE)))
	return samples


## Soft attack and exponential decay.
static func _envelope(t: float, length: float, attack: float = 0.005, decay: float = 5.0) -> float:
	var rise: float = clampf(t / maxf(0.0001, attack), 0.0, 1.0)
	return rise * exp(-decay * t / maxf(0.0001, length))


static func _tone(samples: PackedFloat32Array, start: float, length: float, f0: float, f1: float, volume: float, wave: int = 0) -> void:
	var first: int = int(start * float(RATE))
	var count: int = int(length * float(RATE))
	var phase: float = 0.0
	for i: int in range(count):
		if first + i >= samples.size():
			break
		var t: float = float(i) / float(RATE)
		var frequency: float = lerpf(f0, f1, t / length)
		phase += frequency / float(RATE)
		var value: float = sin(phase * TAU)
		if wave == 1:
			value = signf(value) * 0.6 + value * 0.4
		elif wave == 2:
			value = 2.0 * absf(2.0 * fposmod(phase, 1.0) - 1.0) - 1.0
		samples[first + i] += value * volume * _envelope(t, length)


static func _noise(samples: PackedFloat32Array, start: float, length: float, volume: float, brightness: float, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var first: int = int(start * float(RATE))
	var count: int = int(length * float(RATE))
	var last: float = 0.0
	for i: int in range(count):
		if first + i >= samples.size():
			break
		var t: float = float(i) / float(RATE)
		last = lerpf(last, rng.randf_range(-1.0, 1.0), brightness)
		var shape: float = sin(PI * clampf(t / length, 0.0, 1.0))
		samples[first + i] += last * volume * shape


static func _synth(name: String) -> PackedFloat32Array:
	var s: PackedFloat32Array
	match name:
		"thud":
			s = _buffer(0.3)
			_tone(s, 0.0, 0.28, 95.0, 48.0, 0.9)
			_noise(s, 0.0, 0.05, 0.35, 0.5, 11)
		"swing":
			s = _buffer(0.22)
			_noise(s, 0.0, 0.2, 0.45, 0.18, 21)
		"hit":
			s = _buffer(0.2)
			_tone(s, 0.0, 0.16, 170.0, 70.0, 0.7)
			_noise(s, 0.0, 0.07, 0.5, 0.6, 31)
		"arrow":
			s = _buffer(0.28)
			_noise(s, 0.0, 0.2, 0.3, 0.35, 41)
			_tone(s, 0.0, 0.18, 1100.0, 420.0, 0.18)
		"kill":
			s = _buffer(0.4)
			_tone(s, 0.0, 0.35, 320.0, 70.0, 0.7, 2)
			_noise(s, 0.0, 0.08, 0.3, 0.4, 51)
		"horn":
			s = _buffer(1.1)
			_tone(s, 0.0, 0.5, 196.0, 190.0, 0.55, 1)
			_tone(s, 0.45, 0.6, 147.0, 140.0, 0.6, 1)
		"win":
			s = _buffer(1.4)
			for i: int in range(4):
				_tone(s, float(i) * 0.22, 0.6, [261.6, 329.6, 392.0, 523.3][i], [261.6, 329.6, 392.0, 523.3][i], 0.4, 2)
		"lose":
			s = _buffer(1.5)
			for i: int in range(3):
				_tone(s, float(i) * 0.35, 0.8, [392.0, 311.1, 196.0][i], [380.0, 300.0, 185.0][i], 0.45, 2)
		"coin":
			s = _buffer(0.3)
			_tone(s, 0.0, 0.1, 988.0, 988.0, 0.35)
			_tone(s, 0.07, 0.2, 1318.0, 1318.0, 0.35)
		_:
			s = _buffer(0.08)
			_tone(s, 0.0, 0.06, 1300.0, 900.0, 0.4)
	return s
