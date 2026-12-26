// Cherry petals drifting down over the race plaza (scripts/plaza.gd _petals): one
// batch, each falling, swaying and turning on its own, all worked out here.
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform float high = 7.0;     // m they start from

varying vec3 tone;

void vertex() {
	vec4 r = INSTANCE_CUSTOM;
	float t = TIME * (0.045 + 0.035 * r.x) + r.y;
	float way = fract(t);
	float turn = TIME * (0.8 + r.z) + r.w * 6.28;
	float tip = sin(TIME * (1.1 + r.x) + r.z * 6.28) * 0.9;
	vec3 p = VERTEX * (0.8 + 0.5 * r.w);
	p.yz = mat2(vec2(cos(tip), sin(tip)), vec2(-sin(tip), cos(tip))) * p.yz;
	p.xz = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * p.xz;
	p *= smoothstep(0.0, 0.06, way) * smoothstep(1.0, 0.95, way);   // (no popping in or out)
	p += vec3(way * 2.4 + sin(TIME * 0.9 + r.w * 6.28) * 0.45, (1.0 - way) * high + 0.05, cos(TIME * 0.7 + r.x * 6.28) * 0.3);
	VERTEX = p;
	tone = COLOR.rgb;
}

void fragment() {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	ALBEDO = tone;
#else
	ALBEDO = pow(tone, vec3(2.2));
#endif
}
