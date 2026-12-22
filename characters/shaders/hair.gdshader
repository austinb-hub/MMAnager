shader_type spatial;
#ifdef POSTER
render_mode cull_disabled, ambient_light_disabled, fog_disabled;
#include "res://fight/poster.gdshaderinc"
#else
render_mode cull_disabled, diffuse_burley;
#endif
// One of a stack of thin shells. Each keeps only the strands that reach its height.
#include "res://characters/shaders/hairstyle.gdshaderinc"
uniform float layer : hint_range(0, 1) = 0.5;
uniform vec3 hair : source_color = vec3(0.05, 0.03, 0.02);
uniform float beard : hint_range(0, 1) = 0.0;
uniform float brow : hint_range(0, 1) = 1.0;
uniform sampler2D map_h : filter_linear_mipmap;
varying vec3 rp;
varying float len;
void vertex() {
	rp = vec3(UV2, COLOR.r * 0.9 - 0.3);
	vec3 m = textureLod(map_h, UV, 2.0).rgb;
	float face = step(0.075, rp.z) * step(rp.y, 1.71);
	float s = hair_length(rp);
	float b = beard_len * beard * (0.6 + 0.6 * smoothstep(1.62, 1.56, rp.y));
	len = m.b > max(m.r, m.g) ? 0.0032 : (m.g > m.r ? b : s);
	vec3 lie = -TANGENT;
	float flat_ = style == 5 || style == 6 ? 0.80 : (style == 2 ? 0.45 : (style == 3 ? 0.05 : 0.30));
	if (m.b > max(m.r, m.g)) flat_ = 0.85;
	else if (m.g > m.r) { lie = vec3(0.0); flat_ = 0.12; }
	VERTEX += (NORMAL * (1.0 - flat_ * 0.62) + lie * flat_ * layer) * len * layer + NORMAL * 0.0004;
	NORMAL = normalize(NORMAL + lie * flat_ * 0.35);
}
void fragment() {
	vec3 m = texture(map_h, UV).rgb;
	if (style == 0) m.r *= 0.0;
	m.b *= smoothstep(1.0 - brow, 1.25 - brow, m.b);
	float dens = max(max(m.r, m.b * 0.95), m.g * smoothstep(0.12, 0.55, beard));
	vec2 q = UV * vec2(0.364, 0.68) * 900.0;
	bool curly = style == 3 && m.r > max(m.g, m.b);
	bool lay = (style == 5 || style == 6 || style == 2) && m.r > max(m.g, m.b);
	if (lay) q = vec2(q.x * 0.10 + 3.0 * noise2(q * 0.03), q.y * 1.1 + 2.0 * noise2(q * vec2(0.02, 0.05)));
	if (m.b > max(m.r, m.g)) q = vec2(q.x * 0.75, q.y * 2.2 + q.x * 0.9);
	else if (m.g > m.r) q *= 1.45;
	float clump = 1.0;
	if (curly) {
		vec2 k = q * 0.105 + 1.3 * vec2(noise2(q * 0.09), noise2(q * 0.09 + 17.0));
		vec2 id = floor(k); vec2 f = fract(k) - 0.5;
		clump = smoothstep(0.62, 0.12, length(f) + 0.25 * hash21(id));
		q += 5.0 * vec2(sin(layer * 9.0 + hash21(id) * 6.28), cos(layer * 9.0 + hash21(id) * 6.28));
	}
	vec2 id = floor(q); vec2 f = fract(q) - 0.5;
	float r = hash21(id);
	float keep = step(hash21(id + 9.2), smoothstep(0.03, 0.75, dens) * 1.05);
	float tuft = 0.72 + 0.28 * noise2(q * 0.11);
	float tall = mix(0.50, 1.0, r) * (0.35 + 0.65 * clump) * tuft;
	float w = 0.56 * (1.0 - 0.70 * layer / max(tall, 0.01));
	float near = step(length(f + (vec2(r, hash21(id + 3.1)) - 0.5) * 0.45), w) * step(layer, tall) * keep;
	vec2 cq = q * 0.33;
	float far = step(layer, (0.30 + 0.75 * noise2(cq)) * tuft * (0.35 + 0.65 * clump) * smoothstep(0.1, 0.9, dens + 0.35 * (noise2(cq * 1.7 + 5.0) - 0.5)));
	float blur = step(0.62, max(fwidth(q.x), fwidth(q.y)));
	ALPHA = mix(near, far, blur) * step(0.05, dens);
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	float v = mix(0.45 + 1.0 * r, 0.75 + 0.4 * noise2(cq + 3.0), blur);
	ALBEDO = (hair * 1.25 + 0.006) * v * (0.30 + 1.0 * layer);
	vec3 t = vec3(r - 0.5, hash21(id + 1.7) - 0.5, 0.0) * mix(1.0, 0.3, blur);
	NORMAL = normalize(NORMAL + t);
	ROUGHNESS = 0.50;
	SPECULAR = 0.45;
	AO = 0.30 + 0.70 * layer;
	AO_LIGHT_AFFECT = 0.5;
#ifdef POSTER
	ALBEDO = hair * 0.8 + INK;
	AO = 1.0;
	SPECULAR = 0.0;
	ROUGHNESS = 0.9;
	press = vec3(0.7, 0.0, 0.0);
#endif
}
