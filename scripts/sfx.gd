extends Node

## Original procedural sound bank for JEX. Every sound is synthesized at runtime
## from sine waves, envelopes and seeded noise; no external audio files are used.

const RATE := 22050

var _streams: Dictionary = {}
var _ambient: AudioStreamPlayer
var _drip: AudioStreamPlayer


func _ready() -> void:
	_build_streams()
	_ambient = AudioStreamPlayer.new()
	_ambient.name = "PumpRoomBed"
	_ambient.stream = _streams["ambience"]
	_ambient.volume_db = -15.0
	add_child(_ambient)
	_ambient.play()
	_drip = AudioStreamPlayer.new()
	_drip.name = "CaveDrips"
	_drip.stream = _streams["drip"]
	_drip.volume_db = -13.0
	add_child(_drip)
	_drip.play()


func _build_streams() -> void:
	_streams["ambience"] = _synth(4.5, [42.0, 63.0, 84.5, 126.5], 0.14, 0.07, 0.08, 0.08, true, 1.0, 0.0)
	_streams["drip"] = _make_drip()
	_streams["creature"] = _synth(2.7, [53.0, 79.5, 106.5], 0.32, 0.12, 0.04, 0.04, true, 0.985, 0.42)
	_streams["push"] = _synth(0.16, [108.0], 0.42, 0.62, 0.004, 0.12, false, 0.55, 0.0)
	_streams["bump"] = _synth(0.24, [84.0, 52.0], 0.48, 0.42, 0.004, 0.18, false, 0.7, 0.0)
	_streams["breaker"] = _synth(0.85, [150.0, 225.0], 0.34, 0.24, 0.008, 0.5, false, 2.4, 0.18)
	_streams["lift_power"] = _synth(1.15, [110.0, 165.0, 220.0, 330.0], 0.24, 0.05, 0.04, 0.25, false, 1.45, 0.1)
	_streams["capture"] = _synth(1.45, [132.0, 61.5, 39.0], 0.52, 0.44, 0.01, 0.35, false, 0.32, 0.55)
	_streams["escape"] = _synth(1.55, [261.6, 329.6, 392.0, 523.3], 0.22, 0.02, 0.02, 0.4, false, 1.12, 0.0)
	_streams["ui_click"] = _synth(0.1, [660.0], 0.3, 0.02, 0.004, 0.06, false, 0.8, 0.0)


func get_stream(id: String) -> AudioStream:
	return _streams.get(id, null)


func play(id: String, volume_db: float = -5.0, pitch: float = 1.0) -> void:
	var stream: AudioStream = _streams.get(id, null)
	if stream == null:
		return
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = pitch
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()


func play_at(id: String, parent: Node3D, world_pos: Vector3, volume_db: float = -4.0, pitch: float = 1.0) -> void:
	var stream: AudioStream = _streams.get(id, null)
	if stream == null or parent == null or not is_instance_valid(parent):
		return
	var player := AudioStreamPlayer3D.new()
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = pitch
	player.unit_size = 4.5
	player.max_distance = 30.0
	parent.add_child(player)
	player.global_position = world_pos
	player.finished.connect(player.queue_free)
	player.play()


func _synth(duration: float, freqs: Array, amp: float, noise_amt: float, attack: float, release: float, loop: bool, sweep: float, growl: float) -> AudioStreamWAV:
	var samples := int(RATE * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var phases := PackedFloat32Array()
	phases.resize(freqs.size())
	var rng := RandomNumberGenerator.new()
	rng.seed = 7741 + freqs.size() * 31 + int(duration * 100.0)
	for i in range(samples):
		var t := float(i) / float(samples)
		var time := float(i) / float(RATE)
		var factor := lerpf(1.0, sweep, t)
		var value := 0.0
		for j in range(freqs.size()):
			var freq: float = float(freqs[j])
			phases[j] = fposmod(phases[j] + TAU * freq * factor / float(RATE), TAU)
			value += sin(phases[j])
		if freqs.size() > 0:
			value /= float(freqs.size())
		if growl > 0.0:
			value *= 1.0 - growl * (0.5 + 0.5 * sin(TAU * 5.5 * time))
		value += rng.randf_range(-1.0, 1.0) * noise_amt
		var env := 1.0
		if attack > 0.0:
			env = minf(env, t / attack)
		if release > 0.0:
			env = minf(env, (1.0 - t) / release)
		var sample := clampf(value * amp * env, -1.0, 1.0)
		data.encode_s16(i * 2, int(sample * 32767.0))
	return _wrap(data, samples, loop)


func _make_drip() -> AudioStreamWAV:
	var duration := 3.6
	var samples := int(RATE * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var drops := PackedFloat32Array([0.45, 1.42, 2.58])
	var rng := RandomNumberGenerator.new()
	rng.seed = 9133
	for i in range(samples):
		var time := float(i) / float(RATE)
		var value := rng.randf_range(-1.0, 1.0) * 0.025
		for d in drops:
			var local_t: float = time - float(d)
			if local_t >= 0.0 and local_t < 0.24:
				var plink := sin(TAU * (980.0 * local_t - 2100.0 * local_t * local_t))
				value += plink * exp(-local_t * 25.0) * 0.38
		var sample := clampf(value, -1.0, 1.0)
		data.encode_s16(i * 2, int(sample * 32767.0))
	return _wrap(data, samples, true)


func _wrap(data: PackedByteArray, samples: int, loop: bool) -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.stereo = false
	stream.data = data
	if loop:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = samples
	return stream
