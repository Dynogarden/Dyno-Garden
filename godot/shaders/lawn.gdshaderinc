// The lawn's painted greens, from the owner's grass sketch: overlapping
// patches of lighter and darker grass. Shared by the ground and the blades,
// so a blade is exactly the color of the patch it grows from: it melts into
// its own patch and only shows where it stands up in front of another green.
// Settings: Tune.LAWN. Where the patches lie: models/lawn/field.res.
uniform sampler2D field : filter_linear, repeat_enable;   // r: dark patches, g: light, b: deep
uniform float field_size = 48.0;                           // m across before it repeats
uniform vec3 levels = vec3(0.55, 0.56, 0.63);              // how high the field is where each begins
uniform vec3 dark_mul = vec3(0.80, 0.88, 0.86);
uniform vec3 light_mul = vec3(1.12, 1.06, 0.92);
uniform vec3 deep_mul = vec3(0.66, 0.78, 0.80);

uniform vec2 soft = vec2(0.10, 0.24);                      // how gently a patch blends into the next: at its far edge, toward the front

// How much of each patch is here: blending in softly on every side, most
// gently toward the front, like a brush lifted off.
vec3 greens(vec3 base, vec2 p) {
	vec3 v = texture(field, p / field_size).rgb;
	vec3 front = texture(field, (p + vec2(0.0, 0.5)) / field_size).rgb;
	vec3 w = mix(vec3(soft.x), vec3(soft.y), smoothstep(vec3(-0.05), vec3(0.05), v - front));
	vec3 k = smoothstep(levels - w * 0.45, levels + w * 0.55, v);   // (spread both ways, so patches keep their size)
	vec3 c = mix(base, base * light_mul, k.g);
	c = mix(c, base * dark_mul, k.r);
	return mix(c, base * deep_mul, k.b);
}
