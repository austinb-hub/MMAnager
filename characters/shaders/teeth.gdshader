shader_type spatial;
render_mode ambient_light_disabled, fog_disabled;
#include "res://characters/shaders/painted.gdshaderinc"
// Teeth and mouth guards: one plain colour.
uniform vec3 color : source_color = vec3(0.7, 0.66, 0.56);
void fragment() {
	ALBEDO = color * mix(0.03, 1.0, smoothstep(0.023, 0.013, abs(UV2.x)));      // dark in the corners of the mouth, or white specks show when it is shut
	facing = NORMAL;
	wet = 0.2;
	flush = 0.2;
	ROUGHNESS = 0.25;
	SPECULAR = 0.0;
}
