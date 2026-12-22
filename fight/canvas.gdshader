shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, fog_disabled;
// The mat: the painted canvas picture pulled apart into bare paper, black ink and red ink.
#include "res://fight/poster.gdshaderinc"
uniform vec3 paper : source_color = vec3(0.9);
uniform sampler2D art : source_color, filter_linear_mipmap_anisotropic;
varying vec2 at;

void vertex() { at = VERTEX.xz; }

void fragment() {
	vec3 a = texture(art, UV).rgb;
	float red = ink_edge(0.22, a.r - a.g);
	float black = ink_edge(0.72, 1.0 - sqrt(a.g)) * (1.0 - red);
	ALBEDO = mix(mix(paper, vec3(0.578, 0.021, 0.014), red), INK, black);
	ROUGHNESS = 0.0;
	SPECULAR = 0.0;
	press = vec3(0.0, 0.62, 0.0);
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
}
