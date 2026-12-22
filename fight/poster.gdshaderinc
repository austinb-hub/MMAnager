// The printed look: flat ink, one flat darker tone for shadow, then solid black.
// Shape is always lit from the camera's upper left, so fighters read the same from every side.
// The arena's one DirectionalLight3D only adds cast shadows. Things it never reaches print black.
const vec3 INK = vec3(0.0086, 0.0060, 0.0048);     // 17120f
const vec3 PAPER = vec3(0.871, 0.768, 0.552);      // f0e3c4
const vec3 BLOOD = vec3(0.552, 0.006, 0.005);      // c4120f
const vec3 SHADE = vec3(0.50, 0.40, 0.38);          // what shadow does to an ink: darker and a little warmer
varying vec3 press;   // darkest the shape shading may get, darkest a cast shadow may get, shine

float ink_edge(float edge, float v) { float w = max(fwidth(v) * 0.7, 0.0001); return smoothstep(edge - w, edge + w, v); }

#ifndef OWN_LIGHT
void light() {
	vec3 key = normalize(vec3(-0.62, 0.62, 0.48));
	float lit = dot(NORMAL, key) * 0.5 + 0.5;
	float dark = smoothstep(0.66, 0.24, lit);
	dark = max(dark * press.x, (1.0 - ATTENUATION) * press.y);
	float shade = ink_edge(0.27, dark);
	float ink = ink_edge(0.80, dark);
	// half strength and tinted by the ink under it, so sweat reads as a lighter tone, not a white patch
	float shine = smoothstep(0.93, 0.95, dot(NORMAL, normalize(key + VIEW))) * press.z * (1.0 - ink) * 0.5;
	DIFFUSE_LIGHT += mix(vec3(1.0), SHADE, shade) * (1.0 - ink) * (1.0 - shine);
	SPECULAR_LIGHT += INK * ink + mix(ALBEDO, PAPER, 0.35) * shine;
}
#endif
