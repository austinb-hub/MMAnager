shader_type spatial;
uniform vec3 iris : source_color = vec3(0.16, 0.10, 0.06);
varying vec3 rp;
void vertex() { rp = vec3(UV, UV2.x); }
void fragment() {
	vec2 d = vec2(abs(rp.x) - 0.033, rp.y - 1.6798);
	float r = length(d);
	vec3 c = mix(vec3(0.70, 0.66, 0.63), iris, smoothstep(0.0082, 0.0072, r));
	ALBEDO = mix(c, vec3(0.01), smoothstep(0.0040, 0.0033, r));
	ROUGHNESS = 0.12;
}
