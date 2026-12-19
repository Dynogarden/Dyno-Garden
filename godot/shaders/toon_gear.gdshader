// Accessories (scarves, hats, goggles...): flat cartoon colors like the
// dino skin. The models carry a mask in their vertex colors: black = the
// accessory's own color, red = trim (stripes, dots, rims, bands), blue = a
// fixed part (lenses, pompoms), green = darker knit lines. Each worn item
// sets its colors with instance uniforms. Glass parts get a glint.
shader_type spatial;
render_mode cull_back;

#include "res://shaders/toon_gear.gdshaderinc"
