shader_type spatial;
render_mode ambient_light_disabled, fog_disabled;
#include "res://characters/shaders/painted.gdshaderinc"
// An eye the way those in GTA VI look: grey in the shade of its lid, a dark ring round the iris, and one small round light.
// UV is the direction out of the eyeball: (0,0) looks straight ahead.
uniform vec3 iris : source_color = vec3(0.20, 0.11, 0.05);
uniform vec3 look = vec3(0.0, 0.0, 1.0);       // where the eye points, in the frame of the head (Gaze)
uniform float shut = 0.0;                      // how far the lid is down
const float SIZE = 0.365;                      // of the iris, as a part of the eyeball
varying vec3 rp;
void vertex() { rp = on_fighter(vec3(UV2, 0.148)); }

void fragment() {
	// where this point is under the lids: they stay when the eye turns
	vec3 d = vec3(UV, sqrt(max(1.0 - dot(UV, UV), 0.0)));
	vec3 turn = vec3(-look.y, look.x, 0.0);
	d = d * look.z + cross(turn, d) + turn * dot(turn, d) / (1.0 + look.z);
	vec3 lid = lids(rp + vec3(d.xy - UV, 0.0) * 0.0167);
	float open_ = (lid.x + lid.y) * 0.5;
	lid.x -= shut * 2.2 * open_;
	float corner = smoothstep(0.35, 1.0, abs(lid.z));

	vec3 white = mix(vec3(0.30, 0.245, 0.205), vec3(0.21, 0.115, 0.095), corner);
	white = mix(white, vec3(0.30, 0.11, 0.09), smoothstep(-0.74, -0.86, lid.z));      // the pink corner by the nose

	vec2 q = UV + vec2(0.0, 0.05);      // a little low, or the lid cuts the pupil
	float r = length(q) / SIZE, a = atan(q.y, q.x);
	float ray = 0.5 + 0.22 * sin(a * 17.0 + 1.3 * sin(a * 5.0)) + 0.18 * sin(a * 29.0 + 2.0 * sin(a * 3.0));
	vec3 own = mix(vec3(dot(iris, vec3(0.3, 0.55, 0.15))), iris, 0.72);      // real eyes are greyer than one thinks
	vec3 c = own * mix(0.50, 0.92, ray * smoothstep(1.0, 0.5, r));
	c *= mix(1.75, 0.70, smoothstep(-0.75, 0.55, q.y / SIZE));      // light falls through it onto its lower half
	c = mix(c, c * vec3(1.35, 1.10, 0.85), smoothstep(0.66, 0.46, r));
	c *= mix(1.0, 0.16, smoothstep(0.70, 0.98, r));
	c = mix(vec3(0.005), c, smoothstep(0.36, 0.46, r));
	c = mix(c, white, smoothstep(0.94, 1.10, r));

	c *= mix(0.14, 1.0, smoothstep(-0.0002, 0.0046, lid.x));       // the shadow of the lid and its lashes
	c *= mix(0.70, 1.0, smoothstep(0.0, 0.0014, lid.y)) * (1.0 - 0.35 * corner);
	ALBEDO = c;

	// the light in the eye stays where the lamp is when the eye turns
	vec3 n = normalize(NORMAL);
	float glint = smoothstep(0.052, 0.036, length(n.xy - vec2(-0.105, 0.010)));
	float window = smoothstep(0.16, 0.04, length((n.xy - vec2(0.09, -0.17)) * vec2(0.8, 1.3)));
	EMISSION = (vec3(0.95, 0.92, 0.86) * glint + vec3(0.030, 0.030, 0.034) * window) * smoothstep(0.0, 0.0012, lid.x) + c * 0.10;
	facing = normalize(normalize(NORMAL) * 0.4 + VIEW);      // or the coloured edge light makes the whites glow
	wet = 0.0;
	flush = 0.0;
	ROUGHNESS = 0.25;
	SPECULAR = 0.0;
}
