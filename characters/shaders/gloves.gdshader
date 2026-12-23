shader_type spatial;
render_mode ambient_light_disabled, fog_disabled;
#define LEATHER
#include "res://characters/shaders/painted.gdshaderinc"
// MMA glove: nearly black leather with grain, wrinkles where the hand bends, stitched panels, and a strap in the colour of his shorts.
// UV and UV2.x = place on the closed fist in metres (across, along, off the back), UV2.y = how deep between the pads,
// see tools/characters/gloves.py. Detail smaller than a pixel fades out, so nothing flickers from across the cage.
uniform vec3 color : source_color = vec3(0.022, 0.022, 0.026);
uniform vec3 trim : source_color = vec3(0.55, 0.05, 0.04);

float hash(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float noise(vec3 p) {
	vec3 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
// Pebbled grain: 0 in the valleys between the pebbles, 1 on top
float pebble(vec3 p) {
	p += 0.35 * vec3(noise(p * 0.6), noise(p * 0.6 + 7.0), noise(p * 0.6 + 13.0));
	vec3 i = floor(p), f = fract(p);
	float a = 9.0, b = 9.0;
	for (int x = -1; x <= 1; x++) for (int y = -1; y <= 1; y++) for (int z = -1; z <= 1; z++) {
		vec3 g = vec3(float(x), float(y), float(z)), c = i + g;
		vec3 d = g + 0.15 + 0.7 * vec3(hash(c + 1.7), hash(c + 5.3), hash(c + 9.1)) - f;
		float l = dot(d, d);
		if (l < a) { b = a; a = l; } else if (l < b) b = l;
	}
	return smoothstep(0.0, 0.45, sqrt(b) - sqrt(a));
}
float ridge(vec3 p) { return 1.0 - abs(noise(p) * 2.0 - 1.0); }
float inside(float d) { float w = max(fwidth(d), 0.0002); return smoothstep(w, -w, d); }
float bell(float d, float w) { d /= w; return exp(-d * d); }

// The panel on the back of the hand: x is the distance to its edge, y runs along the edge.
vec2 panel(vec3 p) {
	float side = abs(p.x - 0.001) - mix(0.029, 0.040, smoothstep(0.0, 0.10, p.y));
	float ends = abs(p.y - 0.060) - 0.046;
	return side > ends ? vec2(side, p.y) : vec2(ends, p.x);
}
const float STRAP = 0.0165;      // half its width; its middle lies at y -0.040

// How far the leather stands up, in metres
float relief(vec3 p, float fine, float mid) {
	float back = smoothstep(0.002, 0.010, p.z);
	float palm = smoothstep(-0.004, -0.014, p.z) * smoothstep(0.112, 0.100, p.y);
	float strap = smoothstep(0.001, -0.001, abs(p.y + 0.040) - STRAP);
	float h = fine > 0.0 && strap < 1.0 ? 0.00011 * pebble(p * 640.0) * fine * (1.0 - strap) : 0.0;
	h += 0.00007 * sin(p.y * 2600.0) * fine * fine * strap;      // ribbed webbing
	// folds: across the wrist, over the bend of the palm, round the thumb and behind the knuckles
	float bent = bell(p.y - 0.004, 0.013) + 0.9 * palm * bell(p.y - 0.062, 0.030) + 0.7 * smoothstep(0.030, 0.045, p.x) + 0.5 * (1.0 - back) * smoothstep(0.02, 0.06, p.y);
	h -= 0.00075 * pow(ridge(vec3(p.x * 34.0, p.y * 150.0 + p.x * 40.0, p.z * 34.0)), 3.0) * clamp(bent, 0.0, 1.2) * mid * (1.0 - strap);
	// the seam of the panel lies in a groove
	h -= 0.0009 * bell(panel(p).x, 0.0011) * back * mid;
	h -= 0.0007 * bell(p.y - 0.1085, 0.0012) * back * mid;
	h -= 0.0006 * bell(abs(p.y + 0.040) - STRAP + 0.0026, 0.0007) * mid;
	return h;
}

void fragment() {
	vec3 p = vec3(UV, UV2.x);
	vec3 px = dFdx(p), py = dFdy(p);
	float size = max(length(px), length(py));
	float fine = smoothstep(0.00075, 0.00030, size), mid = smoothstep(0.0024, 0.0009, size);
	float h = relief(p, fine, mid);
	vec3 n = normalize(NORMAL);
	vec3 a = cross(dFdy(VERTEX), n), b = cross(n, dFdx(VERTEX));
	float det = dot(dFdx(VERTEX), a);
	facing = normalize(abs(det) * n - sign(det) * ((relief(p + px, fine, mid) - h) * a + (relief(p + py, fine, mid) - h) * b));

	float back = smoothstep(0.004, 0.010, p.z);
	float strap = inside(abs(p.y + 0.040) - STRAP);
	float deep = smoothstep(0.08, 0.70, UV2.y) * (1.0 - strap);
	vec3 c = color * 1.1 + vec3(0.010, 0.009, 0.011);
	c *= 0.80 + 0.40 * noise(p * 55.0);
	c = mix(c, c * 1.9 + 0.006, smoothstep(0.55, 0.95, ridge(p * 38.0 + 4.0)) * smoothstep(0.100, 0.122, p.y) * 0.5);      // knuckles rub pale
	c = mix(c, trim * 1.05 + 0.008, strap);
	// stitches: beside the seams of the panel, and along the strap
	vec2 e = panel(p);
	float row = bell(e.x + 0.0030, 0.00042) * back * smoothstep(0.35, 0.5, abs(fract(e.y / 0.0036) - 0.5) + 0.12);
	float hem = bell(abs(p.y + 0.040) - STRAP + 0.0026, 0.00040) * smoothstep(0.35, 0.5, abs(fract((p.x + p.z) / 0.0036) - 0.5) + 0.12);
	c = mix(c, vec3(0.26, 0.25, 0.24), row * mid * 0.85);
	c = mix(c, trim * 0.35 + 0.10, hem * mid * 0.8);
	// the maker's mark, printed on the panel
	vec2 m = p.xy - vec2(0.001, 0.052);
	float mark = max(abs(m.x + m.y * 0.35) - 0.0135, abs(m.y) - 0.0062);
	mark = max(mark, 0.0024 - abs(m.x + m.y * 0.35 - 0.0035));
	mark = inside(mark) * back;
	c = mix(c, vec3(0.50, 0.48, 0.45) * (0.85 + 0.15 * noise(p * 700.0)), mark);
	ALBEDO = c * mix(1.0, 0.25, deep);
	// once the grain is too small to see it still scatters the light
	shine = vec2(1.0, mix(0.22, 0.85, fine)) * mix(mix(1.0, 0.30, strap), 0.25, mark) * mix(1.0, 0.15, deep) * (0.75 + 0.5 * noise(p * 90.0));
	wet = 0.0;
	flush = 0.15;
	ROUGHNESS = 0.75;
	SPECULAR = 0.0;
}
