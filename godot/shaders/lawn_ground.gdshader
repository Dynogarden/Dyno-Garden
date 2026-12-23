// The lawn: the land's own painted colors (make_models.py build_terrain)
// with patches of lighter and darker grass wherever it's green.
shader_type spatial;
#include "res://shaders/lawn.gdshaderinc"
#include "res://shaders/glow_light.gdshaderinc"   // (lit by glowing things nearby)

uniform vec3 grass_key = vec3(0.0);     // the grass's own color, where it isn't green (Neon Night); 0: anything green is grass
uniform float strokes = 0.3;          // blade-shaped nicks in the patches' far edges (m), for looking down on them
uniform float shadow_strength = 0.3;
uniform vec4 shadow_tint : source_color = vec4(0.55, 0.6, 0.85, 1.0);
varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 c = COLOR.rgb;
	float grassy = smoothstep(0.04, 0.14, c.g - max(c.r, c.b));   // (not the stone rims or the pond's bed)
	if (grass_key.b > 0.0) {
		grassy = 1.0 - smoothstep(0.06, 0.14, distance(c, grass_key));
	}
	vec2 p = world_pos.xz;
	float x = p.x * 6.0 + 0.6 * sin(p.x * 1.3 + p.y * 2.0) + p.y * 1.2;   // leaning blades, each its own length
	float r = fract(sin(floor(x) * 12.99 + floor(p.y * 0.7) * 4.1) * 437.5);
	p.y += strokes * pow(1.0 - abs(fract(x) * 2.0 - 1.0), 1.6) * r;
	c = mix(c, greens(c, p), grassy);
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	c = pow(c, vec3(2.2));   // (the Blender colors are screen colors; the web lights in those)
#endif
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	EMISSION = glow_on(c, world_pos, vec3(0.0, 1.0, 0.0));
}

void light() {   // (the same as toon.gdshader's)
	if (!LIGHT_IS_DIRECTIONAL) {
		float wrap = 0.35 + 0.65 * smoothstep(-0.2, 0.4, dot(NORMAL, LIGHT));
		DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * wrap / PI;
	} else {
		float lit = smoothstep(0.0, 0.08, dot(NORMAL, LIGHT)) * smoothstep(0.35, 0.5, ATTENUATION);
		vec3 dark = (1.0 - shadow_strength) * mix(vec3(1.0), shadow_tint.rgb, 0.4);
		DIFFUSE_LIGHT += mix(dark, vec3(1.0), lit) * LIGHT_COLOR / PI;
	}
}
