extends SceneTree
## Concept only: other kinds of sheen for the shiny dinos, on the game's own dinos in a studio. The game's own files aren't touched, and no save either.
## godot --path godot --script ../concepts/sheen/show_concept.gd -- --check OUT_FOLDER "name|species=blob|sheen=3|color=#..|accent=90|views=front+game|film=48;…"
## (Made for the dino skin as it was before Pearl and Opal: it needs that version of godot/ to run.)
## sheen: 0 plain, 1 to 9 (LOOKS), "shiny" and "jewel" as they are in the game today
const LOOKS := ["plain", "satin", "pearl", "stardust", "velvet", "pebbly scales", "pearly scales", "pearl with white stardust", "pearl with shell-colored stardust", "pearl with real glitter"]
const VIEWS := {   # turned, how high the camera is (radians), what height it looks at, how far
	"front": [0.62, 0.12, 1.04, 6.7], "head": [0.62, 0.12, 1.36, 4.9], "back": [2.35, 0.26, 1.0, 6.6], "side": [1.5, 0.06, 1.0, 7.0], "game": [0.75, 0.62, 0.86, 7.2], "close": [0.80, 0.14, 1.30, 4.4], "far": [0.75, 0.62, 0.86, 34.0]}
const TOP := """
uniform int sheen = 0;
uniform float sheen_much = 1.0;   // legs get less: the glow would show where they join the body
varying vec3 v_obj;
varying vec3 v_tilt;    // real glitter (9): which way the fleck here faces…
varying vec4 v_fleck;   // …its color, and how much of it is here
varying float v_star;   // …and a little four-pointed gleam round it, for when it flashes brightest
vec3 hash33(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.xxy + p.yxx) * p.zyx);
}
float noise(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f); i += 57.0;
	return mix(mix(mix(hash33(i).x, hash33(i + vec3(1, 0, 0)).x, f.x), mix(hash33(i + vec3(0, 1, 0)).x, hash33(i + vec3(1, 1, 0)).x, f.x), f.y),
		mix(mix(hash33(i + vec3(0, 0, 1)).x, hash33(i + vec3(1, 0, 1)).x, f.x), mix(hash33(i + vec3(0, 1, 1)).x, hash33(i + vec3(1, 1, 1)).x, f.x), f.y), f.z);
}
// The nearest of a scatter of points: the way to it, and its random numbers.
vec3 near1(vec3 p, out vec3 who) {
	vec3 c = floor(p); vec3 f = fract(p); float d = 9.0; vec3 to = vec3(9.0); who = vec3(0.0);
	for (int x = -1; x <= 1; x++) for (int y = -1; y <= 1; y++) for (int z = -1; z <= 1; z++) {
		vec3 o = vec3(float(x), float(y), float(z)); vec3 h = hash33(c + o + 57.0);
		vec3 l = o + 0.2 + h * 0.6 - f;
		if (dot(l, l) < d) { d = dot(l, l); to = l; who = h; }
	}
	return to;
}
// The nearest two of a scatter of points: how far, and the nearest one's own random numbers.
vec2 near2(vec3 p, out vec3 who) {
	vec3 c = floor(p); vec3 f = fract(p); vec2 d = vec2(9.0); who = vec3(0.0);
	for (int x = -1; x <= 1; x++) for (int y = -1; y <= 1; y++) for (int z = -1; z <= 1; z++) {
		vec3 o = vec3(float(x), float(y), float(z)); vec3 h = hash33(c + o + 57.0);
		float l = length(o + 0.2 + h * 0.6 - f);
		if (l < d.x) { d.y = d.x; d.x = l; who = h; } else if (l < d.y) { d.y = l; }
	}
	return d;
}
// Round the pastels of the inside of a shell: pink, cream, sky, lavender.
vec3 shell(float t) {
	t = fract(t) * 4.0;
	vec3 q[5] = {vec3(1.0, 0.50, 0.68), vec3(1.0, 0.76, 0.60), vec3(0.48, 0.86, 0.98), vec3(0.62, 0.56, 1.0), vec3(1.0, 0.50, 0.68)};
	int i = int(t); return mix(q[i], q[i + 1], smoothstep(0.0, 1.0, fract(t)));
}
"""
const FRAG := """
	float nv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 up = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 light_one = mix(c, vec3(1.0), 0.55);
	float skin = 1.0 - nail;
	// (Nothing can be lighter than white: a very pale dino is painted a little deeper, so there's room for the sheen to show.)
	float white_one = smoothstep(0.68, 0.85, dot(main_color.rgb, vec3(0.3, 0.6, 0.1))) * (1.0 - wing) * skin;
	if (sheen > 0) {
		c *= mix(vec3(1.0), vec3(0.88, 0.885, 0.92), white_one);
		ALBEDO = c;
	}
	if (sheen == 1) {
		EMISSION += light_one * pow(1.0 - nv, 2.2) * 0.10;
	} else if (sheen == 2 || sheen >= 7) {
		float edge = smoothstep(0.10, 0.80, 1.0 - nv);
		vec3 p = shell(edge * 0.75 + up.y * 0.35 + 0.1);
		ALBEDO = mix(c, mix(p, c * p * 1.5, 0.35), (0.05 + 0.47 * edge) * skin);
		EMISSION += p * edge * 0.10 * skin;
	} else if (sheen == 4) {
		float fuzz = pow(1.0 - nv, 1.4);
		float grain = 0.95 + 0.10 * noise(v_obj * 70.0);
		vec3 deep = c * mix(vec3(1.0), c / max(max(c.r, max(c.g, c.b)), 0.001), 0.35) * 0.92;
		ALBEDO = mix(c, mix(deep, c, fuzz) * mix(1.0, grain, 0.5), skin);
		EMISSION += mix(c, light_one, 0.6) * fuzz * 0.60 * grain * skin;
	} else if (sheen == 6) {
		// The shell colors, a little different on every scale: strongest at the edges, and where the light falls (LIT).
		vec3 q = v_obj * 16.0; vec3 h; vec2 d = near2(q, h);
		float w = max(length(fwidth(q)), 0.02);
		float gap = smoothstep(0.02, 0.20 + w, d.y - d.x);
		float edge = smoothstep(0.05, 0.75, 1.0 - nv);
		vec3 p = shell(edge * 0.6 + up.y * 0.35 + 0.1 + h.y * 0.22);
		float plain = (1.0 - wing) * skin;
		ALBEDO = mix(c, mix(p, c * p * 1.5, 0.35), (0.14 + 0.30 * edge) * mix(1.0, gap, plain) * skin);
		EMISSION += p * edge * 0.08 * gap * skin;
	}
	if (sheen == 3 || sheen == 7 || sheen == 8) {
		// Stardust. Mixed with pearl there's less of it, and each fleck can have a shell color of its own.
		float few = sheen == 3 ? 0.0 : (sheen == 7 ? 0.26 : 0.18);
		for (int i = 0; i < 2; i++) {
			float many = i == 0 ? 13.0 : 30.0;
			vec3 q = v_obj * many; vec3 h; vec2 d = near2(q, h);
			float w = max(length(fwidth(q)), 0.02);
			float size = (i == 0 ? 0.17 : 0.20) * (0.6 + 0.8 * h.x);
			float dot_ = 1.0 - smoothstep(size - w * 0.5, size + w * 0.5, d.x);
			float glint = pow(0.5 + 0.5 * sin(dot(VIEW, h * 2.0 - 1.0) * 16.0 + h.z * 40.0 + TIME * 0.8), 3.0);
			float seen = dot_ * step((i == 0 ? 0.5 : 0.4) + few, h.y) * smoothstep(1.6, 0.6, w) * skin;
			vec3 fleck = mix(light_one, vec3(1.0, 0.96, 0.82), 0.6);
			if (sheen == 8) {
				fleck = shell(h.z * 3.0);
				ALBEDO = mix(ALBEDO, fleck, seen * 0.75);
				fleck = mix(fleck, vec3(1.0), 0.45 * glint);
			}
			EMISSION += fleck * seen * (0.12 + 0.75 * glint);
		}
	}
	if (sheen == 9) {
		// Real glitter: every fleck is a tiny mirror fixed to the skin, tilted its own way. Here it's only a faint
		// speck of shell color; it flashes in light(), when it throws a light into the camera.
		v_fleck = vec4(0.0);
		v_tilt = NORMAL;
		v_star = 0.0;
		for (int i = 0; i < 2; i++) {
			vec3 q = v_obj * (i == 0 ? 13.0 : 32.0); vec3 h; vec3 to = near1(q, h);
			float w = max(length(fwidth(q)), 0.02);
			float size = (i == 0 ? 0.15 : 0.23) * (0.6 + 0.7 * h.x);
			float seen = step(0.3, h.y) * smoothstep(1.9, 0.7, w) * skin;
			float here = (1.0 - smoothstep(size - w * 0.5, size + w * 0.5, length(to))) * seen;
			float star = 0.0;
			if (i == 0) {
				vec2 a = abs((VIEW_MATRIX * MODEL_MATRIX * vec4(to, 0.0)).xy);
				star = max(exp(-a.x * 7.0 - a.y * 42.0), exp(-a.y * 7.0 - a.x * 42.0)) * smoothstep(0.52, 0.2, length(to)) * seen;
			}
			if (max(here, star) > max(v_fleck.a, v_star)) {
				vec3 own = fract(h * vec3(17.3, 31.7, 23.9) + h.zxy * 7.1) * 2.0 - 1.0;
				v_tilt = normalize(NORMAL + normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(own, 0.0)).xyz) * length(own) * 0.5);
				v_fleck = vec4(shell(h.z * 3.0), here);
				v_star = star;
			}
		}
		ALBEDO = mix(ALBEDO, mix(ALBEDO, v_fleck.rgb, mix(0.16, 0.42, white_one)), v_fleck.a);
	}
"""
const FLASH := """
float flash_of(vec3 l, vec3 v) {
	float a = max(dot(v_tilt, normalize(l + v)), 0.0);
	float bright = smoothstep(0.965, 0.995, a);
	return v_fleck.a * (bright + smoothstep(0.86, 0.97, a) * 0.10) + v_star * bright * bright * 0.9;
}
"""
const LAMP := """
		if (sheen == 9) {
			SPECULAR_LIGHT += mix(v_fleck.rgb, vec3(1.0), 0.5) * flash_of(LIGHT, VIEW) * LIGHT_COLOR * ATTENUATION * smoothstep(-0.1, 0.2, dot(NORMAL, LIGHT)) / PI * 4.0;
		}
"""
const LIT := """
		if (sheen > 0) {
			vec3 hh = normalize(LIGHT + VIEW);
			float nh = max(dot(NORMAL, hh), 0.0);
			float on = smoothstep(0.0, 0.35, ndl) * lit * sheen_much * (1.0 - smoothstep(0.4, 0.6, extra.y) * 0.7);
			vec3 mine = mix(ALBEDO, vec3(1.0), 0.45);
			float s = 0.0;
			if (sheen == 1) s = pow(smoothstep(0.62, 1.0, nh), 2.0) * 0.42;
			if (sheen == 2 || sheen >= 7) s = pow(smoothstep(0.66, 1.0, nh), 2.0) * 0.32;
			if (sheen == 3) s = pow(smoothstep(0.62, 1.0, nh), 2.0) * 0.16;
			if (sheen == 5 || sheen == 6) {
				vec3 q = v_obj * 16.0; vec3 h; vec2 d = near2(q, h);
				float w = max(length(fwidth(q)), 0.02);
				float gap = smoothstep(0.02, 0.20 + w, d.y - d.x);
				float plain = 1.0 - max(smoothstep(0.4, 0.6, mask.b), smoothstep(0.4, 0.6, extra.y));   // (not on wings or horns)
				float zone = smoothstep(0.50, 0.98, nh);
				s = mix(zone * zone * 0.2, zone * gap * (0.14 + 0.34 * h.x), plain);
			}
			if (sheen == 9) {
				float sunny = smoothstep(-0.05, 0.15, ndl) * lit;
				SPECULAR_LIGHT += mix(v_fleck.rgb, vec3(1.0), 0.5) * flash_of(LIGHT, VIEW) * sunny * LIGHT_COLOR / PI * 4.0;
			}
			SPECULAR_LIGHT += mine * s * on * LIGHT_COLOR / PI * 1.4;
		}
"""


func _initialize() -> void:
	call_deferred("_go")


static func dress(sh: Shader) -> void:
	var code := sh.code.replace("varying vec4 mask;", TOP + "varying vec4 mask;").replace("	mask = COLOR;", "	mask = COLOR;\n	v_obj = VERTEX;")
	code = code.replace("	EMISSION += glow_on(", FRAG + "	EMISSION += glow_on(").replace("		if (v_finish > 0.5) {", LIT + "		if (v_finish > 0.5) {")
	code = code.replace("void light() {", FLASH + "void light() {").replace("		DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * wrap / PI;", "		DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * wrap / PI;" + LAMP)
	assert(code.contains("flash_of(vec3 l") and code.contains("ATTENUATION * smoothstep"))
	assert(code.contains("v_obj = VERTEX") and code.contains("vec3 light_one") and code.contains("vec3 mine"))
	sh.code = code


func _go() -> void:
	var a := OS.get_cmdline_user_args()
	var G = root.get_node("Game")
	var L = load("res://scripts/look.gd")
	var T = load("res://scripts/tune.gd")
	var vp := SubViewport.new()
	vp.size = Vector2i(800, 800)
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	var e := we.environment
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("#efe9f7")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("#fff4ea")
	e.ambient_light_energy = L.light(0.55)
	e.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -32, 0)
	sun.light_energy = L.light(0.8)
	sun.shadow_enabled = true
	vp.add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 28.0
	vp.add_child(cam)
	var skin: Shader = load("res://shaders/toon_dino.gdshader")   # (kept, or the change is lost)
	dress(skin)
	var lamp := OmniLight3D.new()   # (a lantern, for light=night)
	lamp.light_color = Color("#ffc46b")
	lamp.omni_range = 6.0
	lamp.omni_attenuation = 0.8
	vp.add_child(lamp)
	for one: String in a[2].split(";", false):
		var o := {}
		for q in one.split("|"):
			o[q.get_slice("=", 0)] = q.substr(q.find("=") + 1)
		var d = load("res://scripts/dino_data.gd").new()
		d.species = o.get("species", "blob")
		d.baby = false
		d.grow = 1.0
		d.id = "abc"
		d.age_min = 2.0 * G.year_min
		for s in T.STATS:
			d.grades[s] = "C"; d.exp[s] = 0; d.levels[s] = 0; d.stats[s] = 0
		d.stats.fly = int(o.get("fly", 30))
		for q in String(o.get("lean", "")).split(",", false):
			d.align[q.get_slice(":", 0)] = float(q.get_slice(":", 1))
		d.color = o.get("color", "#80a8a0")
		d.accent = int(o.get("accent", 90))
		var look: String = o.get("sheen", "0")
		if look in ["shiny", "jewel"]:
			d.finish = look
		var night: bool = o.get("light", "day") == "night"
		e.background_color = Color("#3a3a5e") if night else Color("#efe9f7")
		e.ambient_light_color = Color("#8f97d8") if night else Color("#fff4ea")
		e.ambient_light_energy = L.light(0.5 if night else 0.55)
		sun.light_color = Color("#9fb2ff") if night else Color.WHITE
		sun.light_energy = L.light(0.22 if night else 0.8)
		lamp.visible = night
		lamp.light_energy = L.light(1.6)
		var turn := Node3D.new()
		vp.add_child(turn)
		turn.scale = Vector3.ONE * 1.12
		var r = load("res://scripts/racer.gd").new()
		turn.add_child(r)
		r.setup(d)
		r._next_blink = 99.0
		turn.add_child(L.contact_shadow(1.0))
		for mi: MeshInstance3D in r.find_children("*", "MeshInstance3D", true, false):
			var m = L.own(mi)
			if m and m.shader and m.shader.resource_path.ends_with("toon_dino.gdshader"):
				L.param(mi, "sheen", int(look))
				L.param(mi, "sheen_much", 0.45 if mi.name.begins_with("Leg") else 1.0)
		for v: String in o.get("views", "front").split("+"):
			var q: Array = VIEWS[v]
			var n := int(o.get("film", 1))
			for k in n:
				var round_ := TAU * k / n
				turn.rotation.y = q[0] + (round_ if o.get("move", "turn") == "turn" else 0.0)
				if o.get("move", "turn") == "sway":   # (a small sway, there and back)
					turn.rotation.y = q[0] + sin(round_) * 0.45
				lamp.position = Vector3(sin(0.6 + (sin(round_) * 1.5 if o.get("move", "") == "lamp" else 0.0)) * 2.4, 2.0, cos(0.6 + (sin(round_) * 1.5 if o.get("move", "") == "lamp" else 0.0)) * 2.4)
				var at := Vector3(0, q[2] + float(o.get("up", 0.0)), 0)
				cam.look_at_from_position(at + Vector3(0, sin(q[1]), cos(q[1])) * (q[3] + float(o.get("away", 0.0))), at)
				for i in (3 if n == 1 or k == 0 else 1):
					await process_frame
				await RenderingServer.frame_post_draw
				vp.get_texture().get_image().save_png("%s/%s_%s%s.png" % [a[1], one.get_slice("|", 0), v, "" if n == 1 else "_%03d" % k])
		turn.free()
	quit()
