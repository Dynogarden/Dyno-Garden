extends Node
## Background music: one looping track per garden (and the Fortune
## Teller's tent), made by tools/make_music.py. Music.play("beach")
## crossfades to it; it's quiet while sound is off or music is switched off.

const VOLUME_DB := -9.0      # how loud the music is under the sound effects
const AIR_DB := -2.0         # …and how loud a place's own sound is
const FADE := 1.2            # seconds to crossfade between tracks

## Each track's tempo (tools/make_music.py TRACKS bpm), for the beat clock.
const BPM := {"orchard": 102.0, "beach": 110.0, "frost": 132.0, "hero": 124.0, "fortune": 96.0, "neon": 72.0, "race": 200.0, "colosseum": 126.0}

var current := ""
## Beats since the playing track began (counting up through each loop):
## glowing things pulse on it (the shader global fdw_beat) and dinos dance to it.
var beat := 0.0
var _players: Array[AudioStreamPlayer] = []
var _horn: AudioStreamPlayer  # the short tunes (`sting`)
var _duck: Tween
var _air: AudioStreamPlayer   # a place's own sound (`ambience`)
var _air_fade: Tween
var _on := 0                 # which player is playing now


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.volume_db = -80.0
		add_child(p)
		_players.append(p)
	_horn = AudioStreamPlayer.new()
	add_child(_horn)
	_air = AudioStreamPlayer.new()
	add_child(_air)


func _process(_delta: float) -> void:
	var p := _players[_on]
	if p.playing:
		var t := p.get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency()
		beat = maxf(0.0, t) * BPM.get(current, 100.0) / 60.0
	else:
		beat += _delta * BPM.get(current, 100.0) / 60.0   # (no sound yet, e.g. before the first tap on the web: keep time anyway)
	RenderingServer.global_shader_parameter_set("fdw_beat", beat)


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


## A short tune over the music, which steps back for it: "win", "well_done"
## or "next_time".
func sting(id: String) -> void:
	var path := "res://audio/sting_%s.wav" % id
	if Game.muted or not ResourceLoader.exists(path):
		return
	_horn.stream = load(path)
	_horn.volume_db = -5.0
	_horn.play()
	var p := _players[_on]
	if _duck:
		_duck.kill()
	_duck = create_tween()
	_duck.tween_property(p, "volume_db", _target_db() - 16.0, 0.15)
	_duck.tween_interval(maxf(0.1, _horn.stream.get_length() - 0.6))
	_duck.tween_property(p, "volume_db", _target_db(), 0.8)


## Seconds until the music's next strong beat (every `every` beats), at least
## `soonest` from now: for things you do in time with it.
func until_beat(every: float, soonest: float) -> float:
	var per: float = 60.0 / float(BPM.get(current, 100.0))
	var gone := fposmod(beat, every) * per
	var left := every * per - gone
	while left < soonest:
		left += every * per
	return left


## A place's own sound, looping under everything ("hole": looking down the
## hole), swelling up over `fade` seconds. It's a sound, not music: it plays
## with the music switched off too.
func ambience(id: String, fade := 1.4) -> void:
	var path := "res://audio/ambience_%s.wav" % id
	if Game.muted or not ResourceLoader.exists(path):
		return
	var s: AudioStream = load(path)
	if s is AudioStreamWAV:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = int(s.get_length() * s.mix_rate)
	if _air_fade:
		_air_fade.kill()
	_air.stream = s
	_air.volume_db = -40.0
	_air.play()
	_air_fade = create_tween()
	_air_fade.tween_property(_air, "volume_db", AIR_DB, fade).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


## It fades away (0: cut dead).
func end_ambience(fade := 0.6) -> void:
	if not _air.playing:
		return
	if _air_fade:
		_air_fade.kill()
	if fade <= 0.0:
		_air.stop()
		return
	_air_fade = create_tween()
	_air_fade.tween_property(_air, "volume_db", -50.0, fade)
	_air_fade.tween_callback(_air.stop)


## The music fades right down (or comes back): peering down a dark hole.
func hush(on: bool) -> void:
	if _duck:
		_duck.kill()
	_duck = create_tween()
	_duck.tween_property(_players[_on], "volume_db", -60.0 if on else _target_db(), 0.8)


## Call after the sound or music switches change.
func refresh() -> void:
	_players[_on].volume_db = _target_db()


func _target_db() -> float:
	return -80.0 if Game.muted or not Game.music_on else VOLUME_DB
