shader_type spatial;
#ifdef POSTER
render_mode ambient_light_disabled, fog_disabled;
#include "res://fight/poster.gdshaderinc"
#endif
uniform vec3 color : source_color = vec3(0.7, 0.66, 0.56);
uniform float rough = 0.22;
void fragment() { ALBEDO = color; ROUGHNESS = rough; SPECULAR = 0.6;
#ifdef POSTER
	SPECULAR = 0.0;
	ROUGHNESS = 0.2;
	press = vec3(0.0);
#endif
}
