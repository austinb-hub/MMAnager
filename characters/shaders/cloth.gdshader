shader_type spatial;
uniform vec3 color : source_color = vec3(0.5, 0.05, 0.04);
uniform vec3 trim : source_color = vec3(0.86, 0.84, 0.80);
uniform float shorts = 0.0;
uniform float rough = 0.7;
uniform float stripes = 0.0;
uniform sampler2D weave : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 rp;
varying vec3 rn;
void vertex() { rp = vec3(UV, UV2.x); rn = NORMAL; }
void fragment() {
	vec3 c = color;
	float band = smoothstep(1.004, 1.010, rp.y);
	float side = smoothstep(0.036, 0.030, abs(rp.z + 0.004)) * smoothstep(0.118, 0.126, abs(rp.x));
	c = mix(c, trim, max(band, side) * shorts);
	c = mix(c, vec3(0.80), step(0.5, fract(rp.x * 13.0)) * stripes);
	vec3 an = abs(rn);
	vec2 uv = an.z > an.x ? rp.xy : rp.zy;
	vec3 n = texture(weave, uv * 5.0).xyz - 0.5;
	vec3 f = texture(weave, uv * vec2(1.1, 0.35)).xyz - 0.5;
	NORMAL = normalize(NORMAL + vec3(n.xy * 0.05 + f.xy * 0.42, 0.0));
	ALBEDO = c * (0.90 + 0.25 * f.x);
	ROUGHNESS = rough;
	SPECULAR = 0.25;
}
