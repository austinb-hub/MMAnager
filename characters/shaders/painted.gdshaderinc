// How people are lit: smooth, matte, like a painting without brush marks. Lamps (characters/lamps.gd) are the only lights on them.
// The white lamp is the key: violet dark, plum shadow, a red turn, warm skin, a little hot light at the top.
// A coloured lamp is a rim: a soft edge in its own colour, wider and brighter the further away he is.
varying vec3 facing;     // the shape the light sees, in view space
varying float wet;       // blood and a little sweat; everything else is matte
varying float flush;     // how red light turns into shadow: 1 on skin, little on cloth and hair
#ifdef LEATHER
varying vec2 shine;      // leather is nearly black, so its shape shows in the grey of its shine: broad, tight
#endif
#ifdef HAIR
varying float knob;       // 1 on a knot of hair: it is pushed out too far to throw a clean shadow on itself
#endif
void light() {
	float hi = max(LIGHT_COLOR.r, max(LIGHT_COLOR.g, LIGHT_COLOR.b));
	float lo = min(LIGHT_COLOR.r, min(LIGHT_COLOR.g, LIGHT_COLOR.b));
	vec3 n = normalize(facing);
	float cast = smoothstep(0.04, 0.42, ATTENUATION);
#ifdef HAIR
	cast = max(cast, knob);
#endif
	float nl = dot(n, LIGHT);
	if (lo > hi * 0.55) {
		float lit = min(nl * 0.5 + 0.5, mix(0.42, 1.0, cast));
		vec3 c = mix(vec3(0.085, 0.060, 0.125), vec3(0.215, 0.140, 0.225), smoothstep(0.18, 0.42, lit));
		c = mix(c, mix(vec3(0.42, 0.32, 0.36), vec3(0.57, 0.29, 0.24), flush), smoothstep(0.400, 0.540, lit));
		c = mix(c, vec3(0.86, 0.71, 0.62), smoothstep(0.500, 0.670, lit));
		c = mix(c, vec3(1.07, 0.97, 0.84), smoothstep(0.640, 0.860, lit));
		c = mix(c, vec3(1.25, 1.17, 1.02), smoothstep(0.820, 1.000, lit));
		DIFFUSE_LIGHT += c;
		SPECULAR_LIGHT += (ALBEDO * 1.1 + 0.02) * smoothstep(0.930, 0.992, dot(n, normalize(LIGHT + VIEW))) * wet * step(0.52, lit);
#ifdef LEATHER
		float h = max(dot(n, normalize(LIGHT + VIEW)), 0.0);
		SPECULAR_LIGHT += vec3(0.42, 0.40, 0.38) * (0.30 * pow(h, 7.0) * shine.x + 0.75 * pow(h, 38.0) * shine.y) * smoothstep(-0.05, 0.25, nl) * mix(0.15, 1.0, cast);
#endif
	} else {
		vec3 hue = LIGHT_COLOR / max(hi, 0.0001);
		float away = smoothstep(2.2, 5.5, 1.0 / FRAGCOORD.w);          // metres from the camera
		float edge = smoothstep(mix(0.10, -0.10, away), mix(0.34, 0.16, away), nl) * cast * smoothstep(mix(0.30, 0.16, away), mix(0.62, 0.42, away), 1.0 - max(dot(n, VIEW), 0.0));
#ifdef LEATHER
		float h = max(dot(n, normalize(LIGHT + VIEW)), 0.0);
		SPECULAR_LIGHT += hue * cast * (0.16 * edge + 0.22 * pow(h, 12.0) * shine.x * smoothstep(0.0, 0.2, nl));
#else
		SPECULAR_LIGHT += hue * edge * (0.30 + 0.55 * ALBEDO) * (1.0 + 0.55 * away);
#endif
		DIFFUSE_LIGHT += hue * smoothstep(-0.1, 0.5, nl) * cast * 0.16;
	}
}

// The ink of bare skin. The hair uses it too, to melt into the head at its edges.
vec3 skin_ink(vec3 c) {
	c = pow(max(c, vec3(0.0)), vec3(0.94)) * vec3(1.34, 1.22, 1.14);
	c /= 1.0 + 0.62 * smoothstep(0.22, 0.75, dot(c, vec3(0.35, 0.5, 0.15)));       // pale skin leaves room for the hot light
	return c * (1.0 + 0.55 * smoothstep(0.16, 0.03, dot(c, vec3(0.35, 0.5, 0.15))));      // very dark skin gets a little more light
}

// How far a high hairline has moved back at a point of the resting head, in metres.
float receded(vec3 p, float by) { return by * smoothstep(0.05, 0.10, p.z) * (0.55 + 0.75 * smoothstep(0.015, 0.045, abs(p.x))) * smoothstep(1.69, 1.72, p.y); }

// The marks of a face are placed by where they are on the fighter. The referee is taller, the women are smaller:
// this is the same place on the fighter, lids on lids, so one set of numbers does for everybody (Actor.FACES).
uniform vec3 eyes_at = vec3(0.0, 1.6655, 0.148);
uniform vec3 to_fighter = vec3(1.0);
vec3 on_fighter(vec3 p) { return (p - eyes_at) * to_fighter + vec3(0.0, 1.6655, 0.148); }

// How far a point of the resting face lies below the edge of the upper lid and above that of the lower one, in metres,
// and where it is between the corners: -1 by the nose, 1 outside.
vec3 lids(vec3 p) {
	float u = (abs(p.x) - 0.0328) / 0.0121;
	float h = 0.0044 * sqrt(max(1.0 - pow(abs(u), 2.6), 0.0));
	return vec3(1.6655 + h - p.y, p.y - 1.6655 + h, u);
}
