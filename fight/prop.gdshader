shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, fog_disabled;
// Anything in the arena that isn't a person: one flat ink, shaded like the fighters.
#include "res://fight/poster.gdshaderinc"
uniform vec3 color : source_color = vec3(0.5);

void fragment() {
	ALBEDO = color;
	ROUGHNESS = 0.35;
	SPECULAR = 0.0;
	press = vec3(0.95, 0.6, 0.0);
}
