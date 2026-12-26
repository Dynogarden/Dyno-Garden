// The koi in the Colosseum's pond: all of them are one batch, and swim by themselves
// here. Each goes round its own oval (INSTANCE_CUSTOM: half its width and depth
// in m, where it starts, laps a second: minus goes the other way), tail waving.
// The model's colors say what's what (red: skin, green: patches, blue: fins, black: eyes).
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform vec4 water : source_color = vec4(0.17, 0.50, 0.88, 1.0);
uniform float under = 0.14;     // how much of the water's blue lies over them
uniform vec4 skin_a : source_color = vec4(1.0, 0.545, 0.29, 1.0);     // orange with white patches
uniform vec4 patch_a : source_color = vec4(1.0, 0.957, 0.91, 1.0);    // white with orange, or slate, patches
uniform vec4 skin_c : source_color = vec4(1.0, 0.79, 0.30, 1.0);      // golden
uniform vec4 patch_d : source_color = vec4(0.30, 0.34, 0.42, 1.0);
varying flat vec3 skin;
varying flat vec3 spot;

void vertex() {
	int kind = INSTANCE_ID % 4;
	skin = kind == 0 ? skin_a.rgb : (kind == 2 ? skin_c.rgb : patch_a.rgb);
	spot = kind == 1 ? skin_a.rgb : (kind == 3 ? patch_d.rgb : patch_a.rgb);
	vec4 path = INSTANCE_CUSTOM;
	float a = (path.z + TIME * path.w) * TAU;
	vec3 q = VERTEX;   // (its nose is toward -z)
	float tail = max(0.0, q.z + 0.25);   // the tail swings, the head hardly
	q.x += sin(TIME * 5.0 + path.z * 40.0 - q.z * 3.0) * 0.2 * tail;
	vec2 go = normalize(vec2(-sin(a) * path.x, cos(a) * path.y)) * sign(path.w);   // the way it's heading
	VERTEX = vec3(-go.y * q.x - go.x * q.z, q.y, go.x * q.x - go.y * q.z);
	VERTEX.xz += vec2(cos(a) * path.x, sin(a) * path.y) / length(MODEL_MATRIX[0].xyz);
}

void fragment() {
	vec3 c = COLOR.r > 0.5 ? skin : (COLOR.g > 0.5 ? spot : (COLOR.b > 0.5 ? mix(skin, vec3(1.0), 0.35) : vec3(0.05)));
	ALBEDO = mix(c, water.rgb, under);
}
