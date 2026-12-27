// The ink line round thin, frilly sheets (the tutu): they have no thickness to make
// fatter, and pushed out fold by fold the line came out as spikes. This one is
// drawn from both sides and spreads away from the middle of the frill.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_always;
#define SHEET
#include "res://shaders/outline.gdshaderinc"
