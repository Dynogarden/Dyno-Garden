// (For neckwear: outline.gdshader, stopping where a sleeping head lies over it.)
// The thick dark ink line around everything (an "inverted hull": the model
// drawn again, a little fatter, back faces only). Its width is in screen
// pixels, a little more up close and less far off (ink_width.gdshaderinc).
shader_type spatial;
render_mode unshaded, cull_front, depth_draw_always;
#include "res://shaders/dither_fade.gdshaderinc"
#include "res://shaders/ink_width.gdshaderinc"
#include "res://shaders/under_head.gdshaderinc"

uniform float width = 3.0;                    // line width in pixels (at 720 px tall)
uniform vec4 color : source_color = vec4(0.06, 0.05, 0.06, 1.0);
// Metres the line is pushed back (away from the camera): it then only shows
// against things clearly behind it, not where two parts of a model touch
// (a dino's leg sinking into its body made a crease line there).
uniform float depth_push = 0.0;

void vertex() {
	nap_p = VERTEX + nap_at;
	vec4 view = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 clip = PROJECTION_MATRIX * view;
	if (depth_push > 0.0) {   // only its depth moves back, not where it's drawn
		vec4 back = PROJECTION_MATRIX * (view - vec4(0.0, 0.0, depth_push, 0.0));
		clip.z = back.z / back.w * clip.w;
	}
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
	dither_fade(FRAGCOORD.xy);
	if (nap > 0.0 && past_head(nap_p) < 0.0) {
		discard;
	}
	ALBEDO = color.rgb;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	ALPHA = 1.0;   // (as solid as ever, but browsers then leave it out of the shadows' drawings, where nobody sees it: Look._ink)
#endif
}
