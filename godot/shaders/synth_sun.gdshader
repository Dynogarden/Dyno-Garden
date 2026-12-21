// The big striped synthwave sun low in Neon Night's sky: a disc fading
// from warm yellow at the top to pink at the bottom, with horizontal gaps
// across its lower half that get wider toward the bottom.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;

uniform vec4 top : source_color = vec4(1.0, 0.64, 0.38, 1.0);      // warm orange
uniform vec4 bottom : source_color = vec4(0.96, 0.30, 0.74, 1.0);   // pink-magenta
uniform float bands = 7.0;

void vertex() {   // always faces the camera
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	q.y = -q.y;                       // (+y up)
	float r = length(q);
	if (r > 1.0) {
		discard;
	}
	float t = q.y * 0.5 + 0.5;        // 0 bottom, 1 top
	if (q.y < 0.35) {
		float k = (0.35 - q.y) / 1.35;    // 0 at the first gap, 1 at the bottom
		float f = fract((0.35 - q.y) * bands * 0.5);
		if (f < 0.12 + 0.45 * k) {
			discard;
		}
	}
	ALBEDO = mix(bottom.rgb, top.rgb, t) * 1.15;
	ALPHA = smoothstep(1.0, 0.97, r);
}
