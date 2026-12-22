shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, fog_disabled;
// The mat: the painted canvas picture pulled apart into bare paper and the promotion's two inks.
#include "res://fight/poster.gdshaderinc"
uniform vec3 paper : source_color = vec3(0.9);
uniform vec3 first : source_color = vec3(0.09, 0.07, 0.06);
uniform vec3 second : source_color = vec3(0.77, 0.07, 0.06);
uniform sampler2D art : source_color, filter_linear_mipmap_anisotropic;
varying vec2 at;

void vertex() { at = VERTEX.xz; }

void fragment() {
	vec3 a = texture(art, UV).rgb;
	float red = ink_edge(0.22, a.r - a.g);
	float black = ink_edge(0.72, 1.0 - sqrt(a.g)) * (1.0 - red);
	ALBEDO = mix(mix(paper, second, red), first, black);
	ROUGHNESS = 0.0;
	SPECULAR = 0.0;
	press = vec3(0.0, 0.62, 0.0);
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
}
