# Drafts of smaller, softer accent colors with a band at their edge (A is in the game now). Made for the dino skin as it was before that, so it needs that version of godot/ to run:
# Drafts of smaller, softer accent colors with a thin band at their edge, on the game's own dinos in a studio (the game's own files aren't touched):
#   godot --path godot --script <this file> -- --check OUT VIEWS "name|species=blob|paint=A|lean=swim:1|color=#..|accent=90;..."
# paint: today, or one of PAINTS. Every number is a share of today's fade, measured in meters or shares of the part below.
# FADE: the accent is gone by here and all there by here; MOST: how strong it gets; BAND: its middle, how wide; EDGE: how soft its edges are
const PAINTS := {
	"A": {"leg": [0.150, 0.03], "tail": [0.70, 0.97], "hand": [0.55, 0.95], "frill": [0.12, 0.0], "most": 1.0, "leg_band": [0.165, 0.075], "tail_band": [0.68, 0.15], "hand_band": [0.52, 0.22], "frill_band": [0.150, 0.085], "band_most": 1.0, "vivid": [1.35, 0.42, -0.04]},   # a soft band of a more vivid version of the main color
	"B": {"leg": [0.20, 0.045], "tail": [0.58, 0.97], "hand": [0.42, 0.95], "frill": [0.205, 0.04], "most": 1.0, "leg_band": [0.190, 0.034], "tail_band": [0.63, 0.05], "hand_band": [0.50, 0.09], "frill_band": [0.215, 0.027], "band_most": 1.0, "pale": 1.0},   # a band of the wings' color
	"C": {"leg": [0.20, 0.045], "tail": [0.58, 0.97], "hand": [0.42, 0.95], "frill": [0.205, 0.04], "most": 1.0, "leg_band": [0.190, 0.034], "tail_band": [0.63, 0.05], "hand_band": [0.50, 0.09], "frill_band": [0.215, 0.027], "band_most": 1.0},   # a band of the accent color
}
const LEG := {"flyno": 0.42, "run_dino": 0.50, "": 0.36}   # (tools/accents.py: how high up a leg's color goes today)
const NEW := """
uniform float redo = 0.0;
uniform vec2 fade_at = vec2(0.0, 1.0);
uniform float fade_most = 1.0;
uniform vec4 band = vec4(0.0);     // its middle, half its width, how strong, how soft its edges are
uniform float band_pale = 0.0;
uniform float band_vivid = 0.0;
uniform vec4 band_color : source_color = vec4(1.0);
float even(float x) { return 0.5 - sin(asin(clamp(1.0 - 2.0 * x, -1.0, 1.0)) / 3.0); }
float stripe(float t, float at, float half_wide) {
	float soft = max(fwidth(t), band.w);
	return 1.0 - smoothstep(half_wide - soft * 0.5, half_wide + soft * 0.5, abs(t - at));
}
"""
const OLD_TINT := "	tint = max(tint, max("
const NEW_TINT := """	float on_band = 0.0;
	float airy = 0.0;
	if (redo > 0.5 && accent_in >= 0.0) {
		float t = even(max(extra.x, 0.0));
		float f = clamp((t - fade_at.x) / (fade_at.y - fade_at.x), 0.0, 1.0);
		tint = f * f * (3.0 - 2.0 * f) * fade_most;
		if (band.z > 0.0) {
			on_band = stripe(t, band.x, band.y);
			on_band *= band.z;
		}
		airy = 4.0 * tint * (1.0 - tint) * 0.14;   // (halfway, two colors far apart go muddy: a breath of the wings' color keeps it light)
		if (band_vivid > 0.5) { airy = 0.0; } else if (band_pale < 0.5) { tint = max(tint, on_band); }
	}
	tint = max(tint, max("""
const VIEWS := {"front": [0.62, 0.12, 1.04, 6.9], "face": [0.0, 0.08, 1.04, 6.2], "above": [0.5, 0.65, 1.5, 3.4], "mug": [0.55, -0.05, 1.42, 5.2], "nose": [0.0, 0.0, 1.35, 3.2], "cheek": [1.1, 0.0, 1.35, 5.4], "side": [PI / 2, 0.04, 1.04, 7.4], "back": [PI - 0.7, 0.22, 1.0, 6.6],
	"feet": [0.45, 0.42, 0.25, 2.6], "head": [0.7, 0.10, 1.55, 4.4], "headb": [2.3, 0.20, 1.55, 4.4], "game": [0.75, 0.62, 0.86, 7.2], "top": [2.4, 0.9, 0.9, 6.4], "tail": [1.75, -0.05, 0.75, 3.0], "rear": [2.2, 0.15, 0.8, 4.6]}
const OWN := {"": "#80a8a0", "swim": "#7eb4d8", "fly": "#b7a0dc", "run": "#93c98d", "power": "#dd9086"}
func _initialize(): call_deferred("_go")
func _go():
	var a := OS.get_cmdline_user_args()
	var DD = load("res://scripts/dino_data.gd"); var T = load("res://scripts/tune.gd"); var RC = load("res://scripts/racer.gd"); var L = load("res://scripts/look.gd"); var G = root.get_node("Game")
	var vp := SubViewport.new(); vp.size = Vector2i(720, 720); vp.own_world_3d = true; vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; root.add_child(vp)
	var we := WorldEnvironment.new(); we.environment = Environment.new(); var e = we.environment
	e.background_mode = Environment.BG_COLOR; e.background_color = Color("#efe9f7"); e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("#fff4ea"); e.ambient_light_energy = 0.55; e.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED; vp.add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-48, -32, 0); sun.light_energy = 0.8; sun.shadow_enabled = true; vp.add_child(sun)
	var cam := Camera3D.new(); cam.fov = 28.0; vp.add_child(cam)
	var sh: Shader = load("res://shaders/toon_dino.gdshader")
	var code := sh.code.replace("varying vec4 mask;", NEW + "varying vec4 mask;").replace(OLD_TINT, NEW_TINT)
	code = code.replace("	c = mix(c, accent_color.rgb, tint);", "	c = mix(c, band_color.rgb, on_band * band_vivid);\n	c = mix(c, accent_color.rgb, tint);")
	code = code.replace("	c = mix(c, nail_color.rgb, nail);", "	c = mix(c, wing_color.rgb, max(airy * (1.0 - on_band), on_band * band_pale));\n	c = mix(c, nail_color.rgb, nail);")
	assert(code.contains("on_band * band_pale") and code.contains("float on_band"))
	sh.code = code
	for one: String in a[3].split(";"):
		var o := {}
		for q in one.split("|"): o[q.get_slice("=", 0)] = q.substr(q.find("=") + 1)
		var d = DD.new(); d.species = o.get("species", "blob"); d.baby = false; d.grow = 1.0; d.id = "abc"; d.name = "T"; d.age_min = 2.0 * G.year_min
		for s in T.STATS: d.grades[s] = "C"; d.exp[s] = 0; d.levels[s] = 0; d.stats[s] = 0
		d.stats.fly = int(o.get("fly", 30))
		var lead := ""; var best := 0.0
		for q in String(o.get("lean", "")).split(",", false):
			var v := float(q.get_slice(":", 1)); d.align[q.get_slice(":", 0)] = v
			if v > best: best = v; lead = q.get_slice(":", 0)
		for q in String(o.get("wear", "")).split(",", false): d.accessories[q.get_slice(":", 0)] = q.get_slice(":", 1) + ":" + load("res://scripts/gear.gd").default_color(q.get_slice(":", 1))
		if o.has("dragon"):
			for i in int(o.dragon.get_slice(",", 1)): d.eat_dragonfruit(o.dragon.get_slice(",", 0))
		if o.has("face"): d.face = {"eyes": o.face.get_slice(",", 0), "mouth": o.face.get_slice(",", 1)}
		d.color = o.get("color", OWN[lead]); d.accent = int(o.get("accent", -1))
		var turn := Node3D.new(); vp.add_child(turn); turn.scale = Vector3.ONE * 1.12
		var r = RC.new(); turn.add_child(r); r.setup(d); r._next_blink = 99.0; turn.add_child(L.contact_shadow(1.0))
		print("lean ", d.leaning(), " ", d.leaning_words())
		_repaint(r, d.species, o.get("paint", "today"), L, d.leaning(), d)
		if o.has("poke"): r.set_process(false)
		for v: String in a[2].split(","):
			var q: Array = VIEWS[v]; turn.rotation.y = q[0]
			var at := Vector3(0, q[2], 0) if v != "feet" else Vector3(0.12, 0.2, 0.25)
			if v == "tail": at = Vector3(-0.8, 0.75, 0)
			cam.look_at_from_position(at + Vector3(0, sin(q[1]), cos(q[1])) * q[3], at)
			for i in 3: await process_frame
			await RenderingServer.frame_post_draw
			vp.get_texture().get_image().save_png("%s/%s_%s.png" % [a[1], one.get_slice("|", 0), v])
		turn.free()
	quit()


func _repaint(r: Node, who: String, paint: String, L, lean: Dictionary, d) -> void:   # (long legs stretch the band)
	if not PAINTS.has(paint): return
	var p: Dictionary = PAINTS[paint]
	for mi: MeshInstance3D in r.find_children("*", "MeshInstance3D", true, false):
		var m = L.own(mi)
		if m == null or m.shader == null or not m.shader.resource_path.ends_with("toon_dino.gdshader"): continue
		var n := String(mi.name); var kind := ""
		if n == "TailBall": continue
		if n == "Tail": kind = "tail"
		elif n.begins_with("Leg"): kind = "hand" if who == "swim_dino" or (who == "run_dino" and n[3] == "F") else "leg"
		elif n == "Body" and who == "triceratops": kind = "frill"
		if kind == "frill": mi.mesh = _smooth(mi.mesh)
		L.param(mi, "redo", 1.0)
		if kind == "":   # (spikes, crests, fins: only the fade, and it starts nearer the tip)
			L.param(mi, "fade_at", Vector2(-0.6, 0.6) if n.contains("Web") else Vector2(0.38, 1.0)); L.param(mi, "fade_most", 0.95); continue
		var top: float = LEG.get(who, LEG[""])
		var to := func(v: float) -> float:   # (where that is along today's fade: 0 its start, 1 all accent)
			match kind:
				"leg": return 1.0 - (v - 0.03) / (top - 0.03)
				"tail": return (v - 0.08) / 0.89
				"hand": return v / 0.95
			return 1.0 - v / 0.36
		var per: float = {"leg": (lerpf(1.4, 0.62, clampf(lean.get("run", 0.0) + lean.get("fly", 0.0), 0.0, 1.0)) if who == "run_dino" else 1.0) / (top - 0.03), "tail": 1.0 / 0.89, "hand": 1.0 / 0.95, "frill": 1.0 / 0.36}[kind]
		var b: Array = p[kind + "_band"]
		L.param(mi, "fade_at", Vector2(to.call(p[kind][0]), to.call(p[kind][1]))); L.param(mi, "fade_most", p.most)
		L.param(mi, "band", Vector4(to.call(b[0]), b[1] * per * 0.5, p.band_most, b[1] * per * (1.0 if p.has("vivid") else 0.22)))
		if p.has("vivid"):
			L.param(mi, "band_vivid", 1.0); L.param(mi, "band_color", _vivid(Color(d.color), L.accent(Color(d.color), d.accent_turn()), p.vivid))
		L.param(mi, "band_pale", p.get("pale", 0.0))


## The frill's fade with its corners smoothed out, so a band round it runs in one soft curve.
var _smoothed: Mesh
func _smooth(old: ArrayMesh) -> Mesh:
	if _smoothed: return _smoothed
	var arr := old.surface_get_arrays(0); var P: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]; var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]; var tri: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var ids := {}; var who := PackedInt32Array(); var t := PackedFloat32Array()
	for i in P.size():
		var k := P[i].snappedf(0.0005)
		if not ids.has(k):
			ids[k] = t.size(); t.append(0.5 - sin(asin(clampf(1.0 - 2.0 * uv[i].x, -1.0, 1.0)) / 3.0))
		who.append(ids[k])
	var at: Array = ids.keys(); var grid := {}   # (every point takes the middle of what's around it, nearer ones counting more)
	for i in at.size():
		var c := Vector3i((at[i] / 0.05).floor())
		if not grid.has(c): grid[c] = PackedInt32Array()
		grid[c].append(i)
	for pass_n in 3:
		var new := t.duplicate()
		for i in at.size():
			if at[i].y < 0.72: continue
			var c := Vector3i((at[i] / 0.05).floor()); var sum := 0.0; var n := 0.0
			for x in range(-2, 3): for y in range(-2, 3): for z in range(-2, 3):
				for k in grid.get(c + Vector3i(x, y, z), PackedInt32Array()):
					var w := exp(-at[i].distance_squared_to(at[k]) / 0.0032); sum += t[k] * w; n += w
			new[i] = sum / n
		t = new
	for i in uv.size():
		var v := clampf(t[who[i]] * 1.0, 0.0, 1.0); uv[i].x = v * v * (3.0 - 2.0 * v)
	arr[Mesh.ARRAY_TEX_UV] = uv
	var out := ArrayMesh.new(); out.blend_shape_mode = old.blend_shape_mode
	for i in old.get_blend_shape_count(): out.add_blend_shape(old.get_blend_shape_name(i))
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, old.surface_get_blend_shape_arrays(0))
	out.surface_set_material(0, old.surface_get_material(0))
	_smoothed = out
	return out


## The main color, richer: more colorful, a touch deeper, and leaning a little away from the accent color
## (gray, white and brown dinos have hardly any color to make richer: theirs leans on the accent color instead).
func _vivid(main: Color, tip: Color, by: Array) -> Color:
	var away := -signf(wrapf(tip.ok_hsl_h - main.ok_hsl_h, -0.5, 0.5)) * 0.022
	var c := Color.from_ok_hsl(fposmod(main.ok_hsl_h + away, 1.0), clampf(maxf(main.ok_hsl_s * by[0], by[1]), 0.0, 0.8), clampf(main.ok_hsl_l + by[2], 0.45, 0.82))
	var plain := 1.0 - smoothstep(0.12, 0.3, main.ok_hsl_s)
	return c.lerp(Color.from_ok_hsl(tip.ok_hsl_h, clampf(maxf(tip.ok_hsl_s * by[0], by[1]), 0.0, 0.8), clampf(tip.ok_hsl_l + by[2], 0.45, 0.82)), plain)
