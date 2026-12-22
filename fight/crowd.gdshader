shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
uniform float excite = 0.2;
uniform float glow = 0.05;
varying vec3 tint;
void vertex() {
	tint = INSTANCE_CUSTOM.rgb;
	float p = INSTANCE_CUSTOM.a * 40.0;
	VERTEX.y += abs(sin(TIME * (2.0 + 3.0 * fract(p * 1.7)) + p)) * (0.03 + 0.28 * excite * step(0.35, fract(p * 3.1)));
	VERTEX.x += sin(TIME * 1.3 + p) * 0.03;
}
void fragment() {
	ALBEDO = tint;
	EMISSION = tint * glow;
	ROUGHNESS = 1.0;
}
