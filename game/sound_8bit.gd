class_name Sound8Bit
extends Node

const MIX_RATE := 22050.0
var _player: AudioStreamPlayer
var _generator: AudioStreamGenerator


func _ready() -> void:
	_generator = AudioStreamGenerator.new()
	_generator.mix_rate = MIX_RATE
	_generator.buffer_length = 0.35

	_player = AudioStreamPlayer.new()
	_player.stream = _generator
	_player.volume_db = -11.0
	add_child(_player)


func play_attack(kind: String) -> void:
	match kind:
		"cleave", "heavy":
			_push_sweep(340.0, 140.0, 0.06, 0.20, true)
		"sniper":
			_push_sweep(980.0, 480.0, 0.05, 0.16, false)
		"thunder":
			_push_sweep(680.0, 220.0, 0.08, 0.18, true)
		"fire":
			_push_sweep(260.0, 420.0, 0.07, 0.16, true)
		_:
			_push_sweep(620.0, 420.0, 0.035, 0.12, false)


func play_skill() -> void:
	_push_sweep(440.0, 880.0, 0.10, 0.32, true)
	_push_sweep(880.0, 1320.0, 0.14, 0.30, true)


func play_deploy() -> void:
	_push_sweep(300.0, 520.0, 0.07, 0.26, true)


func play_kill() -> void:
	_push_sweep(520.0, 760.0, 0.045, 0.14, false)


func play_gate_hit() -> void:
	_push_sweep(180.0, 90.0, 0.16, 0.35, true)


func _push_sweep(f0: float, f1: float, dur: float, amp: float, square: bool) -> void:
	if not _player.playing:
		_player.play()
	var pb := _player.get_stream_playback() as AudioStreamGeneratorPlayback
	if pb == null:
		return
	var frames: int = min(int(MIX_RATE * dur), pb.get_frames_available())
	var phase: float = 0.0
	for i in range(frames):
		var p: float = float(i) / float(max(1, frames))
		var freq: float = lerpf(f0, f1, p)
		phase += TAU * freq / MIX_RATE
		var raw: float = (1.0 if sin(phase) >= 0.0 else -1.0) if square else sin(phase)
		var env: float = 1.0 - p
		var s: float = raw * amp * env
		pb.push_frame(Vector2(s, s))
