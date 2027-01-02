// Concept only: soft clay, as in the owner's dream picture. No ink, no hard edge of shade: the shade in the corners is
// already in the points' colors (make_dream.py), and the sun only adds a slow warm turn from light to dark.
shader_type spatial;
render_mode cull_back;

uniform vec3 dark : source_color = vec3(0.72, 0.53, 0.47);
uniform vec3 edge : source_color = vec3(0.90, 0.80, 0.76);   // (turning away, a touch deeper: what ink does, softly)

void fragment() {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	ALBEDO = COLOR.rgb;
#else
	ALBEDO = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
#endif
	ALBEDO *= mix(edge, vec3(1.0), smoothstep(0.0, 0.60, dot(NORMAL, VIEW)));
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	float ndl = dot(NORMAL, LIGHT) * 0.5 + 0.5;
	DIFFUSE_LIGHT += mix(dark, vec3(1.0), smoothstep(0.0, 0.95, ndl)) * LIGHT_COLOR / PI;
}
