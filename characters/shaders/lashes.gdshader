shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, fog_disabled, depth_draw_never;
#include "res://characters/shaders/painted.gdshaderinc"
// Single lashes on the strip along each lid: rooted on its edge, thin at the tip, some leaning into each other.
uniform vec3 hair : source_color = vec3(0.02, 0.012, 0.01);
uniform bool woman = false;
varying vec3 rp;
float rnd(float n) { return fract(sin(n * 91.7) * 437.5); }
float lash(vec2 uv, float many, float shift, bool under) {
	float v = (uv.y - 0.46) / 0.54;      // 0 on the edge of the lid, 1 at the end of the strip
	float x = uv.x * many + shift;
	float px = max(fwidth(x), 0.0001), best = 0.0;
	for (float o = -2.0; o <= 2.0; o += 1.0) {
		float i = floor(x) + o, r = rnd(i + shift * 7.0), q = rnd(i * 1.7 + 3.0);
		float tall = (under ? 0.42 : woman ? 1.0 : 0.74) * (0.50 + 0.50 * r) * smoothstep(-0.02, 0.22, uv.x) * smoothstep(1.03, 0.86, uv.x);
		float k = v / max(tall, 0.01);
		float mid = i + 0.5 + (q - 0.5) * 0.7 + (uv.x - 0.42) * 2.6 * k + ((r - 0.5) * 2.2) * k * k;
		float w = (under ? 0.12 : 0.23) * (1.0 - 0.9 * clamp(k, 0.0, 1.0)), seen = max(w, px * 0.5);
		best = 1.0 - (1.0 - best) * (1.0 - smoothstep(seen + px * 0.5, seen - px * 0.5, abs(x - mid)) * w / seen * smoothstep(1.0, 0.8, k));
	}
	return max(best, under ? 0.0 : 0.9 * smoothstep(0.10, 0.02, v) * smoothstep(0.02, 0.2, uv.x) * smoothstep(1.0, 0.9, uv.x));
}
void vertex() { rp = on_fighter(vec3(UV2, COLOR.r * 0.9 - 0.3)); }
void fragment() {
	bool under = rp.y < 1.6655;
	ALPHA = 0.94 * max(lash(UV, under ? 26.0 : 44.0, 0.0, under), under ? 0.0 : lash(UV, 37.0, 0.37, under)) * step(0.46, UV.y);
	ALBEDO = hair * 0.4;
	facing = NORMAL;
	wet = 0.0;
	flush = 0.0;
	ROUGHNESS = 0.25;
	SPECULAR = 0.0;
}
