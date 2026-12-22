extends Node
## Plays short sounds. Sfx.play("ui_tap")

var _players: Array[AudioStreamPlayer] = []
var _loops := {}
var _next := 0

func _ready() -> void:
	for i in 12:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)

func play(sound: String, volume_db := 0.0, pitch := 1.0) -> void:
	var path := "res://assets/audio/%s.wav" % sound
	if not ResourceLoader.exists(path):
		return
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = load(path)
	p.volume_db = volume_db
	p.pitch_scale = pitch
	p.play()

func hit(heavy: bool) -> void:
	if heavy:
		play("hit_heavy", 1.0, randf_range(0.94, 1.05))
	else:
		play("hit_%d" % (randi() % 3), -4.0, randf_range(0.92, 1.1))

func loop(sound: String, volume_db := -12.0) -> void:
	if _loops.has(sound):
		create_tween().tween_property(_loops[sound], "volume_db", volume_db, 0.6)
		return
	var s: AudioStreamWAV = load("res://assets/audio/%s.wav" % sound).duplicate()
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_end = int(s.get_length() * s.mix_rate)
	var p := AudioStreamPlayer.new()
	p.stream = s
	p.volume_db = volume_db
	add_child(p)
	p.play()
	_loops[sound] = p

func stop_loop(sound: String) -> void:
	if _loops.has(sound):
		var p: AudioStreamPlayer = _loops[sound]
		_loops.erase(sound)
		var t := create_tween()
		t.tween_property(p, "volume_db", -60.0, 0.8)
		t.tween_callback(p.queue_free)
