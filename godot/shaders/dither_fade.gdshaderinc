// Fading a dino (or its accessories) out of the way: a fine dot pattern
// drops more and more of its pixels, instead of see-through blending. The
// body and its ink outline drop the very same dots, so the outline's black
// shell never shows through a half-faded dino (it used to flash black).
uniform float fade = 0.0;   // 0 solid, 1 gone

float dither4(vec2 p) {
	ivec2 i = ivec2(mod(p, 4.0));
	int m[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[i.y * 4 + i.x]) + 0.5) / 16.0;
}

void dither_fade(vec2 frag) {
	if (fade > 0.0 && dither4(frag) < fade) {
		discard;
	}
}
