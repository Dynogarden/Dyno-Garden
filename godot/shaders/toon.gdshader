// Scenery: the same flat cartoon shading as the dinos, colored by the
// model's vertex colors (painted in Blender) times a tint.
shader_type spatial;
render_mode cull_back;

uniform vec4 albedo : source_color = vec4(1.0);
uniform bool use_vertex_color = true;
uniform bool use_texture = false;                         // the bridge's baked wood grain
uniform sampler2D albedo_tex : source_color, hint_default_white;
uniform float emit = 0.0;                                 // lanterns glow
uniform float shadow_strength = 0.3;
uniform vec4 shadow_tint : source_color = vec4(0.55, 0.6, 0.85, 1.0);
uniform vec4 tint : source_color = vec4(1.0);   // per object (unripe fruit look greener)
uniform float glow = 0.0;                        // huge fruit shine
uniform float gloss = 0.0;                       // a crisp cartoon highlight (the apple's glossy coat)
uniform float sheen = 0.0;                       // a soft light rim (the peach's velvety skin)

void fragment() {
	vec3 c = albedo.rgb * tint.rgb;
	if (use_vertex_color) {
		// The Blender colors were picked as screen colors: turn them to linear.
		// (Not in the web's renderer, Compatibility: it lights in screen colors.)
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		c *= COLOR.rgb;
#else
		c *= pow(COLOR.rgb, vec3(2.2));
#endif
	}
	if (use_texture) {
		c *= texture(albedo_tex, UV).rgb;
	}
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	EMISSION = c * glow * (0.5 + 0.5 * sin(TIME * 3.0)) + c * emit;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION += vec3(1.0, 0.94, 0.9) * smoothstep(0.25, 0.6, rim) * sheen * 0.45;
}

void light() {
	if (!LIGHT_IS_DIRECTIONAL) {
		// A lamp (the lanterns): a soft warm glow fading with distance,
		// not the sun's hard cartoon edge.
		float wrap = 0.35 + 0.65 * smoothstep(-0.2, 0.4, dot(NORMAL, LIGHT));
		DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * wrap / PI;
	} else {
		float ndl = dot(NORMAL, LIGHT);
		float lit = smoothstep(0.0, 0.08, ndl) * smoothstep(0.35, 0.5, ATTENUATION);
		vec3 dark = (1.0 - shadow_strength) * mix(vec3(1.0), shadow_tint.rgb, 0.4);
		DIFFUSE_LIGHT += mix(dark, vec3(1.0), lit) * LIGHT_COLOR / PI;
		if (gloss > 0.0) {
			// One small, hard-edged white highlight, like a painted shine.
			vec3 h = normalize(LIGHT + VIEW);
			float s = smoothstep(0.988, 0.994, dot(NORMAL, h));
			SPECULAR_LIGHT += s * gloss * LIGHT_COLOR * ATTENUATION;
		}
	}
}
