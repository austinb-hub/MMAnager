shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// UV and UV2.x hold where the point sits on the standing body, so marks stay put as he moves.
uniform vec3 skin : source_color = vec3(0.56, 0.34, 0.23);
uniform vec3 hair : source_color = vec3(0.05, 0.03, 0.02);
uniform float beard : hint_range(0, 1) = 0.0;
uniform float bald : hint_range(0, 1) = 0.0;
uniform float sweat : hint_range(0, 1) = 0.0;
uniform float cut : hint_range(0, 1) = 0.0;
uniform float bruise : hint_range(0, 1) = 0.0;
uniform float body_red : hint_range(0, 1) = 0.0;
uniform float leg_red : hint_range(0, 1) = 0.0;
uniform sampler2D pores : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D drops : repeat_enable, filter_linear_mipmap;
varying vec3 rp;
varying vec3 rn;

float hash(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
float vnoise(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1,0,0)), f.x), mix(hash(i + vec3(0,1,0)), hash(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(hash(i + vec3(0,0,1)), hash(i + vec3(1,0,1)), f.x), mix(hash(i + vec3(0,1,1)), hash(i + vec3(1,1,1)), f.x), f.y), f.z);
}
void vertex() { rp = vec3(UV, UV2.x); rn = NORMAL; }

void fragment() {
	vec3 h = rp - vec3(0.0, 1.668, 0.039);
	float tone = COLOR.r * 2.0;
	float on_face = step(0.045, h.z) * step(h.y, 0.055) * step(-0.12, h.y);
	float brow = COLOR.g * on_face;
	float scalp = COLOR.g * (1.0 - on_face) * (1.0 - bald * 0.86);
	float fuzz = vnoise(rp * 420.0);
	float hm = clamp(max(scalp, max(brow * 0.92, COLOR.b * beard * (0.72 + 0.5 * fuzz))), 0.0, 1.0);
	vec3 c = skin * mix(1.0, tone, 0.85);
	float blot = vnoise(rp * 9.0);
	c *= vec3(1.0 + 0.10 * (blot - 0.5), 1.0 - 0.10 * (blot - 0.5), 1.0 - 0.12 * (blot - 0.5));
	c = mix(c, c * vec3(1.05, 0.70, 0.66), COLOR.a * 0.8);
	// damage
	float eye = smoothstep(0.052, 0.012, length((h - vec3(0.034, 0.004, 0.088)) * vec3(1.0, 1.25, 0.7)));
	float cheek = smoothstep(0.050, 0.012, length((h - vec3(-0.045, -0.020, 0.078)) * vec3(1.0, 1.0, 0.7)));
	c = mix(c, c * vec3(0.80, 0.40, 0.44), clamp(eye * bruise + cheek * bruise * 0.7, 0.0, 0.85));
	float ribs = smoothstep(0.20, 0.04, length((rp - vec3(0.10, 1.20, 0.09)) * vec3(1.0, 0.8, 0.9))) + smoothstep(0.18, 0.04, length((rp - vec3(-0.09, 1.30, 0.10)) * vec3(1.0, 0.8, 0.9)));
	c = mix(c, c * vec3(1.12, 0.58, 0.55), clamp(ribs, 0.0, 1.0) * body_red * (0.55 + 0.6 * vnoise(rp * 26.0)));
	float thigh = smoothstep(0.17, 0.04, length((rp - vec3(0.20, 0.56, 0.03)) * vec3(1.0, 0.6, 1.0)));
	c = mix(c, c * vec3(1.12, 0.55, 0.52), thigh * leg_red);
	float line = abs((h.x - 0.040) * 0.55 - (h.y - 0.034)) + 0.0016 * vnoise(rp * 300.0);
	float gash = smoothstep(0.0042, 0.0016, line) * step(0.018, h.x) * step(h.x, 0.062) * step(0.05, h.z);
	float run = smoothstep(0.0052, 0.0022, abs(h.x - 0.054 - 0.004 * sin(h.y * 80.0))) * step(h.y, 0.036) * smoothstep(-0.030 - 0.07 * cut, 0.0, h.y) * step(0.0, h.z);
	float blood = clamp(gash + run * 0.95, 0.0, 1.0) * smoothstep(0.0, 0.25, cut);
	c = mix(c, vec3(0.24, 0.010, 0.008), blood);
	c = mix(c, hair * (0.6 + 0.9 * fuzz), hm);
	ALBEDO = c;
	// pores and sweat
	vec3 an = abs(rn);
	vec2 uv = an.z > an.x ? (an.z > an.y ? rp.xy : rp.xz) : (an.x > an.y ? rp.zy : rp.xz);
	vec3 pn = texture(pores, uv * 7.0).xyz - 0.5;
	float dr = texture(drops, uv * 2.6).r * smoothstep(0.35, 1.0, sweat);
	float fur = (fuzz - 0.5) * hm;
	NORMAL = normalize(NORMAL + vec3(pn.xy * 0.30 + dr * 0.10 + fur * 0.5, 0.0));
	ROUGHNESS = mix(mix(0.56, 0.30, sweat), 0.86, hm) - dr * 0.12 - blood * 0.15;
	SPECULAR = mix(0.42, 0.10, hm);
	SSS_STRENGTH = 0.22 * (1.0 - hm);
	AO = clamp(0.45 + 0.6 * tone, 0.55, 1.0);
}
