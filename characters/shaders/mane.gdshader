shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, fog_disabled;
#define HAIR
#include "res://characters/shaders/painted.gdshaderinc"
// Hair and beard: the head drawn a second time, pushed out by the maps of his haircut (tools/characters/cuts.py).
uniform sampler2D scalp_d : hint_default_transparent, filter_linear, repeat_disable;      // rgb out of the skin, a distance inside the hairline
uniform sampler2D scalp_n : hint_default_transparent, filter_linear_mipmap_anisotropic, repeat_disable;      // normal xy, height of the lock, density
uniform sampler2D beard_d : hint_default_transparent, filter_linear, repeat_disable;
uniform sampler2D beard_n : hint_default_transparent, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 hair : source_color = vec3(0.05, 0.03, 0.02);
uniform vec3 beard_hair : source_color = vec3(0.05, 0.03, 0.02);
uniform vec3 skin : source_color = vec3(0.5, 0.3, 0.2);
uniform float recede = 0.0;       // metres the front hairline sits higher
varying vec3 rp;
varying vec3 away;

void vertex() {
	rp = on_fighter(vec3(UV2, COLOR.r * 0.9 - 0.3));
	vec4 s = textureLod(scalp_d, UV, 0.0);
	float off = receded(rp, recede);
	vec3 d = s.xyz * (off > 0.0 ? smoothstep(0.0, 0.010, s.w - off) : 1.0) + textureLod(beard_d, UV, 0.0).xyz;
	knob = smoothstep(0.024, 0.034, length(s.xyz));
	away = TANGENT * d.x + BINORMAL * d.y + NORMAL * (d.z + 0.0003);
	VERTEX += away;
}

void fragment() {
	float s = texture(scalp_d, UV).w - receded(rp, recede), b = texture(beard_d, UV).w;
	if (max(s, b) < 0.0004) discard;
	bool chin = b > s;
	vec4 m = chin ? texture(beard_n, UV) : texture(scalp_n, UV);
	vec2 xy = m.xy * 2.0 - 1.0;
	facing = normalize(normalize(TANGENT) * xy.x + normalize(BINORMAL) * xy.y + normalize(NORMAL) * sqrt(max(1.0 - dot(xy, xy), 0.02)));
	if (knob > 0.0) facing = normalize(mix(facing, normalize(normalize(mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX) * away) + VIEW), knob));      // a ball on a stalk: the map cannot describe it and the mesh is coarse there, so one calm tone
	vec3 c = (chin ? beard_hair : hair) * 1.8 + 0.010;
	c /= 1.0 + 0.9 * smoothstep(0.25, 1.1, dot(c, vec3(0.33)));
	// a little darker between the locks, less so in light hair or it looks spotted
	c *= mix(mix(0.72, 0.87, smoothstep(0.10, 0.40, dot(c, vec3(0.33)))), 1.12, m.b);
	vec3 bare = skin_ink(mix(vec3(dot(skin, vec3(0.35, 0.5, 0.15))), skin, 0.80));
	ALBEDO = mix(mix(bare, c, 0.92 * m.a), c, smoothstep(0.0, 0.0050, max(s, b)) * smoothstep(0.0, 0.62, m.a));
	wet = 0.0;
	flush = 0.3;
	ROUGHNESS = 0.9;
	SPECULAR = 0.0;
}
