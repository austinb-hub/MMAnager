// Length of the hair, in metres, at a point of the resting head. Shared by the skin (shaved shadow) and the hair shells.
uniform int style = 1; // 0 shaved, 1 buzz, 2 crop with fade, 3 tight curls, 4 mohawk, 5 swept back, 6 tied back
uniform float beard_len : hint_range(0, 0.03) = 0.004;

float hair_length(vec3 p) {
	float side = smoothstep(1.700, 1.742, p.y - 0.10 * max(0.0, 0.03 - p.z) * 0.0);
	float top = smoothstep(1.728, 1.760, p.y);
	if (style == 0) return 0.0004;
	if (style == 1) return 0.0040;
	if (style == 2) return mix(0.0012, 0.0045, side) + 0.020 * top + 0.008 * top * smoothstep(0.02, 0.10, p.z);
	if (style == 3) return mix(0.0014, 0.0080, side) + 0.024 * top;
	if (style == 4) return 0.0010 + 0.034 * smoothstep(0.034, 0.022, abs(p.x)) * smoothstep(1.655, 1.72, p.y);
	if (style == 5) return mix(0.0075, 0.014, side) + 0.012 * top;
	return mix(0.0060, 0.0150, smoothstep(1.62, 1.75, p.y));
}
float hash21(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float noise2(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1, 0)), f.x), mix(hash21(i + vec2(0, 1)), hash21(i + vec2(1, 1)), f.x), f.y);
}
