shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, fog_disabled, shadows_disabled;
// Ink lines over everything inside the cage: round each shape, where two inks meet, and along
// deep creases. The crowd is left out on purpose; lines on people that small turn to mush.
uniform sampler2D depth_tex : hint_depth_texture, filter_linear, repeat_disable;
uniform sampler2D normal_tex : hint_normal_roughness_texture, filter_linear, repeat_disable;
uniform vec3 ink : source_color;
uniform float reach = 4.95;       // no lines further than this from the middle
uniform float top = 2.6;
const float WIDTH = 1.6;          // half a line, in pixels of a 900 pixel high picture
const int DIRECTIONS = 8;

void vertex() { POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0); }

// The materials write what they are into roughness: canvas 0, skin 0.2, props 0.35, cloth 0.5, gloves 0.7, hair 0.9.
float kind(float w) { return (w > 0.5 ? 1.0 - w : w) * 255.0 / 127.0; }

// Where a sample is, in view space. Never at infinity, so empty background still has a place.
vec3 place(vec2 uv, float depth, mat4 unproject) {
	vec4 v = unproject * vec4(uv * 2.0 - 1.0, max(depth, 0.00001), 1.0);
	return v.xyz / v.w;
}

// Every pixel looks at pairs of points on opposite sides of it, on two rings. The share of pairs with an edge
// between them is how far under the line the pixel lies, so all lines get one width and soft sides.
// The pixel's own depth is not used: with MSAA it is an average on an edge, and that split lines in two.
void fragment() {
	vec2 px = 1.0 / VIEWPORT_SIZE;
	float w = max(VIEWPORT_SIZE.y / 900.0, 0.75) * WIDTH;
	float near = texture(depth_tex, SCREEN_UV).r;
	float folds = step(0.1, kind(texture(normal_tex, SCREEN_UV).w));       // the canvas draws no creases
	float line = 0.0;
	for (int ring = 1; ring <= 2; ring++) {
		float crossed = 0.0;
		for (int i = 0; i < DIRECTIONS; i++) {
			float a = (float(i) + 0.25) * PI / float(DIRECTIONS);
			vec2 d = vec2(cos(a), sin(a)) * px * w * (ring == 1 ? 0.6 : 1.0);
			vec2 up = SCREEN_UV + d, um = SCREEN_UV - d;
			float dp = texture(depth_tex, up).r, dm = texture(depth_tex, um).r;
			near = max(near, max(dp, dm));
			vec4 tp = texture(normal_tex, up), tm = texture(normal_tex, um);
			vec3 np = tp.xyz * 2.0 - 1.0, nm = tm.xyz * 2.0 - 1.0;
			float lp = length(np), lm = length(nm);
			np /= max(lp, 0.01);
			nm /= max(lm, 0.01);
			// how far each point lies off the other's surface: nothing across a flat one, however steep
			vec3 pp = place(up, dp, INV_PROJECTION_MATRIX), pm = place(um, dm, INV_PROJECTION_MATRIX);
			float gap = max(abs(dot(np, pp - pm)), abs(dot(nm, pp - pm))) / min(-pp.z, -pm.z);
			float edge = smoothstep(0.010, 0.016, gap);
			edge = max(edge, smoothstep(0.10, 0.16, abs(kind(tp.w) - kind(tm.w))));
			if (ring == 1) edge = max(edge, smoothstep(0.30, 0.50, 1.0 - dot(np, nm)) * folds * step(0.5, min(lp, lm)));
			crossed += edge;
		}
		line = max(line, smoothstep(0.08, 0.5, crossed / float(DIRECTIONS)));
	}
	vec3 world = (INV_VIEW_MATRIX * vec4(place(SCREEN_UV, near, INV_PROJECTION_MATRIX), 1.0)).xyz;
	ALBEDO = ink;
	ALPHA = line * step(length(world.xz), reach) * step(world.y, top);
}
