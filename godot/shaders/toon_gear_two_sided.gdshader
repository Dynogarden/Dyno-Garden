// Like toon_gear, drawn from both sides: for cloth wrapped over the body
// (the sweater), where some faces end up turned inward.
shader_type spatial;
render_mode cull_disabled;

#define TWO_SIDED
#include "res://shaders/toon_gear.gdshaderinc"
