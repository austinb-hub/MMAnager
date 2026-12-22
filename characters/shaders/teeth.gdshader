shader_type spatial;
uniform vec3 color : source_color = vec3(0.7, 0.66, 0.56);
uniform float rough = 0.22;
void fragment() { ALBEDO = color; ROUGHNESS = rough; SPECULAR = 0.6; }
