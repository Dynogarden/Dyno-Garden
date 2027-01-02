extends Node
## Little sound effects made in code, no files (like the prototype):
## Sfx.play("pet"). Each is a few notes with a soft envelope, built once.

const RATE := 22050

var _sounds := {}
var _players: Array[AudioStreamPlayer] = []
var _last_at := -1              # the frame the last sound started

# name: list of [frequency start, frequency end, seconds, wave, volume]
const RECIPES := {
	"pet": [[880, 1100, 0.08, "sine", 0.4], [1320, 1500, 0.1, "sine", 0.3]],
	"eat": [[260, 180, 0.07, "square", 0.18]],
	"splash": [[0, 0, 0.35, "noise", 0.35]],
	"level": [[523, 523, 0.09, "tri", 0.35], [659, 659, 0.09, "tri", 0.35], [784, 784, 0.09, "tri", 0.35], [1046, 1046, 0.2, "tri", 0.35]],
	"pop": [[600, 900, 0.06, "sine", 0.35]],
	"bonk": [[180, 90, 0.12, "square", 0.25]],
	"rustle": [[0, 0, 0.25, "noise", 0.2]],
	"dig": [[0, 0, 0.05, "noise", 0.3], [150, 85, 0.1, "tri", 0.4]],
	"pour": [[0, 0, 0.3, "noise", 0.09], [0, 0, 0.9, "noise", 0.13]],
	"yawn": [[420, 260, 0.5, "sine", 0.25]],
	"no": [[300, 240, 0.1, "tri", 0.3], [300, 240, 0.1, "tri", 0.3]],
	"hop": [[300, 600, 0.12, "sine", 0.3]],
	"beep": [[660, 660, 0.14, "tri", 0.35]],
	"go": [[880, 880, 0.3, "tri", 0.4]],
	"coin": [[988, 988, 0.06, "sine", 0.3], [1319, 1319, 0.14, "sine", 0.3]],
	"cheer": [[523, 523, 0.1, "tri", 0.3], [659, 659, 0.1, "tri", 0.3], [784, 784, 0.1, "tri", 0.3], [1046, 1046, 0.1, "tri", 0.3], [1319, 1319, 0.3, "tri", 0.3]],
	"kick": [[220, 120, 0.08, "square", 0.22]],
	"crack": [[0, 0, 0.12, "noise", 0.3], [700, 1200, 0.12, "sine", 0.3]],
	"stroke": [[0, 0, 0.12, "noise", 0.16], [520, 700, 0.07, "sine", 0.14]],
	"jump": [[300, 620, 0.12, "sine", 0.25]],
	"ring": [[880, 880, 0.08, "sine", 0.22], [1320, 1320, 0.14, "sine", 0.2]],
	"oomph": [[140, 70, 0.14, "square", 0.3], [520, 780, 0.1, "tri", 0.18]],
	"burp": [[150, 95, 0.2, "square", 0.2], [110, 80, 0.12, "square", 0.15]],
	"hic": [[520, 860, 0.07, "sine", 0.3]],
	"sneeze": [[0, 0, 0.06, "noise", 0.1], [900, 520, 0.07, "tri", 0.22], [0, 0, 0.28, "noise", 0.38]],
	"whoosh": [[0, 0, 0.1, "noise", 0.1], [0, 0, 0.42, "noise", 0.24]],   # flying fast through a ring
	# The menus: soft little pops. Every button in the game taps (see _hear).
	"tap": [[520, 760, 0.045, "sine", 0.2], [900, 980, 0.035, "sine", 0.1]],
	"tick": [[740, 700, 0.028, "tri", 0.13]],                 # the wheel passing from one slice to the next
	"pick": [[587, 660, 0.05, "sine", 0.24], [988, 1040, 0.09, "sine", 0.2]],
	"open": [[330, 440, 0.05, "sine", 0.18], [494, 590, 0.05, "sine", 0.2], [740, 880, 0.09, "sine", 0.18]],
	"close": [[660, 560, 0.05, "sine", 0.18], [440, 330, 0.09, "sine", 0.18]],
	"turn": [[0, 0, 0.07, "noise", 0.05], [440, 720, 0.08, "tri", 0.14]],   # a wheel swapping for another
	"suspense": [[196, 196, 0.16, "tri", 0.2], [208, 208, 0.16, "tri", 0.22], [220, 220, 0.16, "tri", 0.25], [233, 233, 0.16, "tri", 0.28], [247, 262, 0.42, "tri", 0.32]],   # …Riff's about to show his face
	"reveal": [[523, 523, 0.07, "tri", 0.3], [659, 659, 0.07, "tri", 0.3], [784, 784, 0.07, "tri", 0.32], [1047, 1047, 0.07, "sine", 0.32], [1319, 1319, 0.07, "sine", 0.3], [1568, 1568, 0.6, "sine", 0.32]],
	# The hole.
	"fall": [[1250, 190, 1.35, "sine", 0.24]],
	"thud": [[92, 40, 0.24, "sine", 0.6]],
	"click": [[0, 0, 0.02, "noise", 0.5], [1700, 1100, 0.025, "square", 0.16]],
	"groan": [[88, 52, 1.5, "tri", 0.6], [52, 79, 0.9, "tri", 0.55], [79, 36, 1.7, "tri", 0.6]],   # (it stretches)
	"rumble": [[41, 33, 2.8, "square", 0.12]],
	# The bronto who lifts dinos out of Dino Storage.
	"untape": [[0, 0, 0.05, "noise", 0.12], [0, 0, 0.05, "noise", 0.3], [0, 0, 0.16, "noise", 0.4]],
	"bronto": [[92, 138, 0.3, "tri", 0.5], [138, 104, 0.55, "tri", 0.5]],   # (a big soft "hooo?")
	"up_we_go": [[210, 1150, 1.25, "sine", 0.2]],
	"down_we_go": [[950, 180, 0.95, "sine", 0.2]],
	"gulp": [[430, 210, 0.09, "sine", 0.3], [190, 290, 0.07, "sine", 0.26]],
	"eek": [[720, 1550, 0.09, "tri", 0.26], [1550, 1250, 0.2, "tri", 0.24]],
	"wee": [[620, 1050, 0.2, "sine", 0.22], [1050, 520, 0.4, "sine", 0.22]],
	"toot": [[300, 410, 0.07, "square", 0.10], [415, 440, 0.34, "square", 0.13], [440, 330, 0.10, "square", 0.08]],   # a party horn
	"bell": [[523, 523, 2.2, "bell", 0.4]],   # the temple garden's bell (a big bong with ringing overtones)
}


func _ready() -> void:
	_to_make = RECIPES.keys()
	_to_make.erase("tap")   # (the likeliest first one)
	_to_make.append("tap")
	for i in 8:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	get_tree().node_added.connect(_hear)


## The sounds are worked out while you play, a moment each frame: all of them
## at once kept everyone waiting for the game to start. One that's wanted
## before its turn is made right then (play).
const A_MOMENT := 2500   # millionths of a second
var _to_make := []

func _process(_delta: float) -> void:
	if _part.is_empty():
		if _to_make.is_empty():
			set_process(false)
			return
		var n: String = _to_make.pop_back()
		if _sounds.has(n):
			return
		_start(n)
	if _work(Time.get_ticks_usec() + A_MOMENT):
		_sounds[_part] = _done()
		_part = ""


## Every button, on every screen, makes a little tap when it's pressed,
## unless what it does makes a sound of its own (a coin, a pop, a "no").
## A button with the meta "quiet" stays silent (it's held, or mashed).
func _hear(n: Node) -> void:
	if n is BaseButton and not n.has_meta("heard"):
		n.set_meta("heard", true)
		n.pressed.connect(func():
			if not n.has_meta("quiet"):
				_tap.call_deferred(Engine.get_process_frames()))


func _tap(frame: int) -> void:
	if _last_at < frame:
		play("tap")


func play(sound: String, pitch := 1.0) -> void:
	if not Game.muted and not _sounds.has(sound) and RECIPES.has(sound):
		_start(sound)   # (whatever was half made starts over later)
		_work(0)
		_sounds[sound] = _done()
		_part = ""
	if Game.muted or not _sounds.has(sound):
		if OS.get_cmdline_user_args().has("--sfxlog"):
			print("sfx skipped: ", sound, " muted=", Game.muted)
		return
	if OS.get_cmdline_user_args().has("--sfxlog"):
		print("sfx: ", sound)
	for p in _players:
		if not p.playing:
			p.stream = _sounds[sound]
			p.pitch_scale = pitch * randf_range(0.95, 1.05)
			p.play()
			_last_at = Engine.get_process_frames()
			return


# The sound being made: its name, which note, how far through it.
var _part := ""
var _note := 0
var _at := 0
var _phase := 0.0
var _data := PackedByteArray()


func _start(sound: String) -> void:
	if _part != "" and _part != sound:
		_to_make.append(_part)
		set_process(true)
	_part = sound
	_note = 0
	_at = 0
	_phase = 0.0
	_data = PackedByteArray()


## Goes on with it till `until` (0: till it's finished). True once it is.
func _work(until: int) -> bool:
	var notes: Array = RECIPES[_part]
	while _note < notes.size():
		var note: Array = notes[_note]
		var n := int(note[2] * RATE)
		var wave: String = note[3]
		var loud: float = note[4]
		while _at < n:
			if until > 0 and _at % 256 == 0 and _at > 0 and Time.get_ticks_usec() > until:
				until = -1
			var i := _at
			_at += 1
			var t := float(i) / n
			var f: float = lerpf(note[0], note[1], t)
			_phase += f / RATE
			var x := 0.0
			match wave:
				"sine": x = sin(_phase * TAU)
				"square": x = 1.0 if fmod(_phase, 1.0) < 0.5 else -1.0
				"tri": x = 1.0 - 4.0 * absf(fmod(_phase, 1.0) - 0.5)
				"noise": x = randf_range(-1, 1) * (1.0 - t)
				"bell":   # a real bell's overtones (hum, prime, tierce, quint, nominal), the high ones dying away first
					var s := float(i) / RATE
					x = 0.45 * sin(_phase * TAU * 0.5) * exp(-s * 1.2) + 0.6 * sin(_phase * TAU) * exp(-s * 1.6) \
						+ 0.35 * sin(_phase * TAU * 1.19) * exp(-s * 2.5) + 0.3 * sin(_phase * TAU * 1.5) * exp(-s * 3.0) \
						+ 0.4 * sin(_phase * TAU * 2.0) * exp(-s * 3.5) + 0.25 * sin(_phase * TAU * 2.76) * exp(-s * 6.0)
			var env := minf(1.0, t * 40.0) * pow(1.0 - t, 1.5)
			if wave == "bell":
				env = minf(1.0, t * 400.0) * minf(1.0, (1.0 - t) * 8.0)   # (the overtones fade themselves)
			var v := int(clampf(x * env * loud, -1, 1) * 32000)
			_data.append(v & 0xFF)
			_data.append((v >> 8) & 0xFF)
			if until < 0:
				return false
		_note += 1
		_at = 0
		_phase = 0.0
	return true


func _done() -> AudioStreamWAV:
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.data = _data
	return s
