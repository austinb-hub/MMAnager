shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, fog_disabled, shadows_disabled;
// The one picture a knockdown freezes on: three inks, only the fighters and the cage left,
// and a burst torn open where the shot landed. The outline pass still draws its lines on top.
uniform sampler2D screen : hint_screen_texture, filter_nearest, repeat_disable;
uniform sampler2D normal_tex : hint_normal_roughness_texture, filter_nearest, repeat_disable;
uniform vec3 ink : source_color;
uniform vec3 paper : source_color;
uniform vec3 blood : source_color;
uniform vec2 at = vec2(0.5);      // where it landed, in screen UV
uniform float turn = 0.0;         // so no two bursts are the same

void vertex() { POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0); }

float hash(float n) { return fract(sin(n * 12.9898 + turn * 7.13) * 43758.5453); }

// One spike per slice of the circle: 1 along its middle, 0 at its sides. y is the slice's own random number.
vec2 spike(float a, float count) {
	float s = (a / TAU + 0.5) * count;
	return vec2(1.0 - abs(fract(s) - 0.5) * 2.0, hash(floor(s) + count));
}
float cut(float v) { float w = max(fwidth(v), 0.0001); return smoothstep(-w, w, v); }

void fragment() {
	vec2 d = (SCREEN_UV - at) * vec2(VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, 1.0);
	float r = length(d);
	float a = mod(atan(d.y, d.x) + turn + PI, TAU) - PI;
	vec2 star = spike(a, 23.0);
	vec2 ray = spike(a, 61.0);
	vec3 c = mix(blood, ink, cut(ray.x - 1.0 + (r - 0.42 - ray.y * 0.45) * 0.9));
	c = mix(c, paper, cut(0.20 + star.x * (0.10 + 0.42 * star.y * star.y) - r));

	// Roughness says what a material is: canvas 0, skin 0.25, props 0.35, cloth 0.55, gloves 0.75, hair 0.9, crowd 1.
	vec4 n = texture(normal_tex, SCREEN_UV);
	float lit = dot(normalize(n.xyz * 2.0 - 1.0), normalize(vec3(-0.62, 0.62, 0.48))) * 0.5 + 0.5;
	vec3 was = texture(screen, SCREEN_UV).rgb;
	float drawn = step(max(was.r, max(was.g, was.b)), 0.012);     // eyes, brows and mouth
	if (n.w > 0.1 && n.w < 0.3) c = mix(paper, ink, max(drawn, step(lit, 0.56)));
	else if (n.w > 0.3 && n.w < 0.4) c = ink;
	else if (n.w > 0.4 && n.w < 0.6) c = mix(paper, ink, step(lit, 0.86));
	else if (n.w > 0.6 && n.w < 0.8) c = mix(blood, ink, step(lit, 0.56));
	else if (n.w > 0.8 && n.w < 0.95) c = ink;
	ALBEDO = c;
}
