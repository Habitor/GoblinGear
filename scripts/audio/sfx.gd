extends RefCounted
## Placeholder sound effects synthesised in code (no audio assets yet).
## Each function returns a ready-to-play AudioStreamWAV.

const RATE := 22050


static func _wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = bytes
	return w


## Low, rolling rumble (filtered noise with a slow wobble).
static func rumble(seconds: float = 3.0) -> AudioStreamWAV:
	var n := int(seconds * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var lp := 0.0
	var lp2 := 0.0
	for i in n:
		var t := float(i) / RATE
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.02
		lp2 += (lp - lp2) * 0.05
		var env := minf(1.0, t / 0.3) * minf(1.0, (seconds - t) / 0.6)
		var wobble := 0.75 + 0.25 * sin(t * TAU * 3.0)
		s[i] = lp2 * 14.0 * env * wobble
	return _wav(s)


## A small mechanical click.
static func click() -> AudioStreamWAV:
	var n := int(0.06 * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var t := float(i) / RATE
		s[i] = sin(t * TAU * 2400.0) * exp(-t * 120.0) * 0.8
	return _wav(s)


## A wet splat.
static func splat() -> AudioStreamWAV:
	var n := int(0.45 * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.25
		s[i] = (lp * 2.5 + sin(t * TAU * (90.0 - t * 80.0)) * 0.6) * exp(-t * 9.0)
	return _wav(s)


## Sword on bone.
static func clang() -> AudioStreamWAV:
	var n := int(0.3 * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var t := float(i) / RATE
		s[i] = (sin(t * TAU * 820.0) * 0.5 + sin(t * TAU * 1310.0) * 0.3) * exp(-t * 14.0)
	return _wav(s)


## Bones clattering to the floor.
static func clatter() -> AudioStreamWAV:
	var n := int(0.7 * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var hits := [0.0, 0.07, 0.15, 0.21, 0.32, 0.41, 0.55]
	for i in n:
		var t := float(i) / RATE
		var v := 0.0
		for k in hits.size():
			var dt: float = t - hits[k]
			if dt >= 0.0:
				v += sin(dt * TAU * (600.0 + k * 140.0)) * exp(-dt * 60.0) * 0.5
		s[i] = v
	return _wav(s)


## Stone grinding (secret door).
static func grind(seconds: float = 1.2) -> AudioStreamWAV:
	var n := int(seconds * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.12
		var env := minf(1.0, t / 0.1) * minf(1.0, (seconds - t) / 0.2)
		s[i] = lp * 3.0 * env * (0.6 + 0.4 * sin(t * TAU * 11.0))
	return _wav(s)
