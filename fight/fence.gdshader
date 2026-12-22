shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;
// Thin wide-spaced wire, and a flat wash that quiets the crowd behind it. UV is in metres.
uniform vec3 wire : source_color;
uniform vec3 wash : source_color;

void fragment() {
	vec2 q = vec2(UV.x + UV.y, UV.x - UV.y) / 0.21;
	vec2 d = abs(fract(q) - 0.5);
	vec2 px = fwidth(q);
	vec2 half_width = max(vec2(0.043), px * 0.6);   // never thinner than about a pixel, so it can't shimmer
	vec2 line = smoothstep(half_width + px * 0.5, half_width - px * 0.5, d) * (0.043 / half_width);
	float on = max(line.x, line.y) * 0.65;
	ALPHA = on + 0.30 * (1.0 - on);
	ALBEDO = mix(wash, wire, on / ALPHA);
}
