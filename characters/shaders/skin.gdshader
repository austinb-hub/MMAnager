shader_type spatial;
#ifdef POSTER
render_mode ambient_light_disabled, fog_disabled;
#include "res://fight/poster.gdshaderinc"
#else
render_mode diffuse_burley, specular_schlick_ggx;
#endif
// UV2 and COLOR.r hold where the point sits on the standing body, so marks stay put as he moves.
#include "res://characters/shaders/hairstyle.gdshaderinc"
uniform bool head = false;
uniform vec3 skin : source_color = vec3(0.56, 0.34, 0.23);
uniform vec3 hair : source_color = vec3(0.05, 0.03, 0.02);
uniform float beard : hint_range(0, 1) = 0.0;
uniform float brow : hint_range(0, 1) = 1.0;
uniform float body_hair : hint_range(0, 1) = 0.35;
uniform float definition : hint_range(0, 1.5) = 1.0;
uniform float sweat : hint_range(0, 1) = 0.0;
uniform float cut : hint_range(0, 1) = 0.0;
uniform float bruise : hint_range(0, 1) = 0.0;
uniform float body_red : hint_range(0, 1) = 0.0;
uniform float leg_red : hint_range(0, 1) = 0.0;
uniform sampler2D map_n : hint_default_white, filter_linear_mipmap_anisotropic; // normal xy, occlusion
uniform sampler2D map_d : filter_linear_mipmap_anisotropic; // tone, blood, roughness, palm or lip
uniform sampler2D map_h : hint_default_black, filter_linear_mipmap; // hair: scalp beard brow, or body hair
uniform sampler2D pores : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D drops : repeat_enable, filter_linear_mipmap;
varying vec3 rp;

float hash(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
float vnoise(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1,0,0)), f.x), mix(hash(i + vec3(0,1,0)), hash(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(hash(i + vec3(0,0,1)), hash(i + vec3(1,0,1)), f.x), mix(hash(i + vec3(0,1,1)), hash(i + vec3(1,1,1)), f.x), f.y), f.z);
}
void vertex() { rp = vec3(UV2, COLOR.r * 0.9 - 0.3); }

void fragment() {
	vec4 d = texture(map_d, UV);
	vec3 nt = texture(map_n, UV).xyz;
	vec3 hm = texture(map_h, UV).rgb;
	vec2 px = UV * (head ? vec2(0.364, 0.68) : vec2(1.0));
	float light = dot(skin, vec3(0.35, 0.5, 0.15));
	vec3 c = skin * mix(vec3(0.88, 0.95, 0.98), vec3(0.95, 0.89, 0.85), smoothstep(0.04, 0.22, light)) * (1.0 + (d.r - 0.5) * 1.25);
	float blot = vnoise(rp * 9.0) - 0.5;
	c *= vec3(1.0 + 0.10 * blot, 1.0 - 0.10 * blot, 1.0 - 0.12 * blot);
	float blood = d.g;
	c = mix(c, c * vec3(1.10, 0.62, 0.58) + vec3(0.012, 0.0, 0.0), clamp(blood * 1.15 * mix(0.45, 1.0, smoothstep(0.05, 0.35, light)), 0.0, 1.0));
	float palm = head ? 0.0 : d.a;
	c = mix(c, mix(vec3(0.62, 0.36, 0.27), skin, 0.45), palm * smoothstep(0.42, 0.10, light) * 0.75);
#ifdef POSTER
	vec3 flat_ink = skin * mix(vec3(1.75, 1.60, 1.40), vec3(1.16, 0.98, 0.80), smoothstep(0.05, 0.50, light)) + 0.004;
	c = flat_ink;
#endif
	// strands on the body, thin and dark, following the limb
	float strand = 0.0;
#ifndef POSTER
	if (!head) {
		vec2 q = px * vec2(520.0, 190.0) + vec2(noise2(px * 60.0) * 7.0, 0.0);
		vec2 id = floor(q); vec2 f = fract(q);
		float r = hash21(id);
		strand = smoothstep(0.20, 0.05, abs(f.x - 0.2 - 0.6 * r)) * step(1.0 - hm.r * body_hair * 1.3, hash21(id + 7.7)) * smoothstep(0.0, 0.25, f.y) * smoothstep(1.0, 0.6, f.y);
		c = mix(c, hair * 0.8, strand * 0.42);
	}
#endif
	// damage
	vec3 h = rp - vec3(0.0, 1.668, 0.045);
	float blotch = vnoise(rp * 60.0);
	float wet = 0.0;
	if (head) {
		float eye = smoothstep(0.036, 0.010, length((h - vec3(0.033, -0.004, 0.088)) * vec3(1.0, 1.3, 0.5)) + 0.010 * (blotch - 0.5));
		float cheek = smoothstep(0.040, 0.008, length((h - vec3(-0.045, -0.030, 0.070)) * vec3(1.0, 1.0, 0.6)) + 0.014 * (blotch - 0.5));
		float jaw = smoothstep(0.034, 0.006, length((h - vec3(0.040, -0.080, 0.070)) * vec3(1.0, 1.0, 0.6)) + 0.014 * (blotch - 0.5));
		float b1 = clamp(eye * bruise * 1.1, 0.0, 0.92);
		c = mix(c, c * vec3(0.55, 0.27, 0.42), b1);
		c = mix(c, c * vec3(1.05, 0.50, 0.50), clamp((cheek + jaw * 0.6) * bruise, 0.0, 0.8));
		float nose = smoothstep(0.024, 0.008, length((h - vec3(0.0, -0.034, 0.112)) * vec3(1.0, 0.8, 0.6)));
		c = mix(c, c * vec3(1.08, 0.60, 0.56), nose * bruise * 0.7);
		// a cut through the brow, and what runs out of it
		float line = abs((h.x - 0.038) * 0.55 + (h.y - 0.026)) + 0.0012 * vnoise(rp * 500.0);
		float gash = smoothstep(0.0030, 0.0010, line) * smoothstep(0.022, 0.027, h.x) * smoothstep(0.056, 0.050, h.x) * step(0.04, h.z);
		float x0 = 0.050 + 0.0035 * sin(h.y * 70.0) + 0.0016 * sin(h.y * 260.0);
		float reach = -0.03 - 0.085 * cut;
		float run = smoothstep(0.0044, 0.0024, abs(h.x - x0)) * step(h.y, 0.020) * smoothstep(reach, reach + 0.02, h.y) * step(0.0, h.z);
		float run2 = smoothstep(0.0024, 0.0010, abs(h.x - x0 + 0.008 + 0.002 * sin(h.y * 120.0))) * step(h.y, 0.016) * smoothstep(reach * 0.6, reach * 0.6 + 0.02, h.y) * step(0.0, h.z);
		float smear = smoothstep(0.55, 0.85, vnoise(rp * vec3(70.0, 34.0, 70.0))) * smoothstep(0.045, 0.01, length((h - vec3(0.046, -0.01, 0.07)) * vec3(1.0, 0.6, 0.6))) * 0.55;
		wet = clamp(gash + run + run2 * 0.8 + smear * smoothstep(0.4, 1.0, cut), 0.0, 1.0) * smoothstep(0.0, 0.25, cut);
		c = mix(c, vec3(0.20, 0.008, 0.006), wet * 0.95);
	} else {
		float ribs = smoothstep(0.15, 0.03, length((rp - vec3(0.12, 1.17, 0.09)) * vec3(1.0, 0.8, 0.9))) + smoothstep(0.12, 0.03, length((rp - vec3(-0.09, 1.30, 0.13)) * vec3(1.0, 0.8, 0.9)));
		c = mix(c, c * vec3(1.10, 0.55, 0.52), clamp(ribs, 0.0, 1.0) * body_red * (0.35 + 0.9 * vnoise(rp * 26.0)));
		float thigh = smoothstep(0.15, 0.03, length((rp - vec3(0.21, 0.60, 0.04)) * vec3(1.0, 0.6, 0.8)));
		float shin = smoothstep(0.10, 0.02, length((rp - vec3(0.20, 0.36, 0.05)) * vec3(1.0, 0.6, 0.8)));
		c = mix(c, c * vec3(1.08, 0.48, 0.50), clamp(thigh + 0.6 * shin, 0.0, 1.0) * leg_red * (0.45 + 0.8 * vnoise(rp * 22.0)));
		float arms = smoothstep(0.30, 0.40, abs(rp.x)) * smoothstep(0.5, 0.75, vnoise(rp * 14.0));
		c = mix(c, c * vec3(1.05, 0.66, 0.62), arms * 0.5 * max(body_red, bruise));
	}
#ifdef POSTER
	// one bruise ink with a hard edge, instead of a soft stain
	c = mix(flat_ink, flat_ink * vec3(0.62, 0.22, 0.30), ink_edge(0.30, 1.0 - c.g / flat_ink.g));
	c = mix(c, BLOOD, ink_edge(0.45, wet));
#endif
	// shaved shadow under the hair
	float cover = 0.0;
	if (head) {
		float len = hair_length(rp);
		float sc = hm.r * (style == 0 ? 0.40 : smoothstep(0.0, 0.006, len) * 0.35 + 0.55) + (style == 6 || style == 5 ? 0.15 * hm.r : 0.0);
		float want = max(max(sc, hm.b * 0.72 * brow), hm.g * clamp(beard * 0.95, 0.0, 0.85));
		vec2 q = px * 1300.0;
		float dots = smoothstep(0.55, 0.25, length(fract(q) - 0.5 + 0.3 * (hash21(floor(q) + 4.0) - 0.5))) * step(hash21(floor(q)), want * 1.15);
		float blur = clamp(max(fwidth(q.x), fwidth(q.y)) * 1.3 - 0.2, 0.0, 1.0);
		cover = clamp(mix(max(dots * 0.75 + want * 0.35, smoothstep(0.8, 1.0, want)), want * 0.85 + 0.15 * smoothstep(0.8, 1.0, want), blur), 0.0, 1.0);
#ifdef POSTER
		// brows are thin: seen from far away they need less to count, or they fade out
		float away = smoothstep(0.002, 0.006, max(length(dFdx(UV)), length(dFdy(UV))));
		float brows = texture(map_h, UV, -1.5).b * brow * step(hm.r + hm.g, 0.3);
		cover = max(ink_edge(0.42, want), ink_edge(mix(0.55, 0.16, away), brows));
		c = mix(c, hair * 0.8 + INK, cover);
#else
		c = mix(c, hair * 0.7 + c * 0.10, cover);
#endif
	}
	ALBEDO = c;
	vec3 tn = nt * 2.0 - 1.0;
	tn.xy *= definition;
	vec2 fine = texture(pores, px * (head ? 26.0 : 40.0)).xy - 0.5;
#ifdef POSTER
	tn.xy *= 1.25;
#else
	tn.xy += fine * 0.20;
#endif
	float dr = 0.0;
#ifndef POSTER   // printed sweat is flat shine; beads would only be specks
	if (sweat > 0.02) {
		vec2 dv = vec2(0.004, 0.0);
		vec2 q = px * 13.0;
		dr = texture(drops, q).r * smoothstep(0.15, 0.9, sweat);
		tn.xy += vec2(texture(drops, q + dv).r - texture(drops, q - dv).r, texture(drops, q - dv.yx).r - texture(drops, q + dv.yx).r) * 1.2 * smoothstep(0.15, 0.9, sweat);
	}
#endif
	tn.z = 1.0;
	NORMAL_MAP = normalize(tn) * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = 1.0;
	float ro = 0.60 + (d.b - 0.5) * 0.55 + palm * 0.08;
	ro = mix(ro, 0.31 + (d.b - 0.5) * 0.35, sweat);
	ROUGHNESS = clamp(mix(ro, 0.8, cover * 0.8) - dr * 0.14 - wet * 0.22, 0.12, 1.0);
	SPECULAR = mix(0.45, 0.15, cover);
	AO = mix(1.0, nt.z, 0.85);
	AO_LIGHT_AFFECT = 0.35;
	SSS_STRENGTH = 0.28 * (1.0 - cover);
#ifdef POSTER
	// eyelids, nostrils and mouth are drawn in, so a face still reads from across the cage
	ALBEDO = mix(ALBEDO, INK, head ? ink_edge(mix(0.40, 0.24, smoothstep(0.002, 0.006, max(length(dFdx(UV)), length(dFdy(UV))))), 1.0 - texture(map_n, UV, -1.5).z) : 0.0);
	SSS_STRENGTH = 0.0;
	AO = 1.0;
	SPECULAR = 0.0;
	ROUGHNESS = mix(0.2, 0.9, cover);
	press = vec3(head ? 0.80 : 0.97, 0.35, smoothstep(0.3, 0.8, sweat) * (1.0 - cover));
#endif
}
