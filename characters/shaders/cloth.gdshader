shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, fog_disabled;
#include "res://characters/shaders/painted.gdshaderinc"

// T-shirts (kinds 0, 2 and 4): COLOR.g = how near the neckline is, COLOR.b = how near a hem is, 1 there and 0 four centimetres on (tools/characters/shirts.py).
// UV = around and up the body in metres. UV2 and COLOR.r = where the point sits on the standing body.
uniform vec3 color : source_color = vec3(0.5, 0.05, 0.04);
uniform vec3 trim : source_color = vec3(0.86, 0.84, 0.80);
uniform int kind = 0; // 0 plain, 1 fight shorts, 2 striped shirt, 3 shoes, 4 referee shirt
uniform int design = 0;
uniform sampler2D badge : filter_linear_mipmap_anisotropic, hint_default_transparent;
uniform float fold = 1.0;
uniform bool tee = false;
uniform sampler2D folds : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 rp;
// One side of an edge, as sharp as the pixels allow. d in metres, inside is negative.
float line(float d) { float w = max(fwidth(d), 0.0002) * 0.75; return smoothstep(w, -w, d); }
float thread(float d, float w) { d /= w; return exp(-d * d); }
void vertex() { rp = vec3(UV2, COLOR.r * 0.9 - 0.3); }
void fragment() {
	vec3 c = color;
	float dark = 1.0;
	float f = fold;
	vec2 bump = vec2(0.0);        // xy: how the gathers and seams tilt the cloth
	if (kind == 1) {      // COLOR.g = the inside of the hem
		float ax = abs(rp.x), px = length(fwidth(rp)), near = smoothstep(0.0030, 0.0010, px);
		float t = 0.0;
		float side = line(abs(rp.z + 0.004) - 0.032) * smoothstep(0.10, 0.12, ax);
		if (design == 0) t = side;
		else if (design == 1) t = line(rp.y - 0.735 - 0.55 * (ax - 0.12) + 0.10 * rp.z);
		else if (design == 2) {
			float k = (rp.y + ax * 0.9 - 0.3 * rp.z) * 9.0;
			t = smoothstep(-1.0, 1.0, (0.25 - abs(fract(k) - 0.5)) / max(fwidth(k), 0.002)) * line(rp.y - 0.835);
		} else t = line(abs(rp.y - 0.722) - 0.0065) + line(abs(rp.y - 0.745) - 0.0025);
		c = mix(c, trim, clamp(t, 0.0, 1.0));
		// waistband: gathered elastic between two double rows of stitches, and the cloth it gathers
		float round_ = atan(rp.x, rp.z);
		float wave = round_ * 34.0 + 2.6 * sin(round_ * 7.0) + 1.9 * sin(round_ * 3.0 + 1.0) + 0.8 * sin(rp.y * 90.0);
		float band = line(0.9975 - rp.y);
		float gather = mix(smoothstep(0.925, 0.990, rp.y), 1.0, band) * smoothstep(0.0040, 0.0016, px);
		bump.x = cos(wave) * gather * mix(0.34, 0.42, band);
		dark *= 1.0 - 0.22 * gather * smoothstep(0.2, -1.0, sin(wave));
		c = mix(c, color * 0.45 + 0.004, band);
		// seams: under the band, up both sides, round the hem. Each lies in a groove
		float hem = 0.7085 + 0.018 * smoothstep(0.13, 0.20, ax);
		dark *= 1.0 - 0.45 * near * (thread(rp.y - 0.9975, 0.0011) + 0.6 * thread(rp.y - hem, 0.0011) + 0.6 * thread(rp.z + 0.004, 0.0010) * smoothstep(0.10, 0.12, ax) * (1.0 - band));
		float run = step(0.35, fract((round_ * 0.17 + rp.x * 0.3) / 0.0042));
		float rows = thread(rp.y - 1.0005, 0.0005) + thread(rp.y - 0.9945, 0.0005) + thread(rp.y - hem - 0.0030, 0.0005) + thread(rp.y - hem - 0.0060, 0.0005);
		c = mix(c, mix(trim, c, 0.45), rows * run * near * 0.7);
		// the cords that tie them
		if (rp.z > 0.0) {
			float hang = clamp((0.992 - rp.y) / 0.062, 0.0, 1.0);
			float mid = 0.0045 + 0.0125 * hang * hang + step(0.0, rp.x) * 0.004 * hang;
			float cord = (ax - mid) / 0.0026, on = line(abs(cord) * 0.0026 - 0.0026) * line(rp.y - 0.992) * line(0.930 + step(0.0, rp.x) * 0.010 - rp.y);
			c = mix(c, vec3(0.70, 0.68, 0.64) * (0.72 + 0.28 * sqrt(max(0.0, 1.0 - cord * cord))), on);
			dark *= 1.0 - 0.45 * (1.0 - on) * smoothstep(0.0036, 0.0, abs(ax - mid - 0.0030)) * step(0.932, rp.y) * step(rp.y, 0.990);
			bump.x = mix(bump.x, cord * sign(rp.x) * 0.5, on);
		}
		f = 0.22 * (1.0 - band);
		dark *= 1.0 - 0.6 * COLOR.g;
	} else if (kind == 2) {
		c = mix(c, vec3(0.78), step(0.5, fract(rp.x * 13.0)));
	}
	else if (kind == 3) {
		c = mix(c, vec3(0.62, 0.60, 0.56), COLOR.g);
	}
	else if (kind == 4) {
		// grey piping over the shoulders and down the sides, REFEREE across the back
		float seam = smoothstep(0.0027, 0.0017, abs(rp.z + 0.022)) * step(1.05, rp.y);
		c = mix(c, vec3(0.42, 0.43, 0.46), seam);
		vec2 b = vec2(0.5 - rp.x / 0.30, (1.375 - rp.y) / 0.075);
		if (rp.z < -0.03 && b.x > 0.0 && b.x < 1.0 && b.y > 0.0 && b.y < 1.0) c = mix(c, vec3(0.80), texture(badge, b).r);
		vec2 m = vec2((rp.x - 0.045) / 0.055 , (1.315 - rp.y) / 0.0138);
		if (rp.z > 0.03 && m.x > 0.0 && m.x < 1.0 && m.y > 0.0 && m.y < 1.0) c = mix(c, vec3(0.75), texture(badge, vec2(m.x, m.y)).r);
	}
	if (tee) {      // the folds are in the cloth itself. A ribbed collar, and seams
		f = 0.0;
		float px = length(fwidth(rp)), near = smoothstep(0.0030, 0.0010, px);
		vec3 at = on_fighter(rp);
		float neck = (1.0 - COLOR.g) * 0.04, hem = (1.0 - COLOR.b) * 0.04;
		float band = line(neck - 0.019) * step(0.001, COLOR.g), round_ = atan(at.x, at.z - 0.018);
		float rib = round_ * 150.0;
		bump.x += cos(rib) * 0.22 * band * smoothstep(0.0012, 0.0005, px);
		dark *= 1.0 - band * (0.06 + 0.10 * smoothstep(0.3, -1.0, sin(rib)) * smoothstep(0.0012, 0.0005, px));
		float seam = thread(neck - 0.019, 0.0011) * step(0.001, COLOR.g);
		float sleeve = abs(at.x) - mix(0.158, 0.183, smoothstep(1.30, 1.46, at.y));
		seam += 0.7 * thread(sleeve, 0.0012) * step(1.27, at.y);
		seam += (0.55 * thread(hem - 0.0175, 0.0008) + 0.55 * thread(hem - 0.0215, 0.0008)) * step(0.001, COLOR.b);
		dark *= 1.0 - 0.38 * near * min(seam, 1.0);
	}
	vec4 w = texture(folds, UV * vec2(1.9, 1.25) + vec2(0.0, 0.31));
	vec2 soft = ((w.xy - 0.5) * 2.4 * f) * 0.42;
	soft += bump;
	facing = normalize(normalize(TANGENT) * soft.x + normalize(BINORMAL) * soft.y + normalize(NORMAL));
	if (!FRONT_FACING) facing = VIEW;      // the inside gets no coloured edge light
	ALBEDO = c * dark * vec3(1.75, 1.65, 1.6) + 0.004;
	ALBEDO /= 1.0 + 0.75 * smoothstep(0.30, 0.95, max(ALBEDO.r, max(ALBEDO.g, ALBEDO.b)));      // bright cloth leaves room for the light
	if (!FRONT_FACING) ALBEDO *= 0.16;
	wet = 0.0;
	flush = 0.25;
	ROUGHNESS = 0.55;
	SPECULAR = 0.0;
}
