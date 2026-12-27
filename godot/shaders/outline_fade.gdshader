// The cliffs' ink outline (outline.gdshader), phasing out with them.
shader_type spatial;
render_mode unshaded, cull_front, depth_draw_always;
#include "res://shaders/fade_near.gdshaderinc"
#include "res://shaders/ink_width.gdshaderinc"

uniform float width = 3.0;
uniform vec4 color : source_color = vec4(0.06, 0.05, 0.06, 1.0);
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec4 view = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 clip = PROJECTION_MATRIX * view;
	vec3 n = mat3(MODELVIEW_MATRIX) * NORMAL;
	vec2 dir = (PROJECTION_MATRIX * vec4(n, 0.0)).xy;
	if (length(dir) > 0.0001) {
		dir = normalize(dir);
		dir.x *= VIEWPORT_SIZE.y / VIEWPORT_SIZE.x;
		clip.xy += dir * width * ink_scale(-view.z) * (VIEWPORT_SIZE.y / 720.0) * 2.0 / VIEWPORT_SIZE.y * clip.w;
	}
	POSITION = clip;
	if (IN_SHADOW_PASS) {   // the line casts no shadow: it threw odd patches onto the thing it goes round
		POSITION = vec4(2.0, 2.0, 2.0, 1.0);
	}
}

void fragment() {
	fade_discard(world, CAMERA_POSITION_WORLD, FRAGCOORD.xy);
	ALBEDO = color.rgb;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	ALPHA = 1.0;   // (as solid as ever, but browsers then leave it out of the shadows' drawings, where nobody sees it: Look._ink)
#endif
}
