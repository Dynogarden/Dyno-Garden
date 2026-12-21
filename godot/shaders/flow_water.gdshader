// The river, the creek, the plunge pool and the streams above the
// waterfalls: cartoon water (water_toon.gdshaderinc) whose ripples drift
// downstream (UV.x runs along the strip, in metres x uv_len).
shader_type spatial;
#include "res://shaders/water_toon.gdshaderinc"
#include "res://shaders/glow_light.gdshaderinc"   // (lit by glowing things nearby)

uniform float uv_len = 1.0;    // metres per UV unit along the strip (set per strip)
uniform float shore_from_uv2 = 0.0;   // 1: the mesh says how near the shore each point is (UV2.x)

void fragment() {
	float a;
	float depth = water_depth(SCREEN_UV, VERTEX, INV_PROJECTION_MATRIX);
	vec2 p = vec2(UV.x * uv_len - TIME * speed * 0.8, UV.y * 2.5);
	float shore = 1.0 - min(UV.y, 1.0 - UV.y) / 0.34;   // a strip's two banks (its outer edge hides under the grass)
	if (shore_from_uv2 > 0.5) {
		shore = UV2.x;              // the sheet: the real waterline
		p = vec2(UV.x - TIME * speed * 0.8, UV.y * 1.2);
	}
	ALBEDO = water_color(p, depth, TIME * speed, shore, a);
	ALBEDO += glow_on(ALBEDO * 0.5, (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, vec3(0.0, 1.0, 0.0));   // (neon shimmering on the water)
	ALPHA = a;
}
