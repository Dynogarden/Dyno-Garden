// Loose cloth (the hero cape) waving in the breeze, and streaming out behind a
// dino on the move. A mesh's vertex alpha says how loose each point is (1 =
// held still, 0 = the free end). Shared by the cloth and its ink line.
uniform float flutter = 0.0;     // 0 standing about, 1 racing along
uniform float settle = 0.0;      // 1: its dino is lying down asleep, and the cloth with it
uniform float loose = 0.0;       // 1: this piece flutters at all

vec3 fluttered(vec3 p, float held) {
	float free = (1.0 - held) * loose;
	if (free <= 0.0) {
		return p;
	}
	float wave = mix(0.022, 0.062, flutter) * (1.0 - 0.7 * settle);
	p.y += free * wave * sin(TIME * 7.0 - free * 6.5 + p.x * 4.0) + free * free * flutter * 0.14;
	p.y -= settle * 0.34 * smoothstep(0.0, 0.7, free);
	p.x += free * wave * 0.5 * sin(TIME * 5.1 - free * 5.0);
	return p;
}
