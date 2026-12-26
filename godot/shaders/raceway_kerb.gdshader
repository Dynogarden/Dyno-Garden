// The kerb round the raceway's roads (make_raceway.py "The roads"): blocks of white
// and the road's own color. UV.y is meters along it, UV.x across it; COLOR says
// whose color: red the Power roads', green the beach's, neither the Run roads'.
shader_type spatial;
render_mode cull_disabled;

uniform vec4 line : source_color = vec4(1.0, 0.98, 0.94, 1.0);
uniform vec4 run : source_color = vec4(0.37, 0.81, 0.55, 1.0);
uniform vec4 power : source_color = vec4(0.95, 0.49, 0.48, 1.0);
uniform vec4 shore : source_color = vec4(0.42, 0.78, 0.92, 1.0);
uniform float shadow_strength = 0.3;
uniform vec4 shadow_tint : source_color = vec4(0.55, 0.6, 0.85, 1.0);

varying vec4 whose;

void vertex() {   // (a hair nearer the camera than the road it edges: raceway_track.gdshader)
	whose = COLOR;
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	v.xyz *= 1.0 - 0.0008;
	POSITION = PROJECTION_MATRIX * v;
}

void fragment() {
	float ay = fwidth(UV.y) * 0.75 + 0.0001;
	float block = 1.0 - smoothstep(0.65 - ay, 0.65 + ay, abs(fract(UV.y / 2.6) * 2.6 - 1.3));
	vec3 own = whose.r > 0.5 ? power.rgb : (whose.g > 0.5 ? shore.rgb : run.rgb);
	ALBEDO = mix(line.rgb, own, block);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {   // (the same cartoon light as toon.gdshader)
	float lit = smoothstep(0.0, 0.08, dot(NORMAL, LIGHT)) * smoothstep(0.35, 0.5, ATTENUATION);
	vec3 dark = (1.0 - shadow_strength) * mix(vec3(1.0), shadow_tint.rgb, 0.4);
	DIFFUSE_LIGHT += mix(dark, vec3(1.0), lit) * LIGHT_COLOR / PI;
}
