shader_type canvas_item;
// The press: inks a hair out of line, paper fibre, and specks the ink missed. Sits under the HUD.
uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
uniform float specks = 0.35;
uniform vec3 paper : source_color = vec3(0.941, 0.890, 0.769);

float hash(ivec2 p) {
	uint n = uint(p.x) * 1597334677u ^ uint(p.y) * 3812015801u;
	n = (n ^ (n >> 15u)) * 2654435769u;
	return float((n ^ (n >> 13u)) & 0xffffu) / 65535.0;
}
float noise(vec2 p) {
	ivec2 i = ivec2(floor(p)); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + ivec2(1, 0)), f.x), mix(hash(i + ivec2(0, 1)), hash(i + ivec2(1, 1)), f.x), f.y);
}

void fragment() {
	float s = 1.0 / SCREEN_PIXEL_SIZE.y / 900.0;
	vec2 o = SCREEN_PIXEL_SIZE * s;
	vec3 c = vec3(texture(screen, SCREEN_UV + o * vec2(-1.1, 0.6)).r, texture(screen, SCREEN_UV).g, texture(screen, SCREEN_UV + o * vec2(1.0, -0.5)).b);
	// a new sheet eight times a second, so it lies on the print and not on the lens
	vec2 p = FRAGCOORD.xy / s + vec2(mod(floor(TIME * 8.0), 64.0)) * vec2(91.0, 57.0);
	float fibre = noise(p * 0.9) * 0.6 + noise(p * 0.33) * 0.4 - 0.5;
	float speck = smoothstep(0.80, 0.90, noise(p * 0.42) * 0.62 + noise(p * 0.17 + 40.0) * 0.38);
	c = mix(c, paper, speck * specks);
	COLOR = vec4(c * (1.0 + 0.09 * fibre), 1.0);
}
