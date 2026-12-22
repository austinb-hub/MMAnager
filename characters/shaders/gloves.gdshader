shader_type spatial;
#ifdef POSTER
render_mode ambient_light_disabled, fog_disabled;
#include "res://fight/poster.gdshaderinc"
#endif
// UV = place on the hand in metres (across, along), COLOR.g = height off the back of the hand.
uniform vec3 color : source_color = vec3(0.022, 0.022, 0.026);
uniform vec3 trim : source_color = vec3(0.55, 0.05, 0.04);
uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
void fragment() {
	float z = COLOR.g * 0.2 - 0.1;
	vec3 c = color;
	float back = smoothstep(0.004, 0.010, z);
	float cuff = smoothstep(-0.018, -0.0195, UV.y);
	float strap = cuff * smoothstep(0.012, 0.010, abs(UV.y + 0.034));
	c = mix(c, trim, strap * 0.95);
	float badge = back * smoothstep(0.0135, 0.0128, abs(UV.y - 0.046) + 0.35 * abs(UV.x - 0.004)) * smoothstep(0.024, 0.023, abs(UV.x - 0.004));
	float ring = smoothstep(0.0022, 0.0012, abs(length((vec2(UV.x - 0.004, UV.y - 0.046)) * vec2(1.0, 1.0)) - 0.0085));
	float slash = smoothstep(0.0018, 0.0010, abs((UV.x - 0.004) - (UV.y - 0.046) * 0.7)) * step(length(vec2(UV.x - 0.004, UV.y - 0.046)), 0.0085);
	c = mix(c, vec3(0.78), max(ring, slash) * back);
	float seam = smoothstep(0.0011, 0.0004, abs(UV.y - 0.070)) * back;
	seam = max(seam, smoothstep(0.0011, 0.0004, abs(UV.y + 0.0185)));
	seam = max(seam, smoothstep(0.0010, 0.0004, abs(UV.y - 0.0215)) * back);
	c *= 1.0 - 0.65 * seam;
	float stitch = smoothstep(0.0007, 0.0003, abs(abs(UV.y - 0.070) - 0.0024)) * back * step(0.45, fract(UV.x * 330.0));
	c = mix(c, trim * 0.9 + 0.05, stitch);
	ALBEDO = c;
	vec2 g = texture(grain, vec2(UV.x + z * 0.7, UV.y) * 9.0).xy - 0.5;
	NORMAL_MAP = normalize(vec3(g * 0.30, 1.0)) * 0.5 + 0.5;
	ROUGHNESS = mix(0.42, 0.78, strap) + g.x * 0.2;
	SPECULAR = 0.45;
	AO = 1.0 - 0.6 * seam;
#ifdef POSTER
	ALBEDO = mix(INK * 1.6, min(trim * 1.7, vec3(0.9)), ink_edge(0.5, strap));
	ALBEDO = mix(ALBEDO, PAPER, ink_edge(0.5, max(ring, slash) * back));
	NORMAL_MAP = vec3(0.5, 0.5, 1.0);
	AO = 1.0;
	SPECULAR = 0.0;
	ROUGHNESS = 0.7;
	press = vec3(0.6, 0.0, 0.12);
#endif
}
