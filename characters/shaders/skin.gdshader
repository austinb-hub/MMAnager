shader_type spatial;
render_mode ambient_light_disabled, fog_disabled;
#include "res://characters/shaders/painted.gdshaderinc"
// Skin, with the marks of the fight, body hair, brows, and the dark under stubble and short hair.
// UV2 and COLOR.r hold where the point sits on the standing body, so marks stay put as he moves.
uniform bool head = false;
uniform vec3 skin : source_color = vec3(0.56, 0.34, 0.23);
uniform vec3 hair : source_color = vec3(0.05, 0.03, 0.02);
uniform float brow : hint_range(0, 1.4) = 1.0;
uniform float body_hair : hint_range(0, 1) = 0.35;
uniform float definition : hint_range(0, 1.5) = 1.0;
uniform float sweat : hint_range(0, 1) = 0.0;
uniform float cut : hint_range(0, 1) = 0.0;
uniform float bruise : hint_range(0, 1) = 0.0;
uniform float body_red : hint_range(0, 1) = 0.0;
uniform float leg_red : hint_range(0, 1) = 0.0;
uniform sampler2D map_soft : filter_linear_mipmap_anisotropic; // map_n without the fine relief: what the light sees
uniform sampler2D scalp_d : hint_default_transparent, filter_linear, repeat_disable;
uniform sampler2D scalp_n : hint_default_transparent, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D beard_n : hint_default_transparent, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 beard_hair : source_color = vec3(0.05, 0.03, 0.02);
uniform float shaved = 1.0;       // under 1, the shadow of a shaved head
uniform float recede = 0.0;
uniform float seed = 0.0;
uniform sampler2D map_n : hint_default_white, filter_linear_mipmap_anisotropic; // z: occlusion
uniform sampler2D map_d : filter_linear_mipmap_anisotropic; // tone, blood, roughness, palm or lip
uniform sampler2D map_h : hint_default_black, filter_linear_mipmap_anisotropic; // head: b brow. Body: r hair
varying vec3 rp;

float hash21(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float noise2(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1, 0)), f.x), mix(hash21(i + vec2(0, 1)), hash21(i + vec2(1, 1)), f.x), f.y);
}
float hash(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float vnoise(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1,0,0)), f.x), mix(hash(i + vec3(0,1,0)), hash(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(hash(i + vec3(0,0,1)), hash(i + vec3(1,0,1)), f.x), mix(hash(i + vec3(0,1,1)), hash(i + vec3(1,1,1)), f.x), f.y), f.z);
}
float fbm(vec3 p) { return vnoise(p) * 0.55 + vnoise(p * 2.13 + 4.0) * 0.30 + vnoise(p * 4.7 + 9.0) * 0.15; }
// moles or freckles: at most one to a cell of the resting body
float spots(vec3 p, float cell, float size, float chance) {
	vec3 q = p / cell + seed; vec3 i = floor(q);
	vec3 c = vec3(hash(i + 1.3), hash(i + 5.1), hash(i + 8.7)) * 0.6 + 0.2;
	float r = size / cell * (0.5 + hash(i + 3.3));
	return smoothstep(r, r * 0.45, length(fract(q) - c)) * step(1.0 - chance, hash(i + 2.7));
}
void vertex() { rp = vec3(UV2, COLOR.r * 0.9 - 0.3); }

void fragment() {
	vec4 d = texture(map_d, UV);
	vec3 nt = texture(map_n, UV).xyz;
	vec3 hm = texture(map_h, UV).rgb;
	vec2 px = UV * (head ? vec2(0.364, 0.68) : vec2(1.0));
	float light = dot(skin, vec3(0.35, 0.5, 0.15));
	float pale = smoothstep(0.05, 0.35, light);
	float lip = head ? d.a * smoothstep(1.14, 0.90, length(vec2(rp.x / 0.0265, (rp.y - 1.5945) / 0.0088))) : 0.0;
	float palm = head ? 0.0 : d.a;
	// tone: never one flat colour
	float big = fbm(rp * 7.0 + seed) - 0.5;
	float mid = fbm(rp * 42.0 + seed) - 0.5;
	vec3 c = mix(vec3(light), skin, 0.80) * (1.0 + (d.r - 0.5) * 1.1);
	c *= 1.0 + vec3(0.05, -0.16, -0.24) * big + vec3(0.02, -0.18, -0.22) * mid;
	// blood near the surface: nose, cheeks, ears, elbows, knuckles, and wherever he has been working
	float blood = d.g * 1.2;
	if (head) {
		vec3 a = vec3(abs(rp.x), rp.yz);
		blood += 0.55 * smoothstep(0.030, 0.006, length((a - vec3(0.0, 1.634, 0.165)) * vec3(1.0, 0.8, 0.7)));
		blood += 0.40 * smoothstep(0.036, 0.008, length((a - vec3(0.046, 1.636, 0.118)) * vec3(1.0, 1.1, 0.6)));
		blood += 0.25 * smoothstep(0.030, 0.0, abs(rp.y - 1.715)) * step(0.1, rp.z);
	} else blood += 0.35 * smoothstep(1.30, 1.46, rp.y) * smoothstep(0.02, 0.10, rp.z) + 0.25 * smoothstep(0.45, 0.62, fbm(rp * 11.0 + 3.0));
	blood = clamp(blood * (0.75 + mid), 0.0, 1.3);
	c = mix(c, c * vec3(1.10, 0.66, 0.60) + vec3(0.010, 0.0, 0.0), clamp(blood * mix(0.35, 0.62, pale), 0.0, 1.0));
	c = mix(c, mix(vec3(0.62, 0.36, 0.27), skin, 0.45), palm * smoothstep(0.42, 0.10, light) * 0.75);
	// eye sockets a little darker and cooler
	if (head) c *= mix(vec3(1.0), vec3(0.80, 0.70, 0.72), smoothstep(0.022, 0.006, length((vec3(abs(rp.x), rp.yz) - vec3(0.033, 1.663, 0.135)) * vec3(0.8, 1.2, 0.5))) * 0.75);
	c = mix(c, skin * mix(vec3(0.86, 0.66, 0.66), vec3(0.80, 0.56, 0.56), pale), lip * 0.70);
	float freck = spots(rp, 0.0075, 0.0011, 0.35) * smoothstep(0.42, 0.62, fbm(rp * 15.0)) * pale;
	c *= mix(vec3(1.0), vec3(0.76, 0.62, 0.52), freck * 0.75);
	float mole = spots(rp + 0.3, 0.045, 0.0017, 0.34);
	c = mix(c, c * vec3(0.38, 0.26, 0.22), mole * 0.9);

	// hair on the body, thin and dark, following the limb
	float strand = 0.0;
	if (!head) {
		vec2 q = px * vec2(760.0, 170.0) + vec2(noise2(px * 60.0) * 9.0 + noise2(px * 210.0) * 2.0, 0.0);
		float where = hm.r * body_hair * 1.5;
		for (int k = 0; k < 2; k++) {
			vec2 id = floor(q); vec2 f = fract(q); float r = hash21(id);
			float fade = smoothstep(1.2, 0.35, fwidth(q.x));
			float s = smoothstep(0.17, 0.05, abs(f.x - 0.3 - 0.35 * r - 0.3 * (f.y - 0.5) * (r - 0.5))) * step(1.0 - where, hash21(id + 7.7)) * smoothstep(0.0, 0.25, f.y) * smoothstep(1.0, 0.5, f.y);
			strand = max(strand, mix(where * 0.10, s, fade));
			q = q * vec2(0.83, 1.21) + 31.7;
		}
		c = mix(c, hair * 0.6 + c * 0.12, strand * 0.35);
	}
	// damage
	vec3 h = rp - vec3(0.0, 1.668, 0.045);
	float blood_run = 0.0;
	if (head) {
		float rag = 0.006 * (vnoise(rp * 45.0) - 0.5);
		float eye = smoothstep(0.034, 0.012, length((h - vec3(0.034, -0.006, 0.088)) * vec3(0.9, 1.25, 0.5)) + rag);
		float cheek = smoothstep(0.036, 0.010, length((h - vec3(-0.045, -0.026, 0.070)) * vec3(1.0, 1.1, 0.6)) + rag);
		float jaw = smoothstep(0.030, 0.008, length((h - vec3(0.040, -0.078, 0.070)) * vec3(1.0, 1.0, 0.6)) + rag);
		float nose = smoothstep(0.022, 0.008, length((h - vec3(0.0, -0.020, 0.110)) * vec3(1.0, 0.7, 0.6)));
		c = mix(c, c * vec3(1.02, 0.60, 0.60), clamp((cheek + jaw * 0.7 + nose * 0.8) * bruise, 0.0, 0.85));
		c = mix(c, c * vec3(0.98, 0.52, 0.56), clamp(smoothstep(0.0, 0.5, eye) * bruise, 0.0, 0.8));
		c = mix(c, c * vec3(0.56, 0.36, 0.52), smoothstep(0.35, 0.95, eye) * bruise * 0.85);
		// a split brow, and one clean run of blood that thins out and ends in a drop
		vec2 g2 = vec2(h.x - 0.046, h.y - 0.0165 + (h.x - 0.046) * 0.30);
		float gash = smoothstep(1.0, 0.75, length(g2 / vec2(0.0075, 0.0022)) ) * step(0.04, h.z);
		float down = clamp((0.017 - h.y) / (0.030 + 0.080 * cut), 0.0, 1.0);
		float x0 = 0.0465 + 0.0050 * down + 0.0016 * sin(down * 5.0);
		float wide = mix(0.0024, 0.0011, down) + 0.0012 * smoothstep(0.90, 0.97, down);
		float run = smoothstep(wide, wide - 0.0007, abs(h.x - x0)) * step(h.y, 0.017) * step(down, 0.995) * step(0.0, h.z);
		float smear = smoothstep(0.022, 0.006, length((h - vec3(0.046, 0.008, 0.07)) * vec3(1.0, 1.0, 0.4)) + rag);
		c = mix(c, c * vec3(0.95, 0.42, 0.40), smear * smoothstep(0.3, 0.9, cut) * 0.7);
		blood_run = clamp(max(gash, run), 0.0, 1.0) * smoothstep(0.0, 0.25, cut);
		c = mix(c, vec3(0.27, 0.010, 0.008), blood_run * 0.95);
	} else {
		float ribs = smoothstep(0.15, 0.03, length((rp - vec3(0.12, 1.17, 0.09)) * vec3(1.0, 0.8, 0.9))) + smoothstep(0.12, 0.03, length((rp - vec3(-0.09, 1.30, 0.13)) * vec3(1.0, 0.8, 0.9)));
		c = mix(c, c * vec3(1.10, 0.55, 0.52), clamp(ribs, 0.0, 1.0) * body_red * (0.35 + 0.9 * vnoise(rp * 26.0)));
		float thigh = smoothstep(0.15, 0.03, length((rp - vec3(0.21, 0.60, 0.04)) * vec3(1.0, 0.6, 0.8)));
		float shin = smoothstep(0.10, 0.02, length((rp - vec3(0.20, 0.36, 0.05)) * vec3(1.0, 0.6, 0.8)));
		c = mix(c, c * vec3(1.08, 0.48, 0.50), clamp(thigh + 0.6 * shin, 0.0, 1.0) * leg_red * (0.45 + 0.8 * vnoise(rp * 22.0)));
	}
	// roots, stubble and brows
	float cover = 0.0;
	if (head) {
		// the fade: the skin darkens before the hair starts
		float off = receded(rp, recede);
		float roots = shaved * texture(scalp_n, UV).a * (off > 0.0 ? smoothstep(-0.005, 0.007, texture(scalp_d, UV).w - off) : 1.0);
		float stub = texture(beard_n, UV).a;
		c = mix(c, beard_hair * 1.15 + c * 0.10, stub);
		cover = max(roots, smoothstep(0.08, 0.62, hm.b * brow) * min(0.86 * brow, 0.96));
		c = mix(c, hair * (roots > brow * hm.b ? 1.15 : 0.60) + c * 0.10, clamp(cover, 0.0, 0.96));
	}
	ALBEDO = skin_ink(c) * mix(vec3(0.42, 0.24, 0.26), vec3(1.0), smoothstep(0.16, 0.50, nt.z));
	vec2 soft = (texture(map_soft, UV).xy * 2.0 - 1.0) * (head ? 1.15 : 1.35) * definition;
	facing = normalize(normalize(TANGENT) * soft.x + normalize(BINORMAL) * soft.y + normalize(NORMAL));
	float film = smoothstep(0.62 - 0.40 * sweat, 0.72 - 0.30 * sweat, fbm(rp * vec3(17.0, 9.0, 17.0) + 2.0)) * smoothstep(0.02, 0.35, sweat);
	wet = clamp((film * 0.14 + blood_run * 0.7) * (1.0 - cover), 0.0, 1.0);
	flush = 1.0 - 0.6 * cover;
	ROUGHNESS = 0.25;
	SPECULAR = 0.0;
}
