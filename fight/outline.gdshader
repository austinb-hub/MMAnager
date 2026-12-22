shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, fog_disabled, shadows_disabled;
// Ink lines over everything inside the cage: round each shape, where two inks meet, and along
// deep creases. The crowd is left out on purpose; lines on people that small turn to mush.
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D normal_tex : hint_normal_roughness_texture, filter_linear, repeat_disable;
uniform vec3 ink : source_color;
uniform float reach = 4.95;       // no lines further than this from the middle
uniform float top = 2.6;

void vertex() { POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0); }

// The materials write what they are into roughness: canvas 0, skin 0.2, props 0.35, cloth 0.5, gloves 0.7, hair 0.9.
float kind(float w) { return (w > 0.5 ? 1.0 - w : w) * 255.0 / 127.0; }

void fragment() {
	vec2 px = 1.0 / VIEWPORT_SIZE;
	float w = VIEWPORT_SIZE.y / 900.0;
	float c = texture(depth_tex, SCREEN_UV).r;
	float near = c;
	float bend = 0.0;
	float parts = 0.0;
	float crease = 0.0;
	vec4 nc = texture(normal_tex, SCREEN_UV);
	for (int i = 0; i < 4; i++) {
		float a = float(i) * PI * 0.25;
		vec2 d = vec2(cos(a), sin(a)) * px * w;
		float p = texture(depth_tex, SCREEN_UV + d * 1.7).r;
		float m = texture(depth_tex, SCREEN_UV - d * 1.7).r;
		// depth is stored as 1/z, which is straight across any flat surface, so floors draw no lines
		bend = max(bend, abs(p + m - 2.0 * c) / max(max(p, m), c));
		near = max(near, max(p, m));
		vec4 np = texture(normal_tex, SCREEN_UV + d);
		vec4 nm = texture(normal_tex, SCREEN_UV - d);
		parts = max(parts, abs(kind(np.w) - kind(nm.w)));
		crease = max(crease, 1.0 - dot(normalize(np.xyz * 2.0 - 1.0), normalize(nm.xyz * 2.0 - 1.0)));
	}
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, near, 1.0);
	vec3 world = (INV_VIEW_MATRIX * vec4(v.xyz / v.w, 1.0)).xyz;
	float inside = step(length(world.xz), reach) * step(world.y, top);
	float line = smoothstep(0.018, 0.04, bend);
	line = max(line, smoothstep(0.10, 0.16, parts));
	line = max(line, smoothstep(0.30, 0.55, crease) * 0.9 * step(0.1, kind(nc.w)));
	ALBEDO = ink;
	ALPHA = line * inside;
}
