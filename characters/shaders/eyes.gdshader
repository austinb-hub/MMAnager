shader_type spatial;
render_mode ambient_light_disabled, fog_disabled;
#include "res://characters/shaders/painted.gdshaderinc"
// UV is the direction out of the eyeball: (0,0) looks straight ahead.
uniform vec3 iris : source_color = vec3(0.20, 0.11, 0.05);
void fragment() {
	float r = length(UV) / 0.40;
	vec3 white = mix(vec3(0.36, 0.30, 0.265), vec3(0.30, 0.17, 0.145), smoothstep(1.35, 2.2, r));
	vec3 c = mix(iris * 1.5 + 0.01, iris * 0.6, smoothstep(-0.5, 0.6, UV.y / 0.40));
	c = mix(c, iris * 0.15, smoothstep(0.78, 0.98, r));
	c = mix(c, white, smoothstep(0.98, 1.08, r));
	c = mix(vec3(0.006), c, smoothstep(0.40, 0.48, r));
	c *= 1.0 - smoothstep(-0.05, 0.36, UV.y) * 0.75;             // the lid throws a shadow
	ALBEDO = c;
	// a light in the eye that never goes out
	EMISSION = vec3(0.95, 0.90, 0.80) * smoothstep(0.085, 0.060, length(UV - vec2(-0.13, 0.13))) + c * 0.12;
	facing = NORMAL;
	wet = 0.0;
	flush = 0.0;
	ROUGHNESS = 0.25;
	SPECULAR = 0.0;
}
