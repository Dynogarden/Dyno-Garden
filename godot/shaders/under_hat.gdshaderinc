// What a hat goes over: a dino's head spikes and crest would poke out through it, so the ones
// under a hat aren't drawn, each as a whole (Gear.ride says which; shared with the ink line).
// UV2.x: which spike a point is part of, 1 and up; 0: the dino itself (tools/accents.py "tag").
uniform int hat_hides = 0;                   // a bit for each spike to leave out
varying float v_tucked;

float tucked(float spike) {
	int n = int(spike + 0.5);
	return n > 0 && ((hat_hides >> n) & 1) == 1 ? 1.0 : 0.0;
}
