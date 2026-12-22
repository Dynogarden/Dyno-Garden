// The sea round the raceway: the painted water (tools/make_raceway.py), its
// foam and shallows lapping gently, with drifting glints.
shader_type spatial;
render_mode unshaded;

uniform sampler2D paint : source_color, filter_linear_mipmap, repeat_disable;

varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 lap = vec2(sin(at.z * 0.55 + TIME * 0.9) + sin(at.x * 0.31 - TIME * 0.6), sin(at.x * 0.6 + TIME * 0.8) + sin(at.z * 0.27 + TIME * 0.5));
	vec3 c = texture(paint, UV + lap * 0.0011).rgb;
	vec2 q = at.xz * vec2(0.22, 0.75) + vec2(TIME * 0.12, 0.0);
	vec2 cell = floor(q);
	float h = fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5);
	vec2 f = fract(q) - 0.5;
	f.y += 0.1 * sin(f.x * 6.0 + h * 6.0);
	float on = step(0.72, h) * smoothstep(0.2, 0.9, sin(TIME * 0.8 + h * 40.0));
	c = mix(c, vec3(0.88, 0.98, 1.0), on * (1.0 - smoothstep(0.8, 1.0, length(vec2(f.x / 0.36, f.y / 0.07)))) * 0.75);
	ALBEDO = c;
}
