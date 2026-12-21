// How wide the ink line is (shared by outline.gdshader and outline_fade):
// `width` screen pixels (at 720 px tall) at ref_dist metres from the camera,
// growing a little as the camera comes closer and shrinking a little as it
// goes further (by (ref_dist / distance) ^ zoom_k, kept between min_k and
// max_k), so a line looks about as bold on a zoomed-in dino as on a small
// far-away one. Look.outline sets these from Tune.INK.
uniform float ref_dist = 20.0;
uniform float zoom_k = 0.5;
uniform float min_k = 0.8;
uniform float max_k = 1.8;

float ink_scale(float view_depth) {
	return clamp(pow(ref_dist / max(view_depth, 0.05), zoom_k), min_k, max_k);
}
