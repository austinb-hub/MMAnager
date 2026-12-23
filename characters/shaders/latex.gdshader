shader_type spatial;
render_mode ambient_light_disabled, fog_disabled;
#define LEATHER
#include "res://characters/shaders/painted.gdshaderinc"
// The referee's thin black gloves: stretched over the knuckles, folded where the hand bends.
// CUSTOM0 = distance to the nearest finger joint, side of the finger, crease, and place along the forearm (1 = wrist), see tools/characters/arms.py.
varying vec3 rp;
varying vec4 at;

float hash(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float noise(vec3 p) {
	vec3 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
float ridge(vec3 p) { float d = noise(p) * 2.0 - 1.0; return exp(-d * d * 14.0); }      // round, so no fold has a sharp edge
// How far the folds stand up, in metres: across the joints of the fingers and round the wrist.
float folds(vec3 p, vec4 a) {
	float joint = exp(-a.x * a.x / 0.00012), wrist = smoothstep(1.22, 1.05, a.w);
	return -0.0004 * joint * pow(ridge(vec3(p.xy * 40.0, a.x * 150.0)), 2.0) - 0.0011 * wrist * pow(ridge(vec3(p.xz * 26.0, a.w * 26.0)), 2.0) - 0.0005 * pow(ridge(p * vec3(40.0, 28.0, 40.0)), 2.0);
}
void vertex() {
	rp = vec3(UV2, COLOR.r * 0.9 - 0.3);
	at = CUSTOM0;
}
void fragment() {
	float close = smoothstep(0.0024, 0.0008, length(fwidth(VERTEX)));
	vec3 n = normalize(NORMAL);
	float h = folds(rp, at);
	vec3 a = cross(dFdy(VERTEX), n), b = cross(n, dFdx(VERTEX));
	float det = dot(dFdx(VERTEX), a);
	vec3 bent = abs(det) * n - sign(det) * close * ((folds(rp + dFdx(rp), at + dFdx(at)) - h) * a + (folds(rp + dFdy(rp), at + dFdy(at)) - h) * b);
	facing = normalize(bent);
	float edge = smoothstep(0.925, 0.905, at.w);
	ALBEDO = vec3(0.013, 0.014, 0.018) * (1.0 + 0.5 * edge) * mix(1.0, 0.4, at.z);
	shine = vec2(0.45, 0.42) * mix(1.0, 0.3, at.z) * mix(1.0, 0.5, edge);
	wet = 0.0;
	flush = 0.15;
	ROUGHNESS = 0.75;
	SPECULAR = 0.0;
}
