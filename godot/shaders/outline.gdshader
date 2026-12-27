// The thick dark ink line around everything (an "inverted hull": the model
// drawn again, a little fatter, back faces only). Its width is in screen
// pixels, a little more up close and less far off (ink_width.gdshaderinc).
shader_type spatial;
render_mode unshaded, cull_front, depth_draw_always;
#include "res://shaders/outline.gdshaderinc"
