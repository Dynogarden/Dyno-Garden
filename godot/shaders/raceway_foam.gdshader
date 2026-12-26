// The foam round whatever stands, floats or swims in the raceway's sea
// (raceway.gd _foam_round, swimmers): a solid white disc under it whose edge
// (UV.x is 1 there, UV.y the way round) laps in and out. Nothing see-through
// and nothing worked out per pixel, so it costs phones next to nothing.
shader_type spatial;
render_mode unshaded;

uniform float lap = 0.075;   // how far the edge moves (m)

void vertex() {
	float wide = max(length(MODEL_MATRIX[0].xyz), 0.01);
	float own = MODEL_MATRIX[3].x * 1.7 + MODEL_MATRIX[3].z * 2.3;   // (each in its own time)
	float move = 0.55 * sin(UV.y * 5.0 + TIME * 1.7 + own) + 0.3 * sin(UV.y * 3.0 - TIME * 1.1 + own * 2.0) + 0.35 * sin(TIME * 1.3 + own);
	VERTEX.xz *= 1.0 + UV.x * move * lap / wide;
}

void fragment() {
	ALBEDO = vec3(1.0);
}
