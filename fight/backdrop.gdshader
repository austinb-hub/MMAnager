shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;
// The wall behind the stands: one ink, with a single halftone fade rising out of the crowd.
uniform vec3 ground : source_color;
uniform vec3 ink : source_color;
uniform float strength = 1.0;

void fragment() {
	vec2 at = vec2(UV.x * 138.2, 27.0 - UV.y * 60.0);   // metres round the wall, and up
	vec2 q = mat2(vec2(0.788, 0.616), vec2(-0.616, 0.788)) * at / 0.125 * PI;
	float p = (cos(q.x * 2.0) + cos(q.y * 2.0)) * 0.25 + 0.5;
	float dark = mix(0.40, 0.03, smoothstep(3.5, 10.5, at.y)) * strength;
	float soft = clamp(fwidth(p), 0.03, 0.5);
	ALBEDO = mix(ground, ink, smoothstep(1.0 - dark - soft, 1.0 - dark + soft, p) * step(0.001, strength));
}
