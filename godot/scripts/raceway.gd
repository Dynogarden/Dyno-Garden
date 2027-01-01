class_name Raceway
extends Node3D
## Raceway island, where races are run: a stadium in the middle, four areas
## round it (Log Meadow, Boulder Quarry, Windy Cliffs, Lily Lagoon), and a
## turntable at the end of each that sends a race home to the stadium or on to
## the next area by one of two ways. A course is a list of pieces of track
## (`route`); `spot` and `ahead` say where a racer is `s` meters along it.
## The track network and the land come from tools/make_raceway.py, what stands
## on it from tools/bake_raceway.gd. Settings: Tune.RACEWAY.

const Tune := preload("res://scripts/tune.gd")   # (the same one: named here, the game starts sooner)

const DIR := "res://models/raceway/"
const ZONES := ["meadow", "quarry", "cliffs", "lagoon"]
const WAYS := {"meadow": ["wall", "cave"], "quarry": ["clouds", "bridge"], "cliffs": ["falls", "canyon"], "lagoon": ["sea", "shore"]}
const SKILLS := {"run": Color("#35c27a"), "power": Color("#f0606a"), "fly": Color("#a45fe0"), "swim": Color("#2aa6e6")}
const SURFACE := {"run": Color("#e9bd86"), "power": Color("#d98f63")}
const GOLD := Color("#ffd23f")
static var WATER: Dictionary = Tune.GARDENS.beach.water   # the sea is Sunny Shores' water
const LINE := 1.87               # the ink lines here (their own width, so they can thin out from high above)
const FLOOR := 0.05              # how much higher than the tracks the stadium's floor is…
const GREEN := 0.07              # …and the green in the middle of it (tools/bake_raceway.gd _stadium)
const DISC := 0.2                # how high the turntables stand…
const FOAM_Y := 0.03             # how high foam lies on the water
const WIDE := 5.2                # …how big they are…
const FLOAT := 6.2               # …and the lagoon's, a float with room for the outside lanes (make_raceway.py too)

static var _net := {}
static var _disc: ArrayMesh
static var _foam_mat: ShaderMaterial
static var _lines := {}          # piece -> its points…
static var _longs := {}          # …and its length (m)

var course: Array = []           # the pieces of track this race runs along
var length := 0.0                # and how long it is (m)
var logs: Array[float] = []      # how far along the logs lie…
var rings: Array[float] = []     # …the hoops hang…
var shoves: Array = []           # …and the stretches where a ball is pushed: Vector2(from, to)
var _starts: Array[float] = []   # where each piece begins
var _hoops := {}                 # "piece:which" -> its hoop
var _ring_hoop := {}             # how far along -> the hoop there
var _arrows := {}                # area -> its turntable's arrow
var _arrow_to := {}              # …and the angle it's turning to
var _gates := {}                 # way -> the barrier across it when it's shut
var _gate_to := {}
var _blades: Array[Node3D] = []
var crowd: Crowd                 # everybody watching in the stands
var yours: Array = []            # your dinos who aren't racing (front seats)
var _hill: Array[MeshInstance3D] = []   # the cave's hill: fades while you're inside
var _hill_f := 0.0
var inside := false              # you're in the cave
var _foams: Array = []           # the foam round each swimmer (swimmers)
var _mist: GPUParticles3D        # the spray where the Waterfall Slide lands
var _trees: Array = []           # [node, how wide, its fade now]
var _route: Node3D                # flags, balloons, arrows and signs along this race's way
var _balloons: Node3D
var _over: Array = []            # what you go under: [how far along, its nodes, how faded]
var _arches := {}                # "Start_meadow", "Gate_meadow"… -> its mesh
var _line: Node3D                # the course drawn over the tracks (on the map)
var _t := 0.0


static func net() -> Dictionary:
	if _net.is_empty():
		_net = JSON.parse_string(FileAccess.get_file_as_string(DIR + "network.json"))
		for id in _net.edges:   # (quicker to read, many times a frame)
			var line := PackedVector3Array()
			for p in _net.edges[id].pts:
				line.append(Vector3(p[0], p[1], p[2]))
			_lines[id] = line
			_longs[id] = float(_net.edges[id].m)
	return _net


# ---- Courses ----

## A course from its start area and the way each turntable after it points
## ("home" or nothing: to the stadium). After four areas it always goes home.
static func route(start: String, ways: Array) -> Array:
	var out := []
	var z := start
	for i in 4:
		out.append(z)
		var way: String = ways[i] if i < ways.size() and i < 3 else ""
		if not way in WAYS[z]:
			out.append(z + "_home")
			break
		out.append(way)
		z = ZONES[(ZONES.find(z) + 1) % 4]
	return out


static func long(pieces: Array) -> float:
	var m := 0.0
	for id in pieces:
		m += float(net().edges[id].m)
	return m


## Meters of each skill in a course, the most first: [["run", 95.0], …].
static func skills(pieces: Array) -> Array:
	var m := {}
	for id in pieces:
		var e: Dictionary = net().edges[id]
		m[e.skill] = m.get(e.skill, 0.0) + float(e.m)
	var out := []
	for k in m:
		out.append([k, m[k]])
	out.sort_custom(func(a, b): return a[1] > b[1])
	return out


static func areas(pieces: Array) -> int:
	return pieces.filter(func(id): return id in ZONES).size()


## What a course is called: its own name (Tune.RACEWAY.NAMES), or one made
## from the ways it takes.
static func title(pieces: Array) -> String:
	for q in Tune.RACEWAY.NAMES:
		if route(q[1], q[2]) == pieces:
			return q[0]
	var bits := []
	for id in pieces:
		if net().edges[id].kind == "link":
			bits.append(String(net().edges[id].name).get_slice(" ", 1))
	return "%s Run" % (", ".join(bits.slice(0, -1)) + " and " + bits[-1] if bits.size() > 1 else bits[0])


func set_course(pieces: Array, now := false) -> void:
	course = pieces
	length = 0.0
	_starts.clear()
	logs.clear()
	rings.clear()
	shoves.clear()
	_ring_hoop.clear()
	for id in course:
		var e: Dictionary = net().edges[id]
		_starts.append(length)
		for s in e.get("logs", []):
			logs.append(length + float(s))
		for d in e.does:   # (one stretch on into the next is one long push)
			if d[0] == "shove":
				var on := Vector2(length + float(d[1]), length + float(d[2]))
				if not shoves.is_empty() and on.x - shoves[-1].y < 0.5:
					shoves[-1].y = on.y
				else:
					shoves.append(on)
		for i in e.get("rings", []).size():
			rings.append(length + float(e.rings[i]))
			_ring_hoop[rings[-1]] = _hoops["%s:%d" % [id, i]]
		length += float(e.m)
	for z in ZONES:   # the turntables, and barriers across the ways that are shut
		var way: String = z + "_home"
		var i := course.find(z)
		if i >= 0:
			way = course[i + 1]
		point(z, way, now)


## Turns an area's turntable to one of its ways.
func point(z: String, way: String, now := false) -> void:
	_arrow_to[z] = _yaw_at(way, 6.0)
	if now:
		_arrows[z].rotation.y = _arrow_to[z]
	for w in WAYS[z] + [z + "_home"]:
		_gate_to[w] = 0.0 if w == way else 1.0
		if now:
			_gates[w].scale = Vector3.ONE * maxf(0.001, _gate_to[w])


func piece_at(s: float) -> int:
	for i in range(course.size() - 1, -1, -1):
		if s >= _starts[i]:
			return i
	return 0


## What racers do here: "run", "swim", "fly", "shove" (a ball), "climb"
##  or "dash" (out of the water, on to the line).
func does(s: float) -> String:
	var i := piece_at(s)
	var in_it := s - _starts[i]
	for d in net().edges[course[i]].does:
		if in_it < float(d[2]):
			return d[0]
	return net().edges[course[i]].does[-1][0]


func skill(s: float) -> String:
	return net().edges[course[piece_at(s)]].skill


## Where the piece at `s` begins and ends.
func span(s: float) -> Vector2:
	var i := piece_at(s)
	return Vector2(_starts[i], _starts[i] + float(net().edges[course[i]].m))


## `s` meters along the course, `side` meters to the right of its middle, at
## the height racers go there.
func spot(s: float, side := 0.0) -> Vector3:
	var i := piece_at(clampf(s, 0.0, length))
	var id: String = course[i]
	var e: Dictionary = net().edges[id]
	var in_it := s - _starts[i]
	var c := _climb_at(id, in_it)
	var p: Vector3 = _on(id, in_it) if c < 0.0 else _between(_climb.at, c)
	if in_it > float(e.m):   # over the line: straight on
		p += ahead(length) * (in_it - float(e.m))
	if side != 0.0:
		var a := ahead(s)
		p += Vector3(-a.z, 0, a.x) * side
	for k in range(1, _starts.size(), 2):   # (up on the turntables they cross)
		var wide := FLOAT if course[k - 1] == "lagoon" else WIDE
		p.y += DISC * smoothstep(wide + 0.7, wide - 0.1, absf(s - _starts[k]))
	if id.ends_with("_home"):   # (up onto the stadium's checkered floor, and the round green in the middle of it)
		var out := Vector2(p.x, p.z).length()
		p.y += FLOOR * smoothstep(7.5, 7.0, out) + (GREEN - FLOOR) * smoothstep(5.7, 5.3, out)
	if e.skill == "fly":   # up in the middle of the hoops
		p.y += Tune.RACEWAY.HOVER * smoothstep(0.0, 5.0, minf(in_it, float(e.m) - in_it))
	return p


## Which way the course runs there (flat), a little smoothed.
func ahead(s: float) -> Vector3:
	var d := Vector3.ZERO
	s = minf(s, length - 1.0)   # (over the line: on the way it was going)
	for o in [1.0, 2.5, 4.0]:
		d += _flat(s + o) - _flat(s - o)
	d.y = 0.0
	d = d.normalized() if d.length() > 0.001 else Vector3.FORWARD
	var i := piece_at(clampf(s, 0.0, length))
	var c := _climb_at(course[i], s - _starts[i])
	if c >= 0.0:   # (everybody squarely up the wall, the outside lanes too)
		d = d.slerp(_climb.way, minf(smoothstep(0.0, float(_climb.foot), c), smoothstep(float(_climb.at.size() - 1), float(_climb.top), c)))
	return d


# ---- Up the climbing wall ----

# The way up it (m from its foot: in past its face, and up): curving up off the
# track, up the holds, over the lip and along its top.
const CLIMB_WAY := [[-0.85, -0.36], [-0.42, 0.02], [-0.27, 0.6], [-0.25, 1.4], [-0.25, 2.4], [-0.30, 3.15], [-0.14, 3.68], [0.35, 3.80], [0.95, 3.60], [1.9, 3.55], [2.8, 3.54]]
const CLIMB_FROM := 1.6          # it leaves the track's own line this far before the foot (m)…
const CLIMB_TO := 4.0            # …and is back on it this far after the climb
const CLIMB_TOP := 7.0           # how far along that way they are when the climb is over (m: on top, running)
const CLIMB_STEP := 0.1
static var _climb := {}          # every CLIMB_STEP: "at" where, "tilt" how steep; and "way", "foot", "top"


## Which step of the climb this is (with its fraction), or -1 if it isn't one.
static func _climb_at(id: String, in_it: float) -> float:
	if id != "wall":
		return -1.0
	if _climb.is_empty():
		_make_climb()
	var c: float = (in_it - _climb.from) / CLIMB_STEP
	return c if c >= 0.0 and c <= _climb.at.size() - 1 else -1.0


static func _between(list: Array, c: float) -> Variant:
	var i := mini(int(c), list.size() - 2)
	return lerp(list[i], list[i + 1], c - i)


static func _make_climb() -> void:
	var does: Array = net().edges.wall.does[1]
	var a: float = does[1]
	var b: float = does[2]
	var foot := _on("wall", a)
	var top := _on("wall", b)
	var on := ((top - foot) * Vector3(1, 0, 1)).normalized()
	var line := Curve3D.new()
	line.bake_interval = 0.04
	var pts: Array[Vector3] = []
	for s in [a - CLIMB_FROM - 0.4, a - CLIMB_FROM]:
		pts.append(_on("wall", s))
	for q in CLIMB_WAY:
		pts.append(foot + on * q[0] + Vector3.UP * q[1])
	var s := b + 0.5
	while s < b + CLIMB_TO + 0.6:
		pts.append(_on("wall", s))
		s += 0.5
	for i in range(1, pts.size() - 1):   # (a smooth line through them all)
		var t := (pts[i + 1] - pts[i - 1]).normalized() / 3.0
		line.add_point(pts[i], -t * pts[i].distance_to(pts[i - 1]), t * pts[i].distance_to(pts[i + 1]))
	var long := line.get_baked_length()
	var n := roundi((b + CLIMB_TO - a + CLIMB_FROM) / CLIMB_STEP)
	var u_top := (b - a + CLIMB_FROM) / CLIMB_STEP / n
	var pace := Curve.new()   # how far along it, for how far along the course: no jumps in speed
	pace.max_value = long
	var before := CLIMB_TOP / u_top
	var after := (long - CLIMB_TOP) / (1.0 - u_top)
	pace.add_point(Vector2(0, 0), before, before)
	pace.add_point(Vector2(u_top, CLIMB_TOP), (before + after) * 0.5, (before + after) * 0.5)
	pace.add_point(Vector2(1, long), after, after)
	var at := []
	var tilt := []
	for i in n + 1:
		var far := pace.sample(float(i) / n)
		at.append(line.sample_baked(far, true))
		var d := line.sample_baked(minf(far + 0.3, long), true) - line.sample_baked(maxf(far - 0.3, 0.0), true)   # (about as long as a dino's stance)
		tilt.append(atan2(d.y, Vector2(d.x, d.z).length() * signf(d.dot(on) + 0.0001)))
	_climb = {"from": a - CLIMB_FROM, "at": at, "tilt": tilt, "way": on, "foot": CLIMB_FROM / CLIMB_STEP, "top": (b - a + CLIMB_FROM) / CLIMB_STEP}


## How steep the climb is there (0 level, PI / 2 straight up), or -1 away from the wall.
func climbing(s: float) -> float:
	var i := piece_at(clampf(s, 0.0, length))
	var c := _climb_at(course[i], s - _starts[i])
	return maxf(0.0, _between(_climb.tilt, c)) if c >= 0.0 else -1.0


# ---- Flying off the top of the Waterfall Slide (Tune.RACEWAY.LEAP) ----

## How good a leap this much Fly makes: 0 (hardly any) to 1 (the longest).
static func leap_skill(fly: float) -> float:
	return sqrt(clampf(fly / float(Tune.RACEWAY.LEAP.BEST_AT), 0.0, 1.0))


static func leap_of(what: String, fly: float) -> float:
	var q: Array = Tune.RACEWAY.LEAP[what]
	return lerpf(q[0], q[1], leap_skill(fly))


## The leap over the falls at `s` with this much Fly: where it starts and where
## it comes down (m along the course), or nothing if there's none there.
func leap_at(s: float, fly: float) -> Vector2:
	var i := piece_at(s)
	if course.is_empty() or course[i] != "falls":
		return Vector2.ZERO
	var l := _leap_span()
	var out := Vector2(_starts[i] + l.x, _starts[i] + l.y + leap_of("RUN_OUT", fly))
	return out if s >= out.x and s < out.y else Vector2.ZERO


## The same along the Slide itself: its lip and its foot.
static var _leap := Vector2.ZERO

static func _leap_span() -> Vector2:
	if _leap == Vector2.ZERO:
		var pts: Array = net().edges.falls.pts
		var lip := 0
		while pts[lip + 1][1] > pts[0][1] - 0.5:
			lip += 1
		_leap = Vector2(lip * float(net().step), _slide_foot())
	return _leap


## The spot on the course a leaping dino is above: over the ground it goes at an
## even pace, though the falls themselves are steep.
func under(s: float, fly: float) -> float:
	var l := leap_at(s, fly)
	if l == Vector2.ZERO:
		return s
	if _leap_flat.is_empty():   # (how far over the ground, every quarter meter)
		var p := _flat(l.x)
		var far := 0.0
		var at := l.x
		while at < l.x + _leap_span().y - _leap_span().x + float(Tune.RACEWAY.LEAP.RUN_OUT[1]) + 0.5:
			var q := _flat(at)
			far += Vector2(q.x - p.x, q.z - p.z).length()
			_leap_flat.append(far)
			p = q
			at += 0.25
	var k := (l.y - l.x) / 0.25   # (how far over the ground this leap goes, and so far)
	var want := lerpf(_leap_flat[int(k)], _leap_flat[int(k) + 1], k - int(k)) * (s - l.x) / (l.y - l.x)
	var i := clampi(_leap_flat.bsearch(want), 1, _leap_flat.size() - 1)
	return l.x + 0.25 * (i - 1 + clampf(inverse_lerp(_leap_flat[i - 1], _leap_flat[i], want), 0.0, 1.0))

static var _leap_flat := PackedFloat32Array()


## Where a leaping dino is: springing off the top, then gliding down to the water.
func leap(s: float, fly: float, side := 0.0) -> Vector3:
	var l := leap_at(s, fly)
	var p := spot(under(s, fly), side)
	if l == Vector2.ZERO:
		return p
	var L: Dictionary = Tune.RACEWAY.LEAP
	var u := (s - l.x) / (l.y - l.x)
	var up := sin(minf(u / float(L.UP_BY), 1.0) * PI) if u < float(L.UP_BY) else 0.0
	p.y = lerpf(_flat(l.x).y, _flat(l.y).y, smoothstep(0.04, 1.03, u)) + leap_of("UP", fly) * up
	return p


## How steeply it's flying there (radians, up is positive).
func leap_slope(s: float, fly: float) -> float:
	var a := leap(s - 0.4, fly)
	var b := leap(s + 0.4, fly)
	return atan2(b.y - a.y, maxf(0.05, Vector2(b.x - a.x, b.z - a.z).length()))


## How steep it is there (radians, up is positive).
func slope(s: float) -> float:
	var a := spot(clampf(s - 0.7, 0.0, length))
	var b := spot(clampf(s + 0.7, 0.0, length))
	return atan2(b.y - a.y, maxf(0.05, Vector2(b.x - a.x, b.z - a.z).length()))


func _flat(s: float) -> Vector3:
	s = clampf(s, 0.0, length)
	var i := piece_at(s)
	return _on(course[i], s - _starts[i])


static func _on(id: String, s: float) -> Vector3:
	if _lines.is_empty():
		net()
	var p: PackedVector3Array = _lines[id]
	var t := clampf(s / float(_longs[id]), 0.0, 1.0) * (p.size() - 1)
	var i := mini(int(t), p.size() - 2)
	return p[i].lerp(p[i + 1], t - i)


static func _ahead_on(id: String, s: float) -> Vector3:
	return ((_on(id, s + 0.8) - _on(id, s - 0.8)) * Vector3(1, 0, 1)).normalized()


static func _yaw_at(id: String, s: float) -> float:
	var a := _ahead_on(id, s)
	return atan2(a.x, a.z)


## How high the ground is (m).
static func ground(p: Vector3) -> float:
	var g: Dictionary = net().ground
	var n := int(g.nx)
	var x: float = (p.x - g.x) / g.cell
	var z: float = (p.z - g.z) / g.cell
	var i := clampi(int(x), 0, n - 2)
	var j := clampi(int(z), 0, g.y.size() / n - 2)
	x = clampf(x - i, 0.0, 1.0)
	z = clampf(z - j, 0.0, 1.0)
	return maxf(0.0, lerpf(lerpf(g.y[j * n + i], g.y[j * n + i + 1], x), lerpf(g.y[(j + 1) * n + i], g.y[(j + 1) * n + i + 1], x), z))


# ---- Building the island ----

## The island is built once and kept, put away between races: building it for every race
## stopped phones for a moment each time. It comes in steps, so the Stadium can get
## it ready a bit at a time while a race is being picked (warm_up.gd).
static var _one: Raceway
var _steps: Array[Callable] = []
var _seated := ""                # which of your dinos are in the stands


static func _island() -> Raceway:
	if not is_instance_valid(_one):
		_one = Raceway.new()
		_one._steps = [_one._build_land, _one._sea, _one._build_sets, _one._build_hoops, _one._build_turntables]
		var all: Array = net().props
		for i in range(0, all.size(), 24):
			_one._steps.append(_one._build_trees.bind(all.slice(i, i + 24)))
	return _one


## The island, ready for a race, with `family` in the front seats.
static func open(family: Array) -> Raceway:
	while not get_ready(family):
		pass
	return _one


## Builds the next bit of it. True once it's all there.
static func get_ready(family: Array) -> bool:
	var me := _island()
	if not me._steps.is_empty():
		me._steps.pop_front().call()
		return false
	var who := str(family.map(func(d): return [d.species, d.color, d.size()]))
	if who != me._seated or not me.crowd:
		me._seated = who
		me.yours = family
		if me.crowd:
			me.crowd.free()
		me._fill_stands()
	return true


static func forget() -> void:
	if is_instance_valid(_one) and not _one.is_inside_tree():
		_one.free()
	_one = null


## After a race: everything back as it was, and kept for the next one.
func put_away() -> void:
	get_parent().remove_child(self)
	for q in _over:
		_fade_over(q, 0.0)
	_over.clear()
	for h: Node3D in _hoops.values():
		if h.has_meta("tween"):
			h.get_meta("tween").kill()
			h.remove_meta("tween")
		h.remove_meta("yours")
		h.scale = Vector3.ONE
		h.visible = true
	for t in _trees:
		if t[2] > 0.0:
			t[2] = 0.0
			t[0].visible = true
			for mi in Look.meshes(t[0]):
				Look.param(mi, "fade", 0.0, true)
	inside = false
	if _hill_f > 0.0:
		_hill_f = 0.0
		for mi in _hill:
			Look.param(mi, "fade", 0.0, true)
			mi.visible = true
	for f in _foams:
		f.visible = false
	crowd.excited = Tune.CROWD.IDLE
	crowd.only_near(false)


func _build_land() -> void:
	Look.outline(LINE).set_shader_parameter("min_k", 0.3)
	var land: Node3D = Look.file(DIR + "land.glb").instantiate()
	add_child(land)
	var grass := ShaderMaterial.new()
	grass.shader = load("res://shaders/toon.gdshader")
	grass.set_shader_parameter("use_vertex_color", false)
	grass.set_shader_parameter("use_texture", true)
	grass.set_shader_parameter("albedo_tex", load(DIR + "land.webp"))
	grass.set_shader_parameter("shadow_strength", 0.24)
	var road := ShaderMaterial.new()   # (all the roads are one shape: make_raceway.py "The roads")
	road.shader = load("res://shaders/raceway_track.gdshader")
	road.set_shader_parameter("half_wide", float(net().wide) * 0.5)
	road.set_shader_parameter("brush", load(DIR + "ripples.png"))
	var kerb := ShaderMaterial.new()
	kerb.shader = load("res://shaders/raceway_kerb.gdshader")
	for q in [["run", SURFACE.run, "#5fcf8d"], ["power", SURFACE.power, "#f27d7a"], ["shore", Color("#f3cf92"), "#6cc7ea"]]:
		road.set_shader_parameter(q[0], q[1])
		kerb.set_shader_parameter(q[0], Color(q[2]))
	var slide := ShaderMaterial.new()
	slide.shader = load("res://shaders/raceway_falls.gdshader")
	slide.set_shader_parameter("half_wide", float(net().wide) * 0.5)
	slide.set_shader_parameter("water", (WATER.deep as Color).lerp(WATER.shallow, 0.35))
	slide.set_shader_parameter("foot", _slide_foot())   # (where along it the water is, for the froth)
	for mi in Look.meshes(land):
		var flat: ShaderMaterial = {"Track": slide, "Road": road, "Kerb": kerb}.get(String(mi.name).get_slice("_", 0))
		if flat:
			mi.material_override = flat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else:
			mi.material_override = grass


func _build_sets() -> void:
	var sets: Node3D = Look.file(DIR + "sets.scn").instantiate()
	add_child(sets)
	for mi in Look.meshes(sets):
		var n := String(mi.name)
		mi.material_override = Look.glowing(LINE) if n.ends_with("_Glow") else Look.scenery(0.0 if n.ends_with("_Plain") else LINE)
		if n.begins_with("Clouds") or n.begins_with("Floor"):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if n.begins_with("CaveInside"):   # (shade inside)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
		if n.begins_with("Clouds"):
			Look.param(mi, "shadow_strength", 0.12)
		if n.begins_with("CaveHill"):
			_hill.append(mi)
		elif n.begins_with("Blades"):
			_blades.append(mi)
		elif n.begins_with("Start_") or n.begins_with("Gate_"):
			_arches[n] = mi
	_foam_round(sets.get_meta("foam", PackedVector3Array()))
	_mist_at_the_foot()


func _build_trees(some: Array) -> void:
	for p in some:
		var model: String = {"palm": "palm_tree"}.get(p[0], p[0])
		if model == "apple_tree":   # (in turns, all their shapes)
			var shapes: Array = Tune.PLANT_SHAPES.tree
			model += shapes[absi(roundi(float(p[1]) + float(p[3]))) % shapes.size()]
		var tree: Node3D = Look.file("res://models/%s.glb" % model).instantiate()
		add_child(tree)
		tree.position = Vector3(p[1], p[2], p[3])
		tree.rotation.y = p[4]
		tree.scale = Vector3.ONE * float(p[5])
		Look.dress(tree, 0.0)   # (scenery: no ink line, like in the gardens)
		_trees.append([tree, 1.4 * float(p[5]), 0.0])


## Dinos in the stadium's seats (bake_raceway.gd's _stadium: 60 columns round
## it but for the four gates, four rows up).
func _fill_stands() -> void:
	var seats := []
	for i in 60:
		var a := TAU * (i + 0.5) / 60.0
		if absf(wrapf(a, 0.0, PI * 0.5) - PI * 0.25) > PI * 0.25 - 0.36:
			continue
		for t in 4:
			if randf() > Tune.CROWD.FULL:
				continue
			var out := Vector3(cos(a), 0, sin(a))
			seats.append({"at": out * (14.5 + t * 1.25) + Vector3.UP * (1.1 + 0.9 + t * 0.8), "turn": atan2(-out.x, -out.z), "block": int(a / (PI * 0.5)), "front": t == 0})
	crowd = Crowd.new()
	add_child(crowd)
	crowd.fill(seats, yours)
	crowd.excited = Tune.CROWD.IDLE


func _sea() -> void:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/raceway_sea.gdshader")
	m.set_shader_parameter("shore_map", load(DIR + "shore.png"))
	m.set_shader_parameter("ripples", load(DIR + "ripples.png"))
	for k in WATER:
		m.set_shader_parameter(k, WATER[k])
	for q in [[Vector2(165.0, 125.4), 0.0, m], [Vector2(1600, 1600), -0.4, null]]:
		var pl := PlaneMesh.new()
		pl.size = q[0]
		var mi := MeshInstance3D.new()
		mi.mesh = pl
		mi.position.y = q[1]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if q[2]:
			mi.material_override = q[2]
		else:
			var flat := StandardMaterial3D.new()
			flat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			flat.albedo_color = WATER.deep
			mi.material_override = flat
		add_child(mi)


## Foam round everything that stands or floats in the water, like the gardens'
## (there it's found from the scene's depth, too slow for a whole sea on a
## phone): solid white discs under it all, their edges lapping
## (raceway_foam.gdshader). `spots`: (x, how big round the thing is, z).
func _foam_round(spots: PackedVector3Array, parent: Node3D = self) -> void:
	if spots.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _foam_disc()
	mm.instance_count = spots.size()
	for i in spots.size():
		var r: float = spots[i].y + Tune.RACEWAY.FOAM
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(r, 1.0, r)), Vector3(spots[i].x, FOAM_Y, spots[i].z)))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = _foam_look()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


## A flat disc, 1 round; its edge is marked (UV.x 1) so the shader can move it.
static func _foam_disc() -> ArrayMesh:
	if not _disc:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var n := 28
		for i in n:
			for q in [[0.0, 0.0], [TAU * i / n, 1.0], [TAU * (i + 1) / n, 1.0]]:
				st.set_uv(Vector2(q[1], q[0]))
				st.add_vertex(Vector3(cos(q[0]), 0, sin(q[0])) * q[1])
		_disc = st.commit()
	return _disc


static func _foam_look() -> ShaderMaterial:
	if not _foam_mat:
		_foam_mat = ShaderMaterial.new()
		_foam_mat.shader = load("res://shaders/raceway_foam.gdshader")
	return _foam_mat


## The foam round the racers, wherever they're swimming in the sea.
func swimmers(racers: Array) -> void:
	while _foams.size() < racers.size():
		var mi := MeshInstance3D.new()
		mi.mesh = _foam_disc()
		mi.material_override = _foam_look()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_foams.append(mi)
	for i in _foams.size():
		var r = racers[i] if i < racers.size() else null
		_foams[i].visible = r != null and r.doing == "swim" and r.node.position.y < 0.35
		if _foams[i].visible:
			var k: float = Tune.SPECIES[r.data.species].scale
			_foams[i].position = Vector3(r.node.position.x, FOAM_Y, r.node.position.z)
			_foams[i].rotation.y = r.node.rotation.y
			_foams[i].scale = Vector3(0.56, 1.0, 0.76) * Vector3(k, 1.0, k)


## How far along the Waterfall Slide the sea is (m).
static func _slide_foot() -> float:
	var pts: Array = net().edges.falls.pts
	for i in pts.size():
		if pts[i][1] < 0.1:
			return i * float(net().step)
	return INF


## Spray and mist where the slide lands, the gardens' own (Look.mist) but
## thinner: dinos swim right through it, close to the camera.
func _mist_at_the_foot() -> void:
	var s := _slide_foot()
	var a := _ahead_on("falls", s)
	_mist = Look.mist(float(net().wide), Tune.RACEWAY.MIST)
	_mist.position = _on("falls", s) * Vector3(1, 0, 1) + a * 0.5
	_mist.rotation.y = atan2(a.x, a.z)
	add_child(_mist)
	var froth := PackedVector3Array()   # (and froth in uneven clumps along its foot)
	for i in 13:
		var p := _on("falls", s + 1.1 + 0.35 * sin(i * 2.4)) + Vector3(-a.z, 0, a.x) * (i - 6) * 0.68
		froth.append(Vector3(p.x, 0.55 + 0.25 * sin(i * 4.1), p.z))
	_foam_round(froth)


func _mesh(p: Node3D, m: Mesh, at: Vector3, c: Color, line := LINE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = Look.flat(c, line)
	mi.position = at
	p.add_child(mi)
	return mi


func _build_hoops() -> void:
	for id in net().edges:
		var e: Dictionary = net().edges[id]
		for i in e.get("rings", []).size():
			var h := Node3D.new()
			add_child(h)
			var s := float(e.rings[i])
			h.position = _on(id, s) + Vector3.UP * (Tune.RACEWAY.HOVER + 0.75)
			h.rotation.y = _yaw_at(id, s)
			var r: float = Tune.RACEWAY.HOOP * (0.94 if id == "canyon" else 1.0)
			var mi := MeshInstance3D.new()
			mi.mesh = RaceShapes.hoop(r, 0.21, Color("#ff9d5c") if id == "canyon" else Color("#ffcb45"))
			mi.material_override = Look.scenery(LINE)
			h.add_child(mi)
			_hoops["%s:%d" % [id, i]] = h


func hoop_at(s: float) -> Node3D:
	return _ring_hoop.get(s)


## Where the ways part: a big disc with an arrow on it that turns to the
## way that's open, and a striped barrier across each that's shut.
func _build_turntables() -> void:
	for z in ZONES:
		var at := _on(z, INF)
		var disc := CylinderMesh.new()
		disc.height = 0.3
		disc.radial_segments = 48
		disc.rings = 1
		var wide := FLOAT if z == "lagoon" else WIDE
		disc.top_radius = wide
		disc.bottom_radius = wide
		if z == "lagoon":
			_foam_round(PackedVector3Array([Vector3(at.x, wide, at.z)]))
		var rim := _mesh(self, disc, at + Vector3.UP * (DISC - 0.17), Color.WHITE)
		var top := disc.duplicate()
		top.top_radius = wide - 0.45
		top.bottom_radius = wide - 0.45
		_mesh(self, top, at + Vector3.UP * (DISC - 0.15), SKILLS[net().edges[z].skill].lerp(Color.WHITE, 0.25), 0.0)
		rim.set_meta("disc", z)
		var arrow := Node3D.new()
		add_child(arrow)
		arrow.position = at + Vector3.UP * (DISC + 0.03)
		var shaft := BoxMesh.new()
		shaft.size = Vector3(1.5, 0.06, 4.4)
		_mesh(arrow, shaft, Vector3(0, 0, -0.95), Color("#fffaf0"))
		var tip := PrismMesh.new()
		tip.size = Vector3(3.9, 2.8, 0.06)
		_mesh(arrow, tip, Vector3(0, 0, 2.4), Color("#fffaf0")).rotation.x = PI * 0.5
		_arrows[z] = arrow
		for w in WAYS[z] + [z + "_home"]:
			var g := Node3D.new()
			add_child(g)
			var s := _barrier_at(z, w)
			g.position = _on(w, s)
			g.position.y = maxf(at.y, ground(g.position))
			g.rotation.y = _yaw_at(w, s)
			var posts := MeshInstance3D.new()
			posts.mesh = RaceShapes.barrier()
			posts.material_override = Look.scenery(LINE)
			g.add_child(posts)
			var bar := BoxMesh.new()
			bar.size = Vector3(0.62, 0.46, 0.16)
			for k in 11:
				_mesh(g, bar, Vector3((k - 5) * 0.62, 1.12, 0), Color("#f0606a") if k % 2 == 0 else Color.WHITE)
			Look.fuse(g)
			_gates[w] = g


## How far along a way its barrier stands: just far enough to be out of the
## lanes of the other ways from the same turntable.
func _barrier_at(z: String, w: String) -> float:
	var s := 6.4
	while s < 12.0:
		var a := _ahead_on(w, s)
		var clear := true
		for o in WAYS[z] + [z + "_home"]:
			for side in [-3.7, 0.0, 3.7]:
				var p: Vector3 = _on(w, s) + Vector3(-a.z, 0, a.x) * side
				if o != w and Array(_lines[o]).any(func(q): return Vector2(q.x - p.x, q.z - p.z).length_squared() < 21.0):
					clear = false
		if clear:
			break
		s += 0.4
	return s


# ---- The course, drawn over the tracks (the map before a race) ----

func show_line(on: bool) -> void:
	if _line:
		_line.queue_free()
		_line = null
	if not on:
		return
	_line = Node3D.new()
	add_child(_line)
	for layer in [[2.6, Ui.INK, 0.0], [2.0, Color.WHITE, 0.25], [1.4, null, 0.5]]:
		for id in course:
			var e: Dictionary = net().edges[id]
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
			var n: int = e.pts.size()
			for i in range(0, n, 2):
				var s: float = float(e.m) * i / (n - 1)
				var a := _ahead_on(id, s)
				var side: Vector3 = Vector3(-a.z, 0, a.x) * layer[0] * 0.5
				for q in [-1.0, 1.0]:
					st.add_vertex(_on(id, s) + side * q)
			var mi := MeshInstance3D.new()
			mi.mesh = st.commit()
			var m := StandardMaterial3D.new()
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.no_depth_test = true
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.render_priority = 10 + int(layer[2] * 8.0)
			m.albedo_color = layer[1] if layer[1] != null else SKILLS[e.skill]
			mi.material_override = m
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_line.add_child(mi)


# ---- This race's way ----

## Flags down both sides of every piece this race runs along, in its skill's
## color (balloons where it flies, flags on floats in the water); at each
## place it goes on to another piece, arrows running that way and a sign with
## its name.
func dress_route() -> void:
	for q in _over:
		_fade_over(q, 0.0)
	_over.clear()
	for i in course.size():
		if course[i] in ZONES:
			_over.append([_starts[i] + float(net().start), [_arches["Start_" + course[i]]], 0.0])
	if _route:
		_route.queue_free()
	_route = Node3D.new()
	add_child(_route)
	var poles: Array = []
	var cloths: Array = []
	var floats: Array = []
	var balloons: Array = []
	var others := {}   # (points of every track, to keep flags off them)
	for id in net().edges:
		var few := PackedVector2Array()
		var line: PackedVector3Array = _lines[id]
		for i in range(0, line.size(), 5):
			few.append(Vector2(line[i].x, line[i].z))
		others[id] = few
	for k in course.size():
		var id: String = course[k]
		var e: Dictionary = net().edges[id]
		var c: Color = SKILLS[e.skill].lightened(0.12)
		var gap: float = Tune.RACEWAY.FLAG_EVERY
		var n := int(float(e.m) / gap)
		for i in n:
			var s := (i + 0.5) * float(e.m) / n
			var doing := ""
			for d in e.does:
				if s >= d[1]:
					doing = d[0]
			if doing == "climb" or id == "cave" and s > e.tunnel[0] - 1.5 and s < e.tunnel[1] + 1.5:
				continue
			var a := _ahead_on(id, s)
			var right := Vector3(-a.z, 0, a.x)
			for side in [-1.0, 1.0]:
				var p := _on(id, s)
				if doing == "fly":
					if course.any(func(o): return o != id and Array(others[o]).any(func(q): return q.distance_squared_to(Vector2(p.x, p.z) + Vector2(right.x, right.z) * side * 5.6) < 25.0)):
						continue   # (in the way of the next piece)
					balloons.append([p + right * side * 5.6 + Vector3.UP * (1.2 + 0.5 * (i % 2)), c if i % 2 else GOLD])
					continue
				var y := p.y
				p += right * side * (4.25 if id == "bridge" else 5.0)
				var clear := true
				for o in others:
					if o == id:
						continue
					for q in others[o]:
						if q.distance_squared_to(Vector2(p.x, p.z)) < 25.0:
							clear = false
							break
					if not clear:
						break
				if not clear:
					continue
				p.y = ground(p)
				if id == "bridge" and y - p.y > 0.5:
					p.y = y   # (on the bridge's own posts)
				if p.y < 0.12:
					p.y = 0.0
					floats.append([p, Color.WHITE])
				elif absf(p.y - y) > 3.0:
					continue   # (down a cliff)
				poles.append([p, Color.WHITE])
				cloths.append([p, c if i % 2 == 0 else GOLD, atan2(a.x, a.z)])
	_many(_route, RaceShapes.flagpole(), poles, Vector3.ZERO)
	_many(_route, RaceShapes.pennant(), cloths, Vector3(0, 1.90, 0), true)
	_many(_route, RaceShapes.float_ring(), floats, Vector3.ZERO)
	var round_them := PackedVector3Array()
	for q in floats:
		round_them.append(Vector3(q[0].x, 0.5, q[0].z))
	_foam_round(round_them, _route)
	_mist.visible = "falls" in course
	_mist.emitting = _mist.visible
	_balloons = Node3D.new()
	_route.add_child(_balloons)
	_many(_balloons, RaceShapes.balloon(), balloons, Vector3.ZERO)
	for k in range(1, course.size()):
		_arrows_at(k)
		_sign(k)


## Lots of the same shape: [where, color, (which way)] each.
func _many(parent: Node3D, mesh: Mesh, spots: Array, up: Vector3, pennant := false) -> void:
	if spots.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = spots.size()
	for i in spots.size():
		var b := Basis.IDENTITY
		var at: Vector3 = spots[i][0] + up
		if pennant:   # (pointing back from the pole, the way the wind of the race blows it)
			b = Basis(Vector3.UP, spots[i][2] - PI * 0.5 + 0.35 + PI)
			at += b * Vector3(0.05, 0, 0)
		mm.set_instance_transform(i, Transform3D(b, at))
		mm.set_instance_color(i, spots[i][1])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # (lots of little ones: easier on phones)
	mi.material_override = Look.scenery(LINE)
	if pennant:   # (cloth: bright from every side)
		mi.material_override = mi.material_override.duplicate()
		mi.material_override.set_shader_parameter("shadow_strength", 0.10)
	parent.add_child(mi)


## Arrows running over the ground into the next piece, before and after the
## place they meet.
func _arrows_at(k: int) -> void:
	var c: Color = SKILLS[net().edges[course[k]].skill]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/raceway_arrows.gdshader")
	m.set_shader_parameter("tint", c)
	for part in [Vector2(_starts[k] - 15.0, _starts[k] - 5.0), Vector2(_starts[k] + 5.0, _starts[k] + 17.0)]:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		var n := 24
		for i in n + 1:
			var s: float = lerpf(part.x, part.y, float(i) / n)
			var a := ahead(s)
			var p := _flat(s) + Vector3.UP * 0.16
			for q in [-1.0, 1.0]:
				st.set_color(Color(1, 1, 1, 0.92 * smoothstep(0.0, 0.2, float(i) / n) * smoothstep(1.0, 0.8, float(i) / n)))
				st.set_uv(Vector2(1.7 * q, s))
				st.add_vertex(p + Vector3(-a.z, 0, a.x) * 1.7 * q)
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_route.add_child(mi)


## A sign over the track with the name of the piece ahead: on posts of its
## own, over an area's arch, or held up by balloons out over the sea.
func _sign(k: int) -> void:
	var id: String = course[k]
	var e: Dictionary = net().edges[id]
	var zone: bool = id in ZONES
	var s: float = float(net().start) if zone else (float(e.tunnel[0]) - 0.45 if id == "cave" else 9.5)
	var p := _on(id, s)
	var n := Node3D.new()
	_route.add_child(n)
	n.position = p + Vector3.UP * (7.7 if zone else 6.6)
	_over.append([_starts[k] + s, [n], 0.0])
	n.rotation.y = _yaw_at(id, s) + PI   # (facing whoever's coming)
	var c: Color = SKILLS[e.skill].lightened(0.1)
	var board := BoxMesh.new()
	board.size = Vector3(8.4, 1.5, 0.26)
	_mesh(n, board, Vector3.ZERO, c)
	var rim := BoxMesh.new()
	rim.size = Vector3(8.8, 1.9, 0.16)
	_mesh(n, rim, Vector3(0, 0, -0.06), Color.WHITE)
	var l := Label3D.new()
	l.text = e.name
	l.font = Ui.title_font()
	l.font_size = 120
	l.outline_size = 26
	l.outline_modulate = Ui.INK
	l.pixel_size = minf(0.0088, 7.6 / maxf(1.0, Ui.title_font().get_string_size(e.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 120).x))
	l.position = Vector3(0, 0, 0.16)
	n.add_child(l)
	if zone or id == "cave":
		return
	if ground(p) > p.y - 2.5 or p.y < 0.6:
		var post := CylinderMesh.new()
		post.top_radius = 0.2
		post.bottom_radius = 0.2
		post.radial_segments = 12
		post.height = 8.4
		for side in [-4.7, 4.7]:
			_mesh(n, post, Vector3(side, -3.3, -0.05), Color.WHITE)
	else:
		var ball := SphereMesh.new()
		ball.radius = 0.95
		ball.height = 2.2
		for side in [-3.6, 0.0, 3.6]:
			_mesh(n, ball, Vector3(side, 2.0 + (0.3 if side == 0.0 else 0.0), 0), [Color("#f4989a"), GOLD, Color("#8bd7ea")][int(side / 3.6) + 1])


## Something more to go under, `s` meters along (the words on an arch).
func overhead(s: float, nodes: Array) -> void:
	_over.append([s, nodes, 0.0])


func gate_of(home: String) -> Node3D:
	return _arches["Gate_" + home.trim_suffix("_home")]


## Arches and signs fade as your dino goes under them, so the camera behind
## it doesn't run into them; they're back once it's well past.
func clear_overhead(s: float, delta: float) -> void:
	for q in _over:
		if not q[1].all(func(n): return is_instance_valid(n)):
			continue
		var goal := 1.0 if s > q[0] - 1.5 and s < q[0] + 13.0 else 0.0
		if goal != q[2]:
			_fade_over(q, move_toward(q[2], goal, delta * 4.5))


func _fade_over(q: Array, f: float) -> void:
	q[2] = f
	for n in q[1]:
		if not is_instance_valid(n):
			continue
		var all: Array = [n]
		all.append_array(n.find_children("*", "", true, false))
		n.visible = f < 1.0
		for m in all:
			if m is Label3D:
				m.modulate.a = 1.0 - f
				m.outline_modulate.a = 1.0 - f
			elif m is MeshInstance3D:
				Look.param(m, "fade", f, true)


## How far the way turns at the start of piece `k`, for an arrow on screen
## (radians, right is positive).
func turn_into(k: int) -> float:
	var a := ahead(_starts[k] - 7.0)
	var b := (_flat(_starts[k] + 13.0) - _flat(_starts[k] - 4.0)) * Vector3(1, 0, 1)
	return Vector2(a.x, a.z).angle_to(Vector2(b.x, b.z))


func start_of(k: int) -> float:
	return _starts[k]


# ---- Living scenery ----

func _process(delta: float) -> void:
	_t += delta
	if _balloons:
		_balloons.position.y = sin(_t * 1.6) * 0.18
	for b in _blades:
		b.rotation.z += delta * 1.1
	for z in _arrow_to:
		_arrows[z].rotation.y = lerp_angle(_arrows[z].rotation.y, _arrow_to[z], 1.0 - exp(-9.0 * delta))
	for w in _gate_to:
		var k := move_toward(_gates[w].scale.x, maxf(0.001, _gate_to[w]), delta * 5.0)
		_gates[w].scale = Vector3.ONE * k
		_gates[w].visible = k > 0.01
	var f := move_toward(_hill_f, 1.0 if inside else 0.0, delta * 3.0)
	if f != _hill_f:
		_hill_f = f
		for mi in _hill:
			Look.param(mi, "fade", f, true)
			mi.visible = f < 1.0


## A rival right in front of the camera fades out of the way too.
func clear_racer(r: Racer, cam: Vector3) -> void:
	var f := smoothstep(5.6, 3.6, r.global_position.distance_to(cam - Vector3.UP * 2.0))
	var was: float = r.get_meta("fade", 0.0)
	if absf(f - was) > 0.02 or f != was and f in [0.0, 1.0]:
		r.set_meta("fade", f)
		r.visible = f < 1.0
		for mi in Look.meshes(r):
			if mi.material_override is ShaderMaterial or mi.mesh and mi.get_active_material(0) is ShaderMaterial:
				Look.param(mi, "fade", f, true)


## Trees between the camera and your dino fade out of the way.
func clear_view(cam: Vector3, dino: Vector3, delta: float) -> void:
	var a := Vector2(cam.x, cam.z)
	var b := Vector2(dino.x, dino.z)
	for t in _trees:
		var p := Vector2(t[0].position.x, t[0].position.z)
		var goal := 0.0
		if p.distance_squared_to(a) < 900.0 and p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b)) < t[1] + 0.7:
			goal = 1.0
		if goal != t[2]:
			t[2] = move_toward(t[2], goal, delta * 5.0)
			t[0].visible = t[2] < 1.0
			for mi in Look.meshes(t[0]):
				Look.param(mi, "fade", t[2], true)
