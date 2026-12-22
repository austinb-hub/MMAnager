shader_type spatial;
#ifdef POSTER
render_mode ambient_light_disabled, fog_disabled;
#include "res://fight/poster.gdshaderinc"
#endif
// UV is the direction out of the eyeball: (0,0) looks straight ahead.
uniform vec3 iris : source_color = vec3(0.20, 0.11, 0.05);
uniform float red : hint_range(0, 1) = 0.1;
float h(vec2 p) { return fract(sin(dot(p, vec2(12.98, 78.23))) * 43758.54); }
float n(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
void fragment() {
	float r = length(UV) / 0.40;
	float a = atan(UV.y, UV.x);
	vec3 white = mix(vec3(0.52, 0.47, 0.44), vec3(0.60, 0.33, 0.28), smoothstep(1.3, 2.3, r) * (0.35 + 0.5 * red));
	float vein = smoothstep(0.46, 0.5, 0.5 - abs(n(vec2(a * 5.0, r * 5.0)) - 0.5)) * smoothstep(1.1, 1.9, r);
	white = mix(white, vec3(0.55, 0.12, 0.09), vein * (0.25 + 0.6 * red));
	float fib = n(vec2(a * 22.0, r * 2.5)) * 0.6 + n(vec2(a * 50.0, r * 5.0)) * 0.4;
	vec3 ir = iris * (0.55 + 1.1 * fib) * mix(1.5, 0.75, smoothstep(0.35, 0.95, r));
	ir *= smoothstep(1.02, 0.80, r) * 0.85 + 0.15;
	vec3 c = mix(ir, white, smoothstep(0.93, 1.04, r));
	c = mix(vec3(0.004), c, smoothstep(0.36, 0.42, r));
	c *= mix(1.0, 0.45, smoothstep(0.12, 0.55, UV.y)) * mix(1.0, 0.75, smoothstep(-0.2, -0.5, UV.y)); // shade from the lids
	ALBEDO = c;
	ROUGHNESS = 0.08;
	SPECULAR = 0.6;
#ifdef POSTER
	ALBEDO = mix(INK, PAPER, ink_edge(1.0, r));
	SPECULAR = 0.0;
	ROUGHNESS = 0.2;
	press = vec3(0.0);
#endif
}
