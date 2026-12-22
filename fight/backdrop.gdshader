shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;
// The wall behind the stands: one ink, darker in flat steps toward the crowd.
uniform vec3 ground : source_color;
uniform vec3 ink : source_color;
uniform float strength = 1.0;

void fragment() {
	float up = 27.0 - UV.y * 60.0;   // metres
	float w = max(fwidth(up), 0.001);
	float steps = smoothstep(9.0 + w, 9.0 - w, up) + smoothstep(6.5 + w, 6.5 - w, up) + smoothstep(4.5 + w, 4.5 - w, up);
	ALBEDO = mix(ground, ink, steps * 0.055 * strength);
}
