// Asleep, a dino's head lies on top of whatever it wears round its neck: the
// cloth stops along the round outline of the head (its cheek and chin), with
// an ink line along that edge, as if the head were drawn over it. The head is
// a few round shapes (models/naps.json, from make_models.py head_shapes),
// moved the way it curls up (Tune.CURL). Set by Gear.nap.
uniform float nap = 0.0;                 // 0 awake, 1 fast asleep
uniform vec3 nap_at = vec3(0.0);         // where this mesh sits on the dino
uniform vec4 nap_move = vec4(0.0);       // TURN, OUT, PIVOT_Y, DROP
uniform vec3 nap_pitch = vec3(0.0);      // PITCH, and round where (y, z)
uniform int nap_count = 0;
uniform vec3 nap_center[6];
uniform vec3 nap_size[6];
uniform float nap_reach = 0.05;          // m: how far past the round shapes the head's outline is
varying vec3 nap_p;

// How far a point is past the outline of the sleeping head (minus: under it).
float past_head(vec3 g) {
	vec3 q = vec3(g.x - nap_move.y, -g.z - nap_move.z, g.y + nap_move.w);   // (the models' own axes: z up, facing -y)
	float c = cos(nap_move.x);
	float s = sin(nap_move.x);
	q = vec3(q.x * c + q.y * s, -q.x * s + q.y * c + nap_move.z, q.z);
	if (nap_pitch.x != 0.0) {
		vec2 d = q.yz - nap_pitch.yz;
		c = cos(nap_pitch.x);
		s = sin(nap_pitch.x);
		q.yz = nap_pitch.yz + vec2(d.x * c + d.y * s, -d.x * s + d.y * c);
	}
	float best = 9.0;
	for (int i = 0; i < nap_count; i++) {
		vec3 d = q - nap_center[i];
		best = min(best, length(d) * (1.0 - 1.0 / max(length(d / nap_size[i]), 0.0001)));
	}
	return best - mix(-0.4, nap_reach, nap);   // (it slides over as the head settles)
}
