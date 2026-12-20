// Cliffs that would block the view into the garden phase out: any part of
// them nearer the camera than the spot the camera looks at (look_target,
// set every frame by the garden) dissolves with a soft dither.
uniform vec3 look_target = vec3(0.0);
uniform float fade_over = 4.0;      // metres over which they go from solid to gone
uniform float fade_keep = 0.0;      // 0: gone completely, up to 1: stay solid

float bayer4(vec2 p) {
	ivec2 i = ivec2(mod(p, 4.0));
	int m[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[i.y * 4 + i.x]) + 0.5) / 16.0;
}

// How solid a point is (1 solid, 0 faded away).
float near_solid(vec3 world, vec3 cam) {
	if (world.y < -0.25) {
		return 1.0;   // (the island under the lawn never fades)
	}
	vec2 c = cam.xz;
	float to_target = length(look_target.xz - c);
	float to_here = length(world.xz - c);
	float gone = smoothstep(0.0, fade_over, to_target - to_here);
	return mix(1.0, fade_keep, gone);
}

void fade_discard(vec3 world, vec3 cam, vec2 frag) {
	if (near_solid(world, cam) < bayer4(frag)) {
		discard;
	}
}
