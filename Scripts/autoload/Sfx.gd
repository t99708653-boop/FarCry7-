extends Node
## Звуки, музыка, окружение и озвучка системным TTS Android.

var cache := {}
var pool: Array[AudioStreamPlayer] = []
var loops := {}
var next := 0
var voice_id := ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 16:
		var p := AudioStreamPlayer.new()
		add_child(p)
		pool.append(p)
	if DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		var v := DisplayServer.tts_get_voices_for_language("ru")
		if v.size() > 0:
			voice_id = v[0]

func stream(id: String) -> AudioStream:
	if not cache.has(id):
		cache[id] = load("res://Audio/%s.wav" % id)
	return cache[id]

func play(id: String, vol := 0.0, pitch := 1.0) -> void:
	var p := pool[next]
	next = (next + 1) % pool.size()
	p.stream = stream(id)
	p.volume_db = vol + linear_to_db(maxf(0.001, Game.settings.sfx))
	p.pitch_scale = pitch * randf_range(0.96, 1.04)
	p.play()

## Позиционный звук в мире.
func at(id: String, parent: Node, pos: Vector3, vol := 0.0, range_m := 220.0) -> void:
	var p := AudioStreamPlayer3D.new()
	p.stream = stream(id)
	p.volume_db = vol + linear_to_db(maxf(0.001, Game.settings.sfx))
	p.unit_size = 14.0
	p.max_distance = range_m
	parent.add_child(p)
	p.global_position = pos
	p.finished.connect(p.queue_free)
	p.play()

## Зациклённый слой (музыка/окружение) с плавной громкостью 0..1.
func loop(id: String, level: float, music := false) -> void:
	if not loops.has(id):
		var s: AudioStreamWAV = stream(id).duplicate()
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_end = int(s.get_length() * s.mix_rate)
		var p := AudioStreamPlayer.new()
		p.stream = s
		p.volume_db = -60.0
		add_child(p)
		loops[id] = p
	var pl: AudioStreamPlayer = loops[id]
	var master: float = Game.settings.music if music else Game.settings.sfx
	var target := linear_to_db(maxf(0.001, level * master))
	pl.volume_db = lerpf(pl.volume_db, target, 0.08)
	if level > 0.0 and not pl.playing:
		pl.play()
	elif level <= 0.0 and pl.volume_db < -45.0:
		pl.stop()

func stop_loops() -> void:
	for p in loops.values():
		p.stop()

func speak(text: String) -> void:
	play("radio", -6.0)
	if Game.settings.voice and voice_id != "":
		DisplayServer.tts_stop()
		DisplayServer.tts_speak(text, voice_id, 80)
