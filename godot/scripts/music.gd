extends Node
## Background music: one looping track per garden (and the Fortune
## Teller's tent), made by tools/make_music.py. Music.play("beach")
## crossfades to it; it's quiet while sound is off or music is switched off.

const VOLUME_DB := -9.0      # how loud the music is under the sound effects
const AIR_DB := -2.0         # …and how loud a place's own sound is
const FADE := 1.2            # seconds to crossfade between tracks

## Each track's tempo (tools/make_music.py TRACKS bpm), for the beat clock.
const BPM := {"orchard": 102.0, "beach": 110.0, "frost": 132.0, "hero": 124.0, "fortune": 96.0, "neon": 72.0, "race": 200.0, "colosseum": 126.0, "garage": 112.0}

var current := ""
## Beats since the playing track began (counting up through each loop):
## glowing things pulse on it (the shader global fdw_beat) and dinos dance to it.
var beat := 0.0
## The same, but smooth: it only ever moves forward and counts on through the
## loops, so things that must be in time (swim strokes) can count its beats.
var steady := 0.0
var _players: Array[AudioStreamPlayer] = []
var _horn: AudioStreamPlayer  # the short tunes (`sting`)
var _duck: Tween
var _air: AudioStreamPlayer   # a place's own sound (`ambience`)
var _air_fade: Tween
var _on := 0                 # which player is playing now


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_listen()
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
	var step := _delta * float(BPM.get(current, 100.0)) / 60.0
	steady += step
	if p.playing:
		var t := _heard(p.stream.get_length())
		if t < 0.0:
			t = p.get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency()
		beat = maxf(0.0, t) * BPM.get(current, 100.0) / 60.0
		# Where the sound really is, eased toward (the clock it's read from
		# jumps about a little); a big gap (a new track) is closed at once.
		var loop := roundf(p.stream.get_length() * float(BPM.get(current, 100.0)) / 60.0)
		var off := wrapf(beat - steady, -loop * 0.5, loop * 0.5)
		steady += off if absf(off) > 0.75 else clampf(off * minf(1.0, _delta * 5.0), -step * 0.5, step)
	else:
		beat += _delta * BPM.get(current, 100.0) / 60.0   # (no sound yet, e.g. before the first tap on the web: keep time anyway)
	RenderingServer.global_shader_parameter_set("fdw_beat", beat)


## On the web, where a track is, is asked of the browser: Godot starts counting
## late there (once a little helper file has come in), so the beat it knew was
## off by a different amount every time. The page notes when each long looping
## sound really starts, and how long sound takes to be heard.
func _listen() -> void:
	if not OS.has_feature("web"):
		return
	JavaScriptBridge.eval("""
		(function () {
			var begun = [];
			var start = AudioBufferSourceNode.prototype.start;
			AudioBufferSourceNode.prototype.start = function (when, from) {
				if (this.loop && this.buffer && this.buffer.duration > 8) {
					begun.push({ c: this.context, at: Math.max(when || 0, this.context.currentTime) - (from || 0), long: this.buffer.duration });
					if (begun.length > 6) begun.shift();
				}
				return start.apply(this, arguments);
			};
			window.fdwHeard = function (long) {
				for (var i = begun.length - 1; i >= 0; i--) {
					var b = begun[i];
					if (Math.abs(b.long - long) < 0.05) {
						var t = b.c.currentTime - b.at - (b.c.outputLatency || b.c.baseLatency || 0);
						return t > 0 ? t % b.long : 0;
					}
				}
				return -1;
			};
		})();""", true)


## Seconds into the playing track, as heard (-1: the browser can't say, or
## this isn't one). Asked a few times a second, and counted on in between.
var _asked := -1.0
var _asked_at := 0
var _asked_for := ""

func _heard(long: float) -> float:
	if not OS.has_feature("web"):
		return -1.0
	var now := Time.get_ticks_usec()
	if _asked_for != current or now - _asked_at > 200000:
		var t: Variant = JavaScriptBridge.eval("window.fdwHeard ? window.fdwHeard(%f) : -1" % long, true)
		_asked = float(t) if t != null else -1.0
		_asked_at = now
		_asked_for = current
	return fmod(_asked + (now - _asked_at) / 1000000.0, long) if _asked >= 0.0 else -1.0


func play(id: String, fade := FADE) -> void:   # (fade: seconds till it's there)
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
	tw.tween_property(p, "volume_db", _target_db(), fade)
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
