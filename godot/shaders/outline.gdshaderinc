// The ink line itself, shared by outline.gdshader and outline_sheet.gdshader.
#include "res://shaders/dither_fade.gdshaderinc"
#include "res://shaders/ink_width.gdshaderinc"
#include "res://shaders/flutter.gdshaderinc"
#include "res://shaders/under_hat.gdshaderinc"

uniform float width = 3.0;                    // line width in pixels (at 720 px tall)
uniform vec4 color : source_color = vec4(0.06, 0.05, 0.06, 1.0);
// Metres the line is pushed back (away from the camera): it then only shows
// against things clearly behind it, not where two parts of a model touch
// (a dino's leg sinking into its body made a crease line there).
uniform float depth_push = 0.0;
// ...but at least this many times its own thickness: a line that's fat next to a dino (on
// phones held upright) needs more, or bits of it burst out through the skin and hats.
uniform float push_widths = 0.0;
// Never thicker than this (metres, on a full-size dino): for horns, hats and glasses,
// which a line fatter than they are would swallow.
uniform float most = 100.0;
// Where the ground is, in the part's own space. The line never goes so far back that it's
// under the grass there: that tore it into little black flecks round feet and tails.
uniform float sole = -100.0;
#ifdef SHEET
uniform vec3 middle;   // the line spreads away from here (in the model's own space)
uniform vec3 pleat;    // how the pleats go up and down: the line runs straight across them (vertex alpha: 0.5 the middle of a pleat, 1 no pleats)
#endif

void vertex() {
	v_tucked = tucked(UV2.x);
#ifdef SHEET
	VERTEX -= pleat * (COLOR.a > 0.98 ? 0.0 : COLOR.a - 0.5);
#endif
	vec4 view = MODELVIEW_MATRIX * vec4(fluttered(VERTEX, COLOR.a), 1.0);
	vec4 clip = PROJECTION_MATRIX * view;
	float thick = width * ink_scale(-view.z) / 360.0 * -view.z / abs(PROJECTION_MATRIX[1][1]);   // (in metres; browsers draw upside down: that number is negative there)
	float fit = min(1.0, most * length(MODEL_MATRIX[0].xyz) / max(thick, 1e-5));
	float push = max(depth_push, push_widths * thick * fit);
	float high = (VERTEX.y - sole) * length(MODEL_MATRIX[1].xyz);
#ifdef SHEET
	vec3 n = view.xyz - (MODELVIEW_MATRIX * vec4(middle, 1.0)).xyz;
	n -= view.xyz * dot(n, view.xyz) / dot(view.xyz, view.xyz);   // (only sideways, as seen from here)
#else
	vec3 n = mat3(MODELVIEW_MATRIX) * NORMAL;
#endif
	if (sole > -99.0 && MODEL_MATRIX[1].y > 0.7 * length(MODEL_MATRIX[1].xyz)) {   // (not tipped over, floating on its back.) How far back the grass is, where this bit of the line is drawn
		vec3 out_there = vec3(n.xy / max(length(n.xy), 1e-5) * thick * fit, 0.0);
		float down = -(mat3(INV_VIEW_MATRIX) * (view.xyz / -view.z)).y;
		float over = high + (mat3(INV_VIEW_MATRIX) * out_there).y;
		push = min(push, over / max(down, 0.2) * (over > 0.0 ? 0.85 : 1.15 * smoothstep(-0.08, -0.01, high)) - 0.03);   // (under a foot: a little nearer instead; a hem that dips under the grass stays there)
	}
	if (push != 0.0) {   // only its depth moves, not where it's drawn
		vec4 back = PROJECTION_MATRIX * (view - vec4(0.0, 0.0, push, 0.0));
		clip.z = back.z / back.w * clip.w;
	}
	vec2 dir = (PROJECTION_MATRIX * vec4(n, 0.0)).xy;
	if (length(dir) > 0.0001) {
		dir = normalize(dir);
		dir.x *= VIEWPORT_SIZE.y / VIEWPORT_SIZE.x;
		clip.xy += dir * fit * width * ink_scale(-view.z) * (VIEWPORT_SIZE.y / 720.0) * 2.0 / VIEWPORT_SIZE.y * clip.w;
	}
	POSITION = clip;
	if (IN_SHADOW_PASS) {   // the line casts no shadow: it threw odd patches onto the thing it goes round
		POSITION = vec4(2.0, 2.0, 2.0, 1.0);
	}
}

void fragment() {
	dither_fade(FRAGCOORD.xy);
	if (v_tucked > 0.5) {
		discard;
	}
	ALBEDO = color.rgb;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	ALPHA = 1.0;   // (as solid as ever, but browsers then leave it out of the shadows' drawings, where nobody sees it: Look._ink)
#endif
}
