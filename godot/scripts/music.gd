extends Node
## Background music: one looping track per garden (and the Fortune
## Teller's tent), made by tools/make_music.py. Music.play("beach")
## crossfades to it; it's quiet while sound is off or music is switched off.

const VOLUME_DB := -9.0      # how loud the music is under the sound effects
const FADE := 1.2            # seconds to crossfade between tracks

var current := ""
var _players: Array[AudioStreamPlayer] = []
var _on := 0                 # which player is playing now


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.volume_db = -80.0
		add_child(p)
		_players.append(p)


func play(id: String) -> void:
	if id == current:
		return
	current = id
	var path := "res://audio/music_%s.wav" % id
	if not ResourceLoader.exists(path):
		return
	var s: AudioStream = load(path)
	if s is AudioStreamWAV:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = int(s.get_length() * s.mix_rate)
	var old := _players[_on]
	_on = 1 - _on
	var p := _players[_on]
	p.stream = s
	p.volume_db = -60.0
	p.play()
	var tw := create_tween().set_parallel()
	tw.tween_property(p, "volume_db", _target_db(), FADE)
	tw.tween_property(old, "volume_db", -60.0, FADE)
	tw.chain().tween_callback(old.stop)


## Call after the sound or music switches change.
func refresh() -> void:
	_players[_on].volume_db = _target_db()


func _target_db() -> float:
	return -80.0 if Game.muted or not Game.music_on else VOLUME_DB
