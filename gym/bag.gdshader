shader_type spatial;
// Leather bag. Gloves push dents into it; the leather keeps the shape for a moment and creases around it.
const int DENTS = 8;
uniform vec3 color : source_color = vec3(0.5);
uniform vec3 band_color : source_color = vec3(0.02);
uniform vec3 stripe_color : source_color = vec3(1.0, 0.6, 0.1);
uniform float rough = 0.42;
uniform float half_height = 0.5;
uniform float band_y = 0.4;             // middle of the two bands, up and down from the centre
uniform float stripe = 0.0;             // half height of the centre stripe, 0 for none
uniform vec3 bend = vec3(0.0);          // how far the belly lags behind the ends
uniform vec4 dent_at[DENTS];            // xyz on the surface, w radius
uniform vec4 dent_push[DENTS];          // xyz inward direction, w depth in metres
uniform float dent_crease[DENTS];       // 0..1

varying vec3 rest;
varying vec3 rest_n;
varying float sunk;

float hash(vec2 p) {
	// Whole numbers, so neighbouring cells always agree and no seams show.
	uvec2 q = uvec2(ivec2(p)) * uvec2(1597334673u, 3812015801u);
	return float((q.x ^ q.y) * 1597334673u) / 4294967295.0;
}
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);   // smooth enough to light without showing the grid
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float dent_shape(int i, vec3 p) {
	float q = length(p - dent_at[i].xyz) / dent_at[i].w;
	float lip = (q - 1.75) / 0.55;
	return exp(-q * q) - 0.14 * exp(-lip * lip);
}

// Folds pulled towards the dent, strongest left and right like a pinched cushion.
float creases(int i, vec3 p, vec3 side) {
	vec3 e = p - dent_at[i].xyz;
	float q = length(e) / dent_at[i].w;
	if (q > 3.2) return 0.0;
	float a = atan(e.y, dot(e, side));
	float s = float(i) * 7.3;
	a += (noise(e.xy * 22.0 + e.z * 17.0 + s) - 0.5) * 0.3;
	float rays = pow(0.5 + 0.5 * cos(a * 9.0 + s + 0.9 * sin(a * 2.0 + s)), 4.0);
	float reach = smoothstep(0.25, 0.8, q) * (1.0 - smoothstep(1.1, 2.4 + 0.8 * abs(cos(a)), q));
	return rays * reach * (0.4 + 0.6 * abs(cos(a)));
}

// Surface height in metres, for lighting only.
float height(vec3 p, vec3 n, vec3 side) {
	float h = 0.0;
	for (int i = 0; i < DENTS; i++) {
		if (dent_push[i].w > 0.0004) h -= dent_push[i].w * dent_shape(i, p) * max(0.0, -dot(dent_push[i].xyz, n));
		if (dent_crease[i] > 0.01) h -= 0.0036 * dent_crease[i] * creases(i, p, side);
	}
	float around = atan(p.z, p.x) * 0.17;
	// Filling has settled: soft sag folds, more of them low down.
	float fold = noise(vec2(around * 7.0, p.y * 34.0 + 2.0 * noise(vec2(around * 9.0, p.y * 5.0))));
	h += 0.0016 * pow(fold, 3.0) * mix(1.0, 0.35, smoothstep(-half_height, half_height, p.y));
	h += 0.0030 * noise(vec2(around * 14.0, p.y * 9.0));
	return h;
}

void vertex() {
	rest = VERTEX;
	rest_n = NORMAL;
	vec3 push = vec3(0.0);
	float deepest = 0.0;
	for (int i = 0; i < DENTS; i++) {
		if (dent_push[i].w <= 0.0004) continue;
		// Only the side that was hit moves.
		float facing = smoothstep(-0.1, 0.5, -dot(dent_push[i].xyz, NORMAL));
		push += dent_push[i].xyz * dent_push[i].w * dent_shape(i, VERTEX) * facing;
		deepest = max(deepest, dent_push[i].w);
	}
	// Dents on top of each other do not add up forever.
	float l = length(push);
	if (l > deepest && l > 0.0) push *= deepest / l;
	float y = VERTEX.y / half_height;
	sunk = length(push);
	VERTEX += push + bend * (1.0 - y * y);
}

void fragment() {
	vec3 n = normalize(rest_n);
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), n) + vec3(1e-5, 0.0, 0.0));
	vec3 up = cross(n, side);
	const float STEP_M = 0.003;
	float h = height(rest, n, side);
	float hs = height(rest + side * STEP_M, n, side);
	float hu = height(rest + up * STEP_M, n, side);
	vec3 bumped = normalize(n - side * (hs - h) / STEP_M - up * (hu - h) / STEP_M);
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(bumped, 0.0)).xyz);
	float edge = abs(abs(rest.y) - band_y);
	float band = 1.0 - smoothstep(0.024, 0.026, edge);
	float mark = stripe > 0.0 ? 1.0 - smoothstep(stripe - 0.001, stripe + 0.001, abs(rest.y)) : 0.0;
	vec3 c = mix(mix(color, stripe_color, mark), band_color, band);
	float worn = noise(vec2(atan(rest.z, rest.x) * 3.0, rest.y * 7.0));
	ALBEDO = c * mix(0.86, 1.06, worn);
	ROUGHNESS = mix(rough, 0.62, band) + (worn - 0.5) * 0.12;
	// Deep in a dent the fist and the leather block the light.
	float dark = smoothstep(0.015, 0.06, sunk);
	SPECULAR = 0.5 * (1.0 - dark);
	AO = 1.0 - 0.7 * dark;
	AO_LIGHT_AFFECT = 1.0;
}
