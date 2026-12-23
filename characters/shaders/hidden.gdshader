shader_type spatial;
render_mode unshaded, shadows_disabled;
// For parts of the models that are not drawn: the hair they were exported with. See mane.gdshader.
void vertex() { VERTEX = vec3(0.0); }
void fragment() { discard; }
