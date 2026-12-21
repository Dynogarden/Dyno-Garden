// The pond: cartoon water (water_toon.gdshaderinc), ripples drifting slowly
// in place, foam round the inside of its rim stones.
shader_type spatial;
#include "res://shaders/water_toon.gdshaderinc"
#include "res://shaders/glow_light.gdshaderinc"   // (lit by glowing things nearby)

uniform vec2 oval = vec2(0.0);   // the pond's half width and depth (set by Look.dress; 0: no shore foam)
varying vec3 world;
varying vec3 local;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	local = VERTEX;
}

void fragment() {
	float a;
	float depth = water_depth(SCREEN_UV, VERTEX, INV_PROJECTION_MATRIX);
	float shore = oval.x > 0.0 ? length(local.xz / oval) / 0.92 : 0.0;   // 1 just inside the stones
	ALBEDO = water_color(world.xz, depth, TIME * speed * 0.6, shore, a);
	ALBEDO += glow_on(ALBEDO * 0.5, world, vec3(0.0, 1.0, 0.0));   // (neon shimmering on the water)
	ALPHA = a;
}
