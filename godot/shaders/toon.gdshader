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
instance uniform vec4 tint : source_color = vec4(1.0);   // per object (unripe fruit look greener)
instance uniform float glow = 0.0;                        // huge fruit shine

void fragment() {
	vec3 c = albedo.rgb * tint.rgb;
	if (use_vertex_color) {
		// The Blender colors were picked as screen colors: turn them to linear.
		c *= pow(COLOR.rgb, vec3(2.2));
	}
	if (use_texture) {
		c *= texture(albedo_tex, UV).rgb;
	}
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	EMISSION = c * glow * (0.5 + 0.5 * sin(TIME * 3.0)) + c * emit;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float lit = smoothstep(0.0, 0.08, ndl) * smoothstep(0.35, 0.5, ATTENUATION);
	vec3 dark = (1.0 - shadow_strength) * mix(vec3(1.0), shadow_tint.rgb, 0.4);
	DIFFUSE_LIGHT += mix(dark, vec3(1.0), lit) * LIGHT_COLOR / PI;
}
