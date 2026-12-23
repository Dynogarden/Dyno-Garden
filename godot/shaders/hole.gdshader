// A deep, dark hole drawn on a flat disc (scripts/hole.gd): looking down
// into it you see its round wall going down into the dark, as if the disc
// weren't there. UV: 0..1 across the disc.
shader_type spatial;
render_mode unshaded, cull_back;
uniform vec4 wall : source_color = vec4(0.42, 0.28, 0.2, 1.0);
uniform float radius = 0.7;
uniform float fade_m = 0.75;      // m down where it's nearly black
uniform float light = 0.0;        // the lamp down there: 0 dark, 1 on
varying vec3 at;
varying vec3 eye;

void vertex() {
	at = VERTEX;
	eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

void fragment() {
	vec3 d = normalize(at - eye);
	vec2 p = at.xz;
	float a = dot(d.xz, d.xz);
	float b = dot(p, d.xz);
	float c = dot(p, p) - radius * radius;
	float t = (-b + sqrt(max(b * b - a * c, 0.0))) / max(a, 1e-4);   // how far to the wall across the hole
	float deep = -d.y * t;
	vec2 hit = p + d.xz * t;
	float turn = atan(hit.y, hit.x);
	float rough = 0.86 + 0.14 * sin(turn * 9.0 + deep * 5.0) * sin(turn * 4.0 - deep * 9.0);
	vec3 col = wall.rgb * rough * exp(-deep / fade_m * 2.3);
	col = mix(col, vec3(1.0, 0.82, 0.45) * (0.35 + 0.65 * smoothstep(0.0, 2.2, deep)), light * smoothstep(0.35, 1.7, deep));
	ALBEDO = col;
}
