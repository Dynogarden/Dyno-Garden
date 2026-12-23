// How the audience moves (crowd.gdshader and its ink line, crowd_ink), all
// worked out here on the graphics chip so a hundred dinos cost next to nothing.
// INSTANCE_CUSTOM: its color, and in a: who it is (0 to 1), which sets its
// own rhythm and habits. UV: x = how far out along a wing, y = how much of the head.
uniform float crowd_t = 0.0;      // seconds, running faster the more they cheer (scripts/crowd.gd)
uniform float cheer = 0.0;        // 0 watching, 1 going wild
uniform vec3 watch = vec3(0.0);   // what they're looking at (in the world)

vec3 crowd_move(vec3 v, vec2 uv, float who, mat4 to_world, inout vec3 n) {
	float own = fract(who * 7.31);
	float t = crowd_t * (2.6 + 1.2 * own) + who * 40.0;
	// Their eyes (and heads) follow the race.
	vec3 there = transpose(mat3(to_world)) * (watch - to_world[3].xyz);
	float look = clamp(atan(there.x, there.z), -0.85, 0.85) * uv.y;
	mat2 turn = mat2(vec2(cos(look), -sin(look)), vec2(sin(look), cos(look)));
	v.xz = turn * v.xz;
	n.xz = turn * n.xz;
	// Wings up and fluttering when they cheer.
	float wing = abs(uv.x);
	v.y += wing * (0.15 + 0.85 * cheer) * sin(t * (2.0 + 2.5 * cheer)) * 0.8;
	// Some hop, some sway from side to side; the more they cheer, the more they all hop.
	float hopper = step(0.45, own);
	float hop = abs(sin(t));
	float up = hop * mix(0.10 * hopper, 0.55, cheer);
	float sway = sin(t * 0.9) * mix(0.09 * (1.0 - hopper), 0.10, cheer);
	v.x += v.y * sway;
	v.y *= 1.0 + 0.10 * (hop - 0.5) * (0.4 + cheer);   // (a little squash and stretch)
	v.y += up;
	return v;
}
