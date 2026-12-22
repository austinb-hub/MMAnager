shader_type spatial;
uniform vec3 color : source_color = vec3(0.03, 0.03, 0.036);
void fragment() {
	ALBEDO = mix(color, vec3(0.80, 0.78, 0.73), step(0.5, COLOR.a));
	ROUGHNESS = mix(0.40, 0.85, step(0.5, COLOR.a));
	SPECULAR = 0.5;
}
