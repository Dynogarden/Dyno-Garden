extends Node
## Little sound effects made in code, no files (like the prototype):
## Sfx.play("pet"). Each is a few notes with a soft envelope, built once.

const RATE := 22050

var _sounds := {}
var _players: Array[AudioStreamPlayer] = []

# name: list of [frequency start, frequency end, seconds, wave, volume]
const RECIPES := {
	"pet": [[880, 1100, 0.08, "sine", 0.4], [1320, 1500, 0.1, "sine", 0.3]],
	"eat": [[260, 180, 0.07, "square", 0.18]],
	"splash": [[0, 0, 0.35, "noise", 0.35]],
	"level": [[523, 523, 0.09, "tri", 0.35], [659, 659, 0.09, "tri", 0.35], [784, 784, 0.09, "tri", 0.35], [1046, 1046, 0.2, "tri", 0.35]],
	"pop": [[600, 900, 0.06, "sine", 0.35]],
	"bonk": [[180, 90, 0.12, "square", 0.25]],
	"rustle": [[0, 0, 0.25, "noise", 0.2]],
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
	"bell": [[523, 523, 2.2, "bell", 0.4]],   # the temple garden's bell (a big bong with ringing overtones)
}


func _ready() -> void:
	for n in RECIPES:
		_sounds[n] = _make(RECIPES[n])
	for i in 8:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)


func play(sound: String, pitch := 1.0) -> void:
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
			return


func _make(notes: Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	for note in notes:
		var n := int(note[2] * RATE)
		var phase := 0.0
		for i in n:
			var t := float(i) / n
			var f: float = lerpf(note[0], note[1], t)
			phase += f / RATE
			var x := 0.0
			match note[3]:
				"sine": x = sin(phase * TAU)
				"square": x = 1.0 if fmod(phase, 1.0) < 0.5 else -1.0
				"tri": x = 1.0 - 4.0 * absf(fmod(phase, 1.0) - 0.5)
				"noise": x = randf_range(-1, 1) * (1.0 - t)
				"bell":   # a real bell's overtones (hum, prime, tierce, quint, nominal), the high ones dying away first
					var s := float(i) / RATE
					x = 0.45 * sin(phase * TAU * 0.5) * exp(-s * 1.2) + 0.6 * sin(phase * TAU) * exp(-s * 1.6) \
						+ 0.35 * sin(phase * TAU * 1.19) * exp(-s * 2.5) + 0.3 * sin(phase * TAU * 1.5) * exp(-s * 3.0) \
						+ 0.4 * sin(phase * TAU * 2.0) * exp(-s * 3.5) + 0.25 * sin(phase * TAU * 2.76) * exp(-s * 6.0)
			var env := minf(1.0, t * 40.0) * pow(1.0 - t, 1.5)
			if note[3] == "bell":
				env = minf(1.0, t * 400.0) * minf(1.0, (1.0 - t) * 8.0)   # (the overtones fade themselves)
			var v := int(clampf(x * env * note[4], -1, 1) * 32000)
			data.append(v & 0xFF)
			data.append((v >> 8) & 0xFF)
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.data = data
	return s
