// The audience's ink line (outline.gdshader, moving along with them).
shader_type spatial;
render_mode unshaded, cull_front, depth_draw_always;
#include "res://shaders/ink_width.gdshaderinc"
#include "res://shaders/crowd_move.gdshaderinc"

uniform float width = 2.0;
uniform vec4 color : source_color = vec4(0.06, 0.05, 0.06, 1.0);
uniform float depth_push = 0.08;

void vertex() {
	vec3 n0 = NORMAL;
	vec3 p = crowd_move(VERTEX, UV, INSTANCE_CUSTOM.a, MODEL_MATRIX, n0);
	vec4 view = MODELVIEW_MATRIX * vec4(p, 1.0);
	vec4 clip = PROJECTION_MATRIX * view;
	vec4 back = PROJECTION_MATRIX * (view - vec4(0.0, 0.0, depth_push, 0.0));
	clip.z = back.z / back.w * clip.w;
	vec2 dir = (PROJECTION_MATRIX * vec4(mat3(MODELVIEW_MATRIX) * n0, 0.0)).xy;
	if (length(dir) > 0.0001) {
		dir = normalize(dir);
		dir.x *= VIEWPORT_SIZE.y / VIEWPORT_SIZE.x;
		clip.xy += dir * width * ink_scale(-view.z) * (VIEWPORT_SIZE.y / 720.0) * 2.0 / VIEWPORT_SIZE.y * clip.w;
	}
	POSITION = clip;
}

void fragment() {
	ALBEDO = color.rgb;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	ALPHA = 1.0;   // (as solid as ever, but browsers then leave it out of the shadows' drawings, where nobody sees it: Look._ink)
#endif
}
