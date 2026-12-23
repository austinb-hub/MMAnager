shader_type spatial;
render_mode ambient_light_disabled, fog_disabled;
#include "res://characters/shaders/painted.gdshaderinc"
// Teeth, mouth guards and the referee's latex gloves: one plain colour.
uniform vec3 color : source_color = vec3(0.7, 0.66, 0.56);
void fragment() {
	ALBEDO = color;
	facing = NORMAL;
	wet = 0.2;
	flush = 0.2;
	ROUGHNESS = 0.25;
	SPECULAR = 0.0;
}
