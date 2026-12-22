shader_type spatial;
#ifdef POSTER
render_mode cull_disabled, ambient_light_disabled, fog_disabled;
#include "res://fight/poster.gdshaderinc"
#else
render_mode cull_disabled;
#endif
// UV = around and up the body in metres. UV2 and COLOR.r = where the point sits on the standing body.
uniform vec3 color : source_color = vec3(0.5, 0.05, 0.04);
uniform vec3 trim : source_color = vec3(0.86, 0.84, 0.80);
uniform int kind = 0; // 0 plain, 1 fight shorts, 2 striped shirt, 3 shoes, 4 referee shirt
uniform int design = 0;
uniform sampler2D badge : filter_linear_mipmap_anisotropic, hint_default_transparent;
uniform float rough = 0.78;
uniform float fold = 1.0;
uniform sampler2D weave : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D folds : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 rp;
void vertex() { rp = vec3(UV2, COLOR.r * 0.9 - 0.3); }
void fragment() {
	vec3 c = color;
	float dark = 1.0;
	float f = fold;
	if (kind == 1) {
		float ax = abs(rp.x);
		float side = smoothstep(0.034, 0.030, abs(rp.z + 0.004)) * smoothstep(0.10, 0.12, ax);
		float t = 0.0;
		if (design == 0) t = side;
		else if (design == 1) t = smoothstep(0.004, 0.0, rp.y - 0.735 - 0.55 * (ax - 0.12) + 0.10 * rp.z) ;
		else if (design == 2) { float k = rp.y * 1.0 + ax * 0.9 - 0.3 * rp.z; t = step(0.5, fract(k * 9.0)) * smoothstep(0.86, 0.80, rp.y); }
		else t = smoothstep(0.012, 0.008, abs(rp.y - 0.716)) + smoothstep(0.005, 0.002, abs(rp.y - 0.742));
		c = mix(c, trim, clamp(t, 0.0, 1.0));
		float hem = smoothstep(0.0012, 0.0004, abs(rp.y - 0.707)) + smoothstep(0.0012, 0.0004, abs(ax - 0.0));
		dark *= 1.0 - 0.35 * clamp(hem, 0.0, 1.0);
		float band = smoothstep(0.996, 0.999, rp.y);
		c = mix(c, color * 0.32, band);
		dark *= 1.0 - 0.5 * smoothstep(0.0022, 0.0006, abs(rp.y - 0.997));
		float rib = 0.5 + 0.5 * sin(rp.y * 2300.0);
		dark *= mix(1.0, 0.82 + 0.18 * rib, band);
		f *= 1.0 - 0.85 * band;
		if (rp.z > 0.0) {
			float lace = smoothstep(0.0028, 0.0018, abs(abs(rp.x) - 0.010 - 0.004 * sin(rp.y * 130.0))) * smoothstep(0.915, 0.925, rp.y) * smoothstep(1.004, 1.0, rp.y);
			c = mix(c, vec3(0.75, 0.73, 0.69), lace);
		}
	} else if (kind == 2) {
		c = mix(c, vec3(0.78), step(0.5, fract(rp.x * 13.0)));
	}
	else if (kind == 3) {
		c = mix(c, vec3(0.62, 0.60, 0.56), COLOR.g);
	}
	else if (kind == 4) {
		// grey piping over the shoulders and down the sides, REFEREE across the back
		float seam = smoothstep(0.0035, 0.0020, abs(rp.z + 0.022)) * step(1.05, rp.y);
		c = mix(c, vec3(0.42, 0.43, 0.46), seam);
		vec2 b = vec2(0.5 - rp.x / 0.30, (1.375 - rp.y) / 0.075);
		if (rp.z < -0.03 && b.x > 0.0 && b.x < 1.0 && b.y > 0.0 && b.y < 1.0) c = mix(c, vec3(0.80), texture(badge, b).r);
		vec2 m = vec2((rp.x - 0.045) / 0.055 , (1.315 - rp.y) / 0.0138);
		if (rp.z > 0.03 && m.x > 0.0 && m.x < 1.0 && m.y > 0.0 && m.y < 1.0) c = mix(c, vec3(0.75), texture(badge, vec2(m.x, m.y)).r);
	}
	vec3 n = texture(weave, UV * 7.0).xyz - 0.5;
	vec4 w = texture(folds, UV * vec2(1.9, 1.25) + vec2(0.0, 0.31));
	vec3 tn = vec3((w.xy - 0.5) * 2.4 * f + n.xy * 0.24, 1.0);
	NORMAL_MAP = normalize(tn) * 0.5 + 0.5;
	ALBEDO = c * dark * mix(1.0, 0.74 + 0.5 * w.b, f) * (0.94 + 0.3 * n.x);
	AO = mix(1.0, 0.5 + 0.7 * w.b, f);
	ROUGHNESS = rough;
	SPECULAR = 0.28;
	RIM = 0.18; RIM_TINT = 0.7;
	if (!FRONT_FACING) ALBEDO *= 0.35;
#ifdef POSTER
	ALBEDO = mix(INK, min(c * vec3(1.9, 1.7, 1.6), vec3(0.9)), (FRONT_FACING ? 1.0 : 0.3));
	NORMAL_MAP = normalize(vec3((w.xy - 0.5) * 2.2 * f, 1.0)) * 0.5 + 0.5;
	AO = 1.0;
	RIM = 0.0;
	SPECULAR = 0.0;
	ROUGHNESS = 0.5;
	press = vec3(0.97, 0.35, 0.0);
#endif
}
