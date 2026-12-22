shader_type spatial;
render_mode ambient_light_disabled, fog_disabled;
// Walls and floor of the gym in two flat inks: the room, and the brighter pools under its lamps.
// Brickwork is shorthand: a few patches of mortar lines, the rest left to the eye.
#include "res://fight/poster.gdshaderinc"
uniform vec3 color : source_color;
uniform vec3 bright : source_color;
uniform vec4 lamps[3];            // xyz, and w the half width of the light per metre below it
uniform float bricks = 0.0;
varying vec3 at;
varying vec3 face;

float hash(vec2 p) {
	uvec2 q = uvec2(ivec2(p)) * uvec2(1597334673u, 3812015801u);
	return float((q.x ^ q.y) * 1597334673u) / 4294967295.0;
}
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	face = NORMAL;
}

void fragment() {
	float pool = -1.0;
	for (int i = 0; i < 3; i++) {
		vec3 d = at - lamps[i].xyz;
		pool = max(pool, -d.y * lamps[i].w - length(d.xz));
	}
	vec3 c = mix(color, bright, ink_edge(0.0, pool));
	vec2 w = vec2(abs(face.x) > 0.5 ? at.z : at.x, at.y) / vec2(0.36, 0.13);
	float row = floor(w.y);
	w.x += 0.5 * mod(row, 2.0);
	vec2 px = fwidth(vec2(at.x + at.z, at.y)) / vec2(0.36, 0.13);
	vec2 near = min(fract(w), 1.0 - fract(w));
	// each brick is drawn or left out whole
	float patch = step(0.60, noise(vec2(floor(w.x), row) * vec2(0.30, 0.16) + 7.0) + 0.12 * hash(vec2(floor(w.x), row)));
	vec2 l = smoothstep(vec2(0.022, 0.055) + px * 0.5, vec2(0.022, 0.055) - px * 0.5, near);
	c = mix(c, c * 0.45, max(l.x, l.y) * patch * bricks);
	ALBEDO = c;
	ROUGHNESS = 0.0;
	SPECULAR = 0.0;
	press = vec3(0.0, 0.6, 0.0);
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);     // so the light reaches every wall
}
