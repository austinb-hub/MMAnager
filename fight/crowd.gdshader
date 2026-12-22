shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
// Cut-paper people. See crowd.gd for what UV and UV2 hold.
uniform float excite = 0.15;
uniform vec3 paper : source_color = vec3(1.0);
varying flat vec3 ink;

float hash(float n) { return fract(sin(n) * 43758.5453); }
vec3 linear(vec3 c) { return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045))); }

void vertex() {
	float kind = UV.x;
	float p = INSTANCE_CUSTOM.a * 40.0;
	ink = kind > 1.5 ? paper : linear(kind > 0.5 ? COLOR.rgb : INSTANCE_CUSTOM.rgb);
	// Everybody has their own breaking point, so arms go up in a wave and not all at once.
	float nerve = 0.12 + 0.80 * COLOR.a;
	float up = smoothstep(nerve, nerve + 0.14, excite);
	float tick = floor(TIME * 14.0);
	float flash = step(1.0 - 0.004 - 0.05 * excite * excite, hash(p + tick * 1.37));
	vec2 at = VERTEX.xy + UV2 * (kind > 2.5 ? flash : up);
	at.x += sin(TIME * 1.3 + p) * 0.012 * max(at.y, 0.0);
	at.y += abs(sin(TIME * (2.0 + 3.0 * hash(p)) + p)) * (0.015 + 0.20 * up * excite);
	// Stand each card up facing the camera. Later layers sit a hair nearer.
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 to = CAMERA_POSITION_WORLD - o;
	to = normalize(vec3(to.x, 0.0, to.z));
	vec3 side = vec3(to.z, 0.0, -to.x);
	float sx = MODEL_MATRIX[0].x;
	vec3 w = side * at.x * sx + vec3(0.0, at.y * abs(sx), 0.0) + to * kind * 0.006;
	VERTEX = w / vec3(sx, abs(sx), abs(sx));
}

void fragment() {
	ALBEDO = ink;
}
