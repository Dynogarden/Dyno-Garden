// Dino skin: flat cartoon colors with one soft shadow band, like the
// owner's drawings. The models carry a hidden mask in their vertex colors:
// red = the cream parts (chest, belly, horns) that take the tummy color,
// green = darker speckles, blue = the pale blue parts (wings, tail ball, tail
// heart) that take the accent color; red and blue together = the pink heart. Each dino sets its own colors
// (uniforms, so every dino shares one material). What alpha leaves out: the
// freckles only a grown blob has.
shader_type spatial;
render_mode cull_back;
#include "res://shaders/dither_fade.gdshaderinc"

uniform vec4 main_color : source_color = vec4(0.502, 0.659, 0.627, 1.0);
uniform vec4 tummy_color : source_color = vec4(0.94, 0.92, 0.85, 1.0);
uniform vec4 accent_color : source_color = vec4(0.84, 0.93, 0.99, 1.0);
uniform vec4 heart_color : source_color = vec4(0.97, 0.52, 0.70, 1.0);
uniform float flash = 0.0;          // a pink glow when petted (0 to 1)
uniform float grown = 0.0;          // how far a blob has its grown shape: freckles come in down its back (Tune.GROWN)
uniform float finish = 0.0;         // 0 plain, 1 shiny (a glossy gleam), 2 jewel (glassy, sparkling)

uniform float shadow_strength = 0.28;        // how much darker the shadow band is
uniform float speck_dark = 0.84;             // speckles are this much of the skin color
uniform vec4 shadow_tint : source_color = vec4(0.55, 0.6, 0.85, 1.0);  // shadows lean cool, like hand shading
uniform float rim = 0.18;                    // a soft light edge

#include "res://shaders/glow_light.gdshaderinc"   // (lit by glowing things nearby)
varying vec4 mask;
varying flat float v_finish;
varying vec3 v_world;

void vertex() {
	mask = COLOR;
	v_finish = finish;
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash3(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

void fragment() {
	dither_fade(FRAGCOORD.xy);
	// A reshaped surface (shape keys stacked, e.g. the sleepy curl) can now
	// and then end up with no facing at all, which lights as pure black:
	// face the camera instead.
	if (!(dot(NORMAL, NORMAL) > 1e-6)) {
		NORMAL = VIEW;
	}
	NORMAL = normalize(NORMAL);
	float pale = smoothstep(0.4, 0.6, mask.r);
	float accent = smoothstep(0.4, 0.6, mask.b);
	float speck = smoothstep(0.4, 0.6, max(mask.g, (1.0 - mask.a) * grown)) * (1.0 - pale);
	vec3 c = mix(main_color.rgb, tummy_color.rgb, pale);
	c = mix(c, accent_color.rgb, accent);
	c = mix(c, heart_color.rgb, pale * accent);   // red + blue: the tail's pink heart
	c *= mix(1.0, speck_dark, speck);
	c = mix(c, vec3(1.0, 0.62, 0.78), flash * 0.35);
	float shiny = step(0.5, v_finish) * step(v_finish, 1.5);
	float jewel = step(1.5, v_finish);
	c = mix(c, min(c * 1.12 + 0.06, vec3(1.0)), jewel);   // jewel: lighter, like colored glass
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = c * fres * rim;
	// Shiny: a bright glossy edge. Jewel: lit from inside, a glassy white
	// edge and little twinkling sparkles.
	EMISSION += shiny * vec3(1.0) * fres * 0.18;
	float cell = hash3(floor(v_world * 16.0));
	float twinkle = step(0.975, cell) * (0.5 + 0.5 * sin(TIME * 5.0 + cell * 60.0));
	EMISSION += jewel * (c * (1.0 - fres) * 0.12 + vec3(1.0) * fres * 0.28 + vec3(1.0) * twinkle * 0.8);
	EMISSION += glow_on(c, v_world, normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz));
}

void light() {
	if (!LIGHT_IS_DIRECTIONAL) {
		// A lamp (the lanterns): a soft warm glow fading with distance,
		// not the sun's hard cartoon edge.
		float wrap = 0.35 + 0.65 * smoothstep(-0.2, 0.4, dot(NORMAL, LIGHT));
		DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * wrap / PI;
	} else {
		float ndl = dot(NORMAL, LIGHT);
		float lit = smoothstep(0.0, 0.06, ndl) * smoothstep(0.35, 0.5, ATTENUATION);
		vec3 dark = (1.0 - shadow_strength) * mix(vec3(1.0), shadow_tint.rgb, 0.4);
		DIFFUSE_LIGHT += mix(dark, vec3(1.0), lit) * LIGHT_COLOR / PI;
		if (v_finish > 0.5) {
			// A crisp cartoon highlight for shiny and jewel finishes.
			vec3 h = normalize(LIGHT + VIEW);
			float s = smoothstep(0.985, 0.99, dot(NORMAL, h)) * lit;
			SPECULAR_LIGHT += s * LIGHT_COLOR / PI * (v_finish > 1.5 ? 0.8 : 0.65);
		}
	}
}
