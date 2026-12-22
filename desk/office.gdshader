shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, fog_disabled;
// The office: one flat ink, shaded like everything else, at night. Under the desk lamp the inks print in
// full, never black, and fade back to night towards the edge of the pool (docs/office_3d.md).
// A second ink in stretched blots along x gives wood grain.
#define OWN_LIGHT
#include "res://fight/poster.gdshaderinc"
uniform vec3 color : source_color = vec3(0.5);
uniform vec3 second : source_color = vec3(0.5);
uniform float cover = 0.0;        // 0 is no grain; else where the second ink starts, as in the old ramp
uniform float shape = 0.95;       // darkest the shape shading gets; walls and floor stop at the shade tone
uniform bool glow = false;        // glow_<hex>: the lit inside of the lamp, flat, while the lamp is on
uniform bool lamp_on = false;
uniform vec3 lamp_at;             // the lamp's pool: a cone from lamp_at along lamp_dir, fading out by lamp_reach
uniform vec3 lamp_dir = vec3(0, -1, 0);
uniform float lamp_cos = 0.5;
uniform float lamp_reach = 0.0;
uniform sampler2D print : source_color, filter_linear_mipmap_anisotropic, hint_default_transparent;   // a printed page, over the ink
const vec3 NIGHT = vec3(0.46, 0.40, 0.46);
const float LAMP = 1.2;           // under the lamp, inks print this much brighter than in full
instance uniform float id = 0.35;                      // what the ink lines take it for, see fight/outline.gdshader
instance uniform float hover = 0.0;                    // 1 with the cursor on it: printed in full and brighter, and raised by lift
instance uniform vec3 lift = vec3(0.0);                // metres in the world
varying vec3 at;
varying vec3 world;
varying float pool;              // 1 under the lamp, 0 outside its pool

float hash(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
float noise(vec3 p) {
	vec3 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() { at = VERTEX; VERTEX += inverse(mat3(MODEL_MATRIX)) * lift * hover; world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec3 c = color;
	if (cover > 0.0) {
		vec3 p = at * vec3(0.9, 13.0, 13.0) * 3.4;
		c = mix(color, second, step(cover, noise(p) * 0.65 + noise(p * 2.0) * 0.35));
	}
	vec4 drawn = texture(print, UV);
	c = mix(c, drawn.rgb, drawn.a);
	c = mix(c, c * 1.45 + vec3(0.05, 0.035, 0.015), hover);
	vec3 d = world - lamp_at;
	pool = lamp_on ? smoothstep(lamp_cos, mix(lamp_cos, 1.0, 0.45), dot(normalize(d), lamp_dir)) * smoothstep(lamp_reach, lamp_reach * 0.6, length(d)) : 0.0;
	pool = max(pool, hover);
	ROUGHNESS = id;
	SPECULAR = 0.0;
	if (glow && lamp_on) {
		ALBEDO = vec3(0.0);
		EMISSION = c;
		press = vec3(0.0);
	} else {
		ALBEDO = c;
		press = vec3(shape, 0.6, 0.0);
	}
}

// The sun prints the night: shape shade, its cast shadows, black. In the pool only the shape shade is left.
// The lamp adds nothing but its own cast shadows inside the pool, as the shade tone.
void light() {
	float lit = dot(NORMAL, normalize(vec3(-0.62, 0.62, 0.48))) * 0.5 + 0.5;
	float dark = smoothstep(0.66, 0.24, lit) * press.x;
	float turned = ink_edge(0.27, dark);
	if (LIGHT_IS_DIRECTIONAL) {
		float night = max(dark, (1.0 - ATTENUATION) * press.y);
		float shade = ink_edge(0.27, night), ink = ink_edge(0.80, night);
		DIFFUSE_LIGHT += mix(mix(vec3(1.0), SHADE, shade) * (1.0 - ink) * NIGHT, mix(vec3(1.0), SHADE, turned) * LAMP, pool);
		SPECULAR_LIGHT += INK * ink * (1.0 - pool);
	} else if (press.y > 0.0) {
		float hid = max(1.0 - step(0.06, ATTENUATION), step(dot(NORMAL, LIGHT), 0.0));
		DIFFUSE_LIGHT += (SHADE - 1.0) * LAMP * hid * (1.0 - turned) * pool;
	}
}
