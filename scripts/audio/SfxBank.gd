class_name SfxBank
extends RefCounted

## Original sound effects synthesised in code (no audio files, no licences).
## Each sound is built once as a 16-bit mono AudioStreamWAV.

const RATE: int = 22050
static var _cache: Dictionary = {}

const NAMES: Array[String] = ["chop", "thud", "swing", "hit", "arrow", "kill", "clash", "stab", "shield", "twang", "grunt", "cry", "warcry", "horn", "win", "lose", "click", "coin", "bird", "bird2", "wave", "wind", "bell", "door", "munch", "gulp", "snore", "bucket", "thunder", "cricket", "owl", "frog", "leaves_gust"]


## A seamless looping bed of filtered noise (wind in the grass, water lapping).
static func bed(name: String) -> AudioStreamWAV:
	var key: String = "bed_" + name
	if _cache.has(key):
		return _cache[key] as AudioStreamWAV
	var seconds: float = 6.0
	var count: int = int(seconds * float(RATE))
	var rng := RandomNumberGenerator.new()
	rng.seed = 301 if name == "wind" else (303 if name == "rain" else (305 if name == "downpour" else (304 if name == "leaves" else 302)))
	var brightness: float = 0.03 if name == "wind" else (0.5 if name == "rain" else (0.3 if name == "downpour" else (0.22 if name == "leaves" else 0.09)))
	var samples := PackedFloat32Array()
	samples.resize(count)
	var last: float = 0.0
	for i: int in range(count):
		last = lerpf(last, rng.randf_range(-1.0, 1.0), brightness)
		var swell: float = 0.65 + 0.35 * sin(TAU * float(i) / float(count) * (1.0 if name == "wind" else 3.0))
		if name == "rain":
			# Steady hiss with fast patter instead of a slow swell.
			swell = 0.8 + 0.2 * sin(TAU * float(i) / float(count) * 29.0)
		elif name == "downpour":
			# Heavy rain: a darker, fuller roar with slow surges.
			swell = 0.7 + 0.2 * sin(TAU * float(i) / float(count) * 5.0) + 0.1 * sin(TAU * float(i) / float(count) * 41.0)
		elif name == "leaves":
			# Wind in the canopy: slow gusts with a quick flutter on top of them.
			swell = (0.45 + 0.55 * sin(TAU * float(i) / float(count) * 2.0) * sin(TAU * float(i) / float(count) * 2.0)) * (0.85 + 0.15 * sin(TAU * float(i) / float(count) * 37.0))
		samples[i] = last * swell * (3.0 if name == "wind" else (0.5 if name == "rain" else (1.1 if name == "downpour" else (1.3 if name == "leaves" else 1.6))))
	# Crossfade the tail into the head so the loop has no click.
	var fade: int = int(0.5 * float(RATE))
	for i: int in range(fade):
		var t: float = float(i) / float(fade)
		samples[i] = lerpf(samples[count - fade + i], samples[i], t)
	samples.resize(count - fade)
	var stream: AudioStreamWAV = _make(samples)
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = samples.size()
	_cache[key] = stream
	return stream


static func get_stream(name: String) -> AudioStreamWAV:
	if not _cache.has(name):
		_cache[name] = _make(_synth(name))
	return _cache[name] as AudioStreamWAV


const MUSIC_RATE: int = 11025
const MUSIC_SECONDS: float = 32.0


## A calm looping tune: slow pad chords (Am, F, C, G) under a sparse pentatonic melody.
static func music() -> AudioStreamWAV:
	if _cache.has("music"):
		return _cache["music"] as AudioStreamWAV
	var count: int = int(MUSIC_SECONDS * float(MUSIC_RATE))
	var samples := PackedFloat32Array()
	samples.resize(count)
	var chords: Array = [
		[110.0, 164.8, 220.0, 261.6], [87.3, 130.8, 174.6, 220.0],
		[130.8, 196.0, 261.6, 329.6], [98.0, 146.8, 196.0, 246.9],
	]
	var chord_length: float = MUSIC_SECONDS / 8.0
	for c: int in range(8):
		var chord: Array = chords[c % 4]
		var start: float = float(c) * chord_length
		for note: float in chord:
			_music_note(samples, start, chord_length + 0.8, note, 0.07, 1.2, 1.4)
	var scale: Array = [220.0, 261.6, 293.7, 329.6, 392.0, 440.0, 523.3, 587.3]
	var rng := RandomNumberGenerator.new()
	rng.seed = 424242
	var step: float = 0.0
	while step < MUSIC_SECONDS - 2.0:
		if rng.randf() < 0.55:
			_music_note(samples, step, 1.6, scale[rng.randi() % scale.size()], 0.1, 0.02, 1.4)
		step += 0.75
	var stream := _make_rate(samples, MUSIC_RATE)
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = count
	_cache["music"] = stream
	return stream


static func _music_note(samples: PackedFloat32Array, start: float, length: float, frequency: float, volume: float, attack: float, decay: float) -> void:
	var first: int = int(start * float(MUSIC_RATE))
	var total: int = int(length * float(MUSIC_RATE))
	var fade: float = 0.6
	for i: int in range(total):
		var index: int = (first + i) % samples.size()
		var t: float = float(i) / float(MUSIC_RATE)
		var rise: float = clampf(t / maxf(0.001, attack), 0.0, 1.0)
		var tail: float = clampf((length - t) / fade, 0.0, 1.0)
		var level: float = rise * tail * exp(-decay * t / length * 0.5)
		var value: float = sin(TAU * frequency * t) + 0.3 * sin(TAU * frequency * 2.0 * t)
		samples[index] += value * volume * level


static func _make_rate(samples: PackedFloat32Array, rate: int) -> AudioStreamWAV:
	var stream: AudioStreamWAV = _make(samples)
	stream.mix_rate = rate
	return stream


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
		"cricket":
			# A run of fast high chirps, a few pulses at a time, like crickets in the grass.
			s = _buffer(1.1)
			for burst: int in range(3):
				for pulse: int in range(4):
					_tone(s, float(burst) * 0.36 + float(pulse) * 0.055, 0.03, 4300.0, 4150.0, 0.16)
		"owl":
			# Two soft low hoots: a short one and a longer one a little lower.
			s = _buffer(1.5)
			_tone(s, 0.0, 0.32, 420.0, 380.0, 0.28)
			_tone(s, 0.5, 0.7, 380.0, 330.0, 0.3)
		"frog":
			# A throaty double croak that drops in pitch.
			s = _buffer(0.6)
			_tone(s, 0.0, 0.12, 260.0, 150.0, 0.3, 2)
			_tone(s, 0.17, 0.2, 230.0, 120.0, 0.34, 2)
		"leaves_gust":
			s = _buffer(1.4)
			_noise(s, 0.0, 1.3, 0.22, 0.25, 911)
		"chop":
			s = _buffer(0.16)
			_tone(s, 0.0, 0.1, 240.0, 120.0, 0.5)
			_noise(s, 0.0, 0.04, 0.5, 0.7, 61)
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
		"clash":
			s = _buffer(0.45)
			_noise(s, 0.0, 0.025, 0.7, 0.85, 101)
			for partial: Array in [[1850.0, 0.3], [2930.0, 0.22], [4710.0, 0.14], [6200.0, 0.08]]:
				_tone(s, 0.0, 0.4, float(partial[0]), float(partial[0]) * 0.99, float(partial[1]))
		"stab":
			s = _buffer(0.25)
			_noise(s, 0.0, 0.1, 0.3, 0.3, 111)
			_tone(s, 0.07, 0.15, 130.0, 55.0, 0.6)
			_noise(s, 0.07, 0.05, 0.4, 0.55, 112)
		"shield":
			s = _buffer(0.3)
			_tone(s, 0.0, 0.25, 210.0, 120.0, 0.7, 1)
			_tone(s, 0.0, 0.2, 640.0, 380.0, 0.2)
			_noise(s, 0.0, 0.04, 0.45, 0.45, 121)
		"twang":
			s = _buffer(0.4)
			_tone(s, 0.0, 0.35, 360.0, 300.0, 0.4, 2)
			_tone(s, 0.0, 0.2, 720.0, 600.0, 0.15)
			_noise(s, 0.0, 0.03, 0.3, 0.6, 131)
		"grunt":
			s = _buffer(0.28)
			_tone(s, 0.0, 0.24, 150.0, 95.0, 0.6, 1)
			_noise(s, 0.0, 0.2, 0.18, 0.12, 141)
		"cry":
			s = _buffer(0.7)
			_tone(s, 0.0, 0.6, 420.0, 150.0, 0.5, 1)
			_tone(s, 0.0, 0.6, 840.0, 300.0, 0.15)
			_noise(s, 0.0, 0.5, 0.15, 0.2, 151)
		"warcry":
			s = _buffer(0.9)
			_tone(s, 0.0, 0.8, 140.0, 230.0, 0.5, 1)
			_tone(s, 0.0, 0.8, 280.0, 460.0, 0.2, 2)
			_noise(s, 0.0, 0.75, 0.2, 0.15, 161)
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
		"bird":
			s = _buffer(0.5)
			for i: int in range(3):
				_tone(s, float(i) * 0.13, 0.09, 3200.0 + float(i) * 300.0, 2600.0 + float(i) * 500.0, 0.22)
		"bird2":
			s = _buffer(0.6)
			_tone(s, 0.0, 0.18, 2400.0, 3600.0, 0.2)
			_tone(s, 0.25, 0.12, 3400.0, 2500.0, 0.2)
			_tone(s, 0.42, 0.1, 2800.0, 3300.0, 0.18)
		"wave":
			s = _buffer(2.4)
			_noise(s, 0.0, 2.3, 0.22, 0.06, 71)
			_noise(s, 0.4, 1.6, 0.1, 0.25, 72)
		"thunder":
			# A crack, then a long low rumble that rolls away.
			s = _buffer(3.4)
			_noise(s, 0.0, 0.08, 0.8, 0.7, 151)
			_noise(s, 0.05, 3.2, 0.5, 0.025, 152)
			_tone(s, 0.1, 3.0, 62.0, 38.0, 0.45)
			_tone(s, 0.5, 2.4, 48.0, 30.0, 0.3)
		"wind":
			s = _buffer(3.0)
			_noise(s, 0.0, 2.9, 0.16, 0.035, 81)
		"bell":
			s = _buffer(3.2)
			for strike: int in range(3):
				var at: float = float(strike) * 0.8
				_tone(s, at, 1.5, 392.0, 392.0, 0.32)
				_tone(s, at, 1.2, 392.0 * 2.76, 392.0 * 2.76, 0.16)
				_tone(s, at, 0.8, 392.0 * 5.4, 392.0 * 5.4, 0.08)
				_noise(s, at, 0.04, 0.2, 0.5, 91 + strike)
		"splash":
			s = _buffer(0.5)
			_noise(s, 0.0, 0.45, 0.35, 0.3, 201)
			_tone(s, 0.0, 0.2, 300.0, 120.0, 0.25)
		"treefall":
			s = _buffer(1.1)
			_noise(s, 0.0, 0.5, 0.25, 0.08, 211)
			_tone(s, 0.0, 0.3, 90.0, 60.0, 0.3, 1)
			_tone(s, 0.75, 0.3, 80.0, 40.0, 0.9)
			_noise(s, 0.75, 0.2, 0.45, 0.3, 212)
		"door":
			s = _buffer(0.7)
			_tone(s, 0.0, 0.45, 150.0, 210.0, 0.22, 2)
			_noise(s, 0.0, 0.4, 0.12, 0.12, 231)
			_tone(s, 0.46, 0.14, 120.0, 70.0, 0.6)
			_noise(s, 0.46, 0.05, 0.3, 0.5, 232)
		"munch":
			s = _buffer(0.6)
			for bite: int in range(3):
				_noise(s, float(bite) * 0.18, 0.1, 0.45, 0.35, 241 + bite)
				_tone(s, float(bite) * 0.18, 0.08, 180.0, 110.0, 0.2)
		"gulp":
			s = _buffer(0.5)
			for swallow: int in range(2):
				_tone(s, float(swallow) * 0.22, 0.16, 260.0, 120.0, 0.35)
				_noise(s, float(swallow) * 0.22, 0.1, 0.12, 0.2, 251 + swallow)
		"snore":
			s = _buffer(1.8)
			_tone(s, 0.0, 0.7, 70.0, 95.0, 0.25, 2)
			_noise(s, 0.0, 0.7, 0.18, 0.05, 261)
			_tone(s, 0.9, 0.7, 65.0, 90.0, 0.22, 2)
			_noise(s, 0.9, 0.7, 0.16, 0.05, 262)
		"bucket":
			s = _buffer(0.8)
			_tone(s, 0.0, 0.12, 420.0, 300.0, 0.3, 1)
			_noise(s, 0.1, 0.5, 0.25, 0.28, 271)
			_tone(s, 0.35, 0.3, 500.0, 220.0, 0.15)
		"chime":
			s = _buffer(1.6)
			for i: int in range(3):
				_tone(s, float(i) * 0.14, 1.2, [660.0, 880.0, 1320.0][i], [660.0, 880.0, 1320.0][i], 0.3)
		"fanfare":
			s = _buffer(2.2)
			for i: int in range(4):
				var f: float = [392.0, 523.0, 659.0, 784.0][i]
				_tone(s, float(i) * 0.22, 0.5 if i < 3 else 1.2, f, f, 0.28, 1)
				_tone(s, float(i) * 0.22, 0.5 if i < 3 else 1.2, f * 2.0, f * 2.0, 0.08)
		"gong":
			s = _buffer(2.4)
			_tone(s, 0.0, 2.2, 110.0, 104.0, 0.35)
			_tone(s, 0.0, 1.8, 165.0, 160.0, 0.2)
			_tone(s, 0.0, 1.2, 247.0, 240.0, 0.12)
			_noise(s, 0.0, 0.08, 0.3, 0.5, 313)
		"cannon":
			s = _buffer(0.9)
			_noise(s, 0.0, 0.5, 0.9, 0.2, 331)
			_tone(s, 0.0, 0.45, 90.0, 40.0, 0.5)
		"creak":
			s = _buffer(0.8)
			_tone(s, 0.0, 0.7, 120.0, 170.0, 0.25, 1)
			_tone(s, 0.1, 0.6, 240.0, 330.0, 0.1, 1)
			_noise(s, 0.0, 0.6, 0.08, 0.15, 221)
		"hammer":
			s = _buffer(0.2)
			_noise(s, 0.0, 0.015, 0.6, 0.9, 231)
			_tone(s, 0.0, 0.15, 900.0, 700.0, 0.25)
		"crackle":
			s = _buffer(1.2)
			for i: int in range(9):
				_noise(s, 0.05 + float(i) * 0.12 + float(i * i % 5) * 0.01, 0.012, 0.35, 0.8, 241 + i)
			_noise(s, 0.0, 1.1, 0.05, 0.1, 250)
		"clink":
			s = _buffer(0.5)
			_noise(s, 0.0, 0.01, 0.5, 0.9, 251)
			_tone(s, 0.0, 0.4, 1560.0, 1540.0, 0.22)
			_tone(s, 0.0, 0.3, 3100.0, 3050.0, 0.1)
		"coin":
			s = _buffer(0.3)
			_tone(s, 0.0, 0.1, 988.0, 988.0, 0.35)
			_tone(s, 0.07, 0.2, 1318.0, 1318.0, 0.35)
		_:
			s = _buffer(0.08)
			_tone(s, 0.0, 0.06, 1300.0, 900.0, 0.4)
	return s
