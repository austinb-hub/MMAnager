shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, fog_disabled;
// The office: one flat ink, shaded like everything else, at night (the lamp will print its own pool).
// A second ink in stretched blots along x gives wood grain, as tools/art/desk.py did.
#include "res://fight/poster.gdshaderinc"
uniform vec3 color : source_color = vec3(0.5);
uniform vec3 second : source_color = vec3(0.5);
uniform float cover = 0.0;        // 0 is no grain; else where the second ink starts, as in the old ramp
uniform float shape = 0.95;       // darkest the shape shading gets; walls and floor stop at the shade tone
uniform sampler2D print : source_color, filter_linear_mipmap_anisotropic, hint_default_transparent;   // a printed page, over the ink
const vec3 NIGHT = vec3(0.46, 0.40, 0.46);
varying vec3 at;

float hash(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
float noise(vec3 p) {
	vec3 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() { at = VERTEX; }

void fragment() {
	vec3 c = color;
	if (cover > 0.0) {
		vec3 p = at * vec3(0.9, 13.0, 13.0) * 3.4;
		c = mix(color, second, step(cover, noise(p) * 0.65 + noise(p * 2.0) * 0.35));
	}
	vec4 drawn = texture(print, UV);
	c = mix(c, drawn.rgb, drawn.a);
	ALBEDO = c * NIGHT;
	ROUGHNESS = 0.35;
	SPECULAR = 0.0;
	press = vec3(shape, 0.6, 0.0);
}
