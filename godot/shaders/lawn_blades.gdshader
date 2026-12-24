// Clumps of grass blades along the patches' far edges (scripts/lawn.gd),
// lit just like the ground under them. They turn to face the camera, and
// sway a little. Instance color: the land's own color where they stand.
shader_type spatial;
render_mode cull_disabled, skip_vertex_transform;
#include "res://shaders/lawn.gdshaderinc"
#include "res://shaders/glow_light.gdshaderinc"

uniform float tip_light = 0.07;       // how much paler the tips are
uniform vec4 tip_glow : source_color = vec4(0.0);   // Neon Night: a soft glow at the tips, swelling on the beat (a: how bright)
uniform float inside = 0.3;           // m
uniform float sway = 0.05;            // m at the tips
uniform float shadow_strength = 0.3;
uniform vec4 shadow_tint : source_color = vec4(0.55, 0.6, 0.85, 1.0);
uniform vec3 hole = vec3(0.0);        // none grow here: x, z, radius (hole.gd)
varying vec3 foot;
varying float up;

void vertex() {
	foot = MODEL_MATRIX[3].xyz;
	up = UV.y;
	vec2 to_cam = CAMERA_POSITION_WORLD.xz - foot.xz;
	to_cam /= max(0.001, length(to_cam));
	vec3 right = vec3(to_cam.y, 0.0, -to_cam.x);
	float tall = MODEL_MATRIX[1].y;
	float wide = MODEL_MATRIX[0].x;   // (minus: a mirrored clump; both 0: mown)
	if (distance(foot.xz, hole.xy) < hole.z) {
		tall = 0.0;
		wide = 0.0;
	}
	float x = VERTEX.x * wide + tall * up * up * sway * sin(TIME * 1.6 + foot.x * 0.6 + foot.z * 0.4);
	vec3 w = foot + right * x + vec3(0.0, VERTEX.y * tall, 0.0) + vec3(to_cam.x, 0.0, to_cam.y) * VERTEX.z * tall;
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
	NORMAL = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
}

void fragment() {
	// (Its color from a little inside the patch, so it still shows a touch against what's behind.)
	vec3 c = greens(COLOR.rgb, foot.xz + vec2(0.0, inside)) * (1.0 + tip_light * up);
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	c = pow(c, vec3(2.2));
#endif
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);   // (both sides lit from above)
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	EMISSION = glow_on(c, foot, vec3(0.0, 1.0, 0.0));
	if (tip_glow.a > 0.0) {
		float beat = exp(-fract(fdw_beat - dot(foot.xz, vec2(0.09, 0.05))) * 3.5);
		EMISSION += tip_glow.rgb * tip_glow.a * up * up * (0.7 + 0.5 * beat);
	}
}

void light() {
	if (!LIGHT_IS_DIRECTIONAL) {
		float wrap = 0.35 + 0.65 * smoothstep(-0.2, 0.4, dot(NORMAL, LIGHT));
		DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * wrap / PI;
	} else {
		float lit = smoothstep(0.35, 0.5, ATTENUATION);
		vec3 dark = (1.0 - shadow_strength) * mix(vec3(1.0), shadow_tint.rgb, 0.4);
		DIFFUSE_LIGHT += mix(dark, vec3(1.0), lit) * LIGHT_COLOR / PI;
	}
}
