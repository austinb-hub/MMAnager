shader_type spatial;
render_mode ambient_light_disabled, fog_disabled;
#include "res://characters/shaders/painted.gdshaderinc"
// MMA glove: dark leather, padded panels a shade lighter, and a strap in the colour of his corner.
// UV = place on the closed fist in metres (across, along), COLOR.g = height off the back of the hand, COLOR.b = how deep between the pads, see tools/characters/gloves.py.
uniform vec3 color : source_color = vec3(0.022, 0.022, 0.026);
uniform vec3 trim : source_color = vec3(0.55, 0.05, 0.04);

float inside(float d) { float w = max(fwidth(d), 0.0003); return smoothstep(w, -w, d); }

void fragment() {
	float z = COLOR.g * 0.2 - 0.1;
	float back = smoothstep(0.004, 0.010, z);
	vec3 c = color * 1.9 + vec3(0.046, 0.043, 0.052);
	float knuckles = smoothstep(0.112, 0.118, UV.y);
	c *= 1.0 + 0.45 * max(knuckles, back * inside(max(abs(UV.x) - 0.036, abs(UV.y - 0.062) - 0.044)));
	float strap = inside(abs(UV.y + 0.040) - 0.0165);
	c = mix(c, trim * 1.5 + 0.01, strap);
	// the maker's mark: a bar with a notch, big enough to read as one shape
	vec2 m = UV - vec2(0.001, 0.060);
	float mark = max(abs(m.x + m.y * 0.35) - 0.017, abs(m.y) - 0.0085);
	mark = max(mark, 0.0032 - abs(m.x + m.y * 0.35 - 0.004));
	c = mix(c, vec3(0.62, 0.60, 0.56), inside(mark) * back);
	c *= mix(1.0, 0.28, smoothstep(0.10, 0.75, COLOR.b) * (1.0 - strap));      // the pads stand apart, also from across the cage
	ALBEDO = c;
	facing = NORMAL;
	wet = 0.10;
	flush = 0.2;
	ROUGHNESS = 0.75;
	SPECULAR = 0.0;
}
