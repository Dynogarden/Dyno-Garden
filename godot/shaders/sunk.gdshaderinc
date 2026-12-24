// For things partly down a hole (scripts/sunk.gd puts this into copies of the
// usual shaders). The holes are only drawn on the ground, so the ground would
// hide whatever's down them: seen through the hole's opening, these parts
// count as just in front of it, and get darker the deeper they are.
uniform vec3 sunk_at = vec3(0.0, -1000.0, 0.0);   // the opening's middle
uniform float sunk_r = 0.0;                       // how wide it is (from the middle; 0: there's no hole)
uniform bool sunk_square = false;
uniform float sunk_up = 0.0;                      // this much in front of the rest (thin things lying on others)
uniform float sunk_dark = 1.5;                    // m down where it's about a third as bright
varying float sunk;                               // how far down this bit is (0: it isn't)

// ink: this is the black shell behind a model that makes its ink line.
// x: the depth to draw it at; y: how far down it is.
vec2 sink(vec3 vertex, vec2 screen, float z, bool ink, vec3 cam, mat4 inv_view, mat4 view, mat4 proj, mat4 inv_proj) {
	vec4 to = inv_proj * vec4(screen * 2.0 - 1.0, 0.5, 1.0);   // (exactly through this pixel: the ink shell is drawn a little to the side of where it is)
	vec3 ray = to.xyz / to.w;
	vec3 w = (inv_view * vec4(ray * (vertex.z / ray.z), 1.0)).xyz;
	if (sunk_r <= 0.0 || cam.y <= sunk_at.y || w.y >= cam.y - 0.001) {
		return vec2(z, 0.0);
	}
	vec3 d = w - cam;
	float k = (sunk_at.y - cam.y) / d.y;   // where we look through the ground
	vec2 o = abs(cam.xz + d.xz * k - sunk_at.xz);
	if ((sunk_square ? max(o.x, o.y) : length(o)) > sunk_r) {
		return vec2(z, 0.0);
	}
	float far = length(d);
	float past = far * (1.0 - k);          // how far beyond the opening it is (less than 0: this side of it)
	float out_at = k * far - (ink ? 0.006 : 0.04 + 0.12 * (1.0 - clamp(past / 9.0, 0.0, 1.0)));   // (nearer bits stay in front of further ones…)
	if (past <= 0.0) {
		out_at = far - (ink ? 0.08 : 0.16);   // (…and so does what's sticking out: it all moves up together, so there's no seam)
	}
	out_at -= sunk_up;
	vec4 c = proj * (view * vec4(cam + d * (out_at / far), 1.0));
	z = c.z / c.w;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	z = z * 0.5 + 0.5;
#endif
	return vec2(z, max(0.0, sunk_at.y - w.y));
}
