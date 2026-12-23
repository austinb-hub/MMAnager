shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, fog_disabled;
#include "res://characters/shaders/painted.gdshaderinc"
uniform vec3 hair : source_color = vec3(0.02, 0.012, 0.01);
void fragment() {
	float x = UV.x * 46.0 + UV.y * (UV.x - 0.5) * 9.0;
	float r = fract(sin(floor(x) * 91.7) * 437.5);
	float w = 0.34 * (1.0 - UV.y / (0.55 + 0.45 * r));
	ALPHA = max(step(abs(fract(x) - 0.5), w) * step(UV.y, 0.34), step(UV.y, 0.12));      // short: long ones clump at the far eye
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ALBEDO = hair * 0.5;
	facing = NORMAL;
	wet = 0.0;
	flush = 0.0;
	ROUGHNESS = 0.25;
	SPECULAR = 0.0;
}
