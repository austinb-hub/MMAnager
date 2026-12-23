shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, fog_disabled, shadows_disabled;
// Ink lines over everything inside the cage: round each shape, where two inks meet, and along
// deep creases. The crowd is left out on purpose; lines on people that small turn to mush.
uniform sampler2D depth_tex : hint_depth_texture, filter_linear, repeat_disable;
uniform sampler2D normal_tex : hint_normal_roughness_texture, filter_linear, repeat_disable;
uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform vec3 ink : source_color;
uniform float reach = 4.95;       // no lines further than this from the middle
uniform float top = 2.6;
const float WIDTH = 1.6;          // half a line, in pixels of a 900 pixel high picture
const int DIRECTIONS = 8;

void vertex() { POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0); }

// The materials write what they are into roughness: canvas 0, props 0.35 (the office has some of its own),
// and people 0.25 skin, 0.55 cloth, 0.75 gloves, 0.9 hair.
float kind(float w) { return (w > 0.5 ? 1.0 - w : w) * 255.0 / 127.0; }

// People are painted, not printed: only their outside and their overlaps get a line, never a fold or a change of colour.
float person(float w) { vec4 d = abs(w - vec4(0.25, 0.55, 0.75, 0.9)); return step(min(min(d.x, d.y), min(d.z, d.w)), 0.02); }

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
	// Is there a person here, and what is the darkest colour beside the line? Asked well clear of the line:
	// on an edge MSAA mixes the numbers of two materials into a third.
	float man = 0.0;
	vec3 beside = vec3(9.0);
	for (int i = 0; i < DIRECTIONS * 2; i++) {
		float a = float(i) * PI / float(DIRECTIONS);
		vec2 at = SCREEN_UV + vec2(cos(a), sin(a)) * px * w * (i % 2 == 0 ? 3.0 : 1.8);
		man = max(man, person(texture(normal_tex, at).w));
		vec3 c = textureLod(screen, at, 1.0).rgb;
		if (dot(c, vec3(1.0)) < dot(beside, vec3(1.0))) beside = c;
	}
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
			float kp = kind(tp.w), km = kind(tm.w);
			float drawn = 1.0 - man * step(0.1, min(tp.w, tm.w));      // the canvas under his feet still gets its line
			edge = max(edge, smoothstep(0.10, 0.16, abs(kp - km)) * drawn);
			if (ring == 1) edge = max(edge, drawn * smoothstep(0.30, 0.50, 1.0 - dot(np, nm)) * folds * step(0.5, min(lp, lm)));
			crossed += edge;
		}
		line = max(line, smoothstep(0.08, 0.5, crossed / float(DIRECTIONS)));
	}
	vec3 world = (INV_VIEW_MATRIX * vec4(place(SCREEN_UV, near, INV_PROJECTION_MATRIX), 1.0)).xyz;
	// round people the line is a darker tone of what it borders, and nearly gone where the light is on him
	ALBEDO = mix(ink, beside * 0.22, 0.75 * man);
	line *= mix(1.0, mix(0.95, 0.12, smoothstep(0.16, 0.58, sqrt(dot(beside, vec3(0.3, 0.55, 0.15))))), man);
	ALPHA = line * step(length(world.xz), reach) * step(world.y, top);
}
