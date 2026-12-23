shader_type spatial;
render_mode ambient_light_disabled, fog_disabled;
#include "res://characters/shaders/painted.gdshaderinc"
// Skin, with the marks of the fight, body hair, brows, and the dark under stubble and short hair.
// UV2 and COLOR.r hold where the point sits on the standing body, so marks stay put as he moves.
// COLOR.g is the depth of a crease between muscles, COLOR.b the top of a muscle (tools/characters/muscle.py).
uniform bool head = false;
uniform bool woman = false;
uniform float shut = 0.0;         // how far the lids are down
uniform bool hand = false;        // has bare hands, with CUSTOM0 = distance to the nearest finger joint, side of the finger, nail, and 1 on the hand (tools/characters/gloves.py)
uniform vec3 skin : source_color = vec3(0.56, 0.34, 0.23);
uniform vec3 hair : source_color = vec3(0.05, 0.03, 0.02);
uniform float brow : hint_range(0, 1.4) = 1.0;
uniform float body_hair : hint_range(0, 1) = 0.35;
uniform float definition : hint_range(0, 1.5) = 1.0;
uniform float sweat : hint_range(0, 1) = 0.0;
uniform float cut : hint_range(0, 1) = 0.0;
uniform float bruise : hint_range(0, 1) = 0.0;
uniform float body_red : hint_range(0, 1) = 0.0;
uniform float leg_red : hint_range(0, 1) = 0.0;
uniform sampler2D map_soft : filter_linear_mipmap_anisotropic; // the relief of a face without its finest lines
uniform sampler2D scalp_d : hint_default_transparent, filter_linear, repeat_disable;
uniform sampler2D scalp_n : hint_default_transparent, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D beard_n : hint_default_transparent, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 beard_hair : source_color = vec3(0.05, 0.03, 0.02);
uniform float shaved = 1.0;       // under 1, the shadow of a shaved head
uniform float recede = 0.0;
uniform float seed = 0.0;
uniform sampler2D map_n : hint_default_white, filter_linear_mipmap_anisotropic; // z: occlusion
uniform sampler2D map_d : filter_linear_mipmap_anisotropic; // tone, blood, roughness, palm or lip
uniform sampler2D map_h : hint_default_black, filter_linear_mipmap_anisotropic; // head: b brow. Body: r hair
uniform float worn : hint_range(0, 1.5) = 0.1;      // how deep his wrinkles are, a matter of age: Actor.wear
uniform vec2 pull = vec2(0.0);    // the face at work: how hard he frowns, how hard he screws up his eyes
uniform sampler2D map_face : filter_linear_mipmap_anisotropic, repeat_disable;      // wrinkles and brow hairs, see tools/characters/details.py
uniform sampler2D map_pores : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 rp;
varying vec4 finger;

float hash(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float vnoise(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1,0,0)), f.x), mix(hash(i + vec3(0,1,0)), hash(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(hash(i + vec3(0,0,1)), hash(i + vec3(1,0,1)), f.x), mix(hash(i + vec3(0,1,1)), hash(i + vec3(1,1,1)), f.x), f.y), f.z);
}
float fbm(vec3 p) { return vnoise(p) * 0.55 + vnoise(p * 2.13 + 4.0) * 0.30 + vnoise(p * 4.7 + 9.0) * 0.15; }
// moles or freckles: at most one to a cell of the resting body
float spots(vec3 p, float cell, float size, float chance) {
	vec3 q = p / cell + seed; vec3 i = floor(q);
	vec3 c = vec3(hash(i + 1.3), hash(i + 5.1), hash(i + 8.7)) * 0.6 + 0.2;
	float r = size / cell * (0.5 + hash(i + 3.3));
	return smoothstep(r, r * 0.45, length(fract(q) - c)) * step(1.0 - chance, hash(i + 2.7));
}
void vertex() {
	rp = on_fighter(vec3(UV2, COLOR.r * 0.9 - 0.3));
	finger = hand ? CUSTOM0 : vec4(0.0);
}

void fragment() {
	bool leg = !head && rp.y < 0.75;
	// the lines painted for the old body do not fit the new one: they count only on faces and hands
	float painted = head ? smoothstep(-0.022, 0.022, rp.y - 1.600 + 0.45 * (rp.z - 0.02)) : finger.w;
	vec4 d = mix(vec4(0.5, 0.13, 0.5, textureLod(map_d, UV, 4.5).a), texture(map_d, UV), painted);
	vec3 nt = mix(vec3(0.5, 0.5, 1.0), texture(map_n, UV).xyz, painted);
	vec3 hm = texture(map_h, UV).rgb;
	float light = dot(skin, vec3(0.35, 0.5, 0.15));
	float pale = smoothstep(0.05, 0.35, light);
	float lip = head ? d.a * smoothstep(1.14, 0.90, length(vec2(rp.x / 0.0265, (rp.y - 1.5945) / 0.0088))) : 0.0;
	float palm = head ? 0.0 : d.a;
	// tone: never one flat colour
	float big = fbm(rp * 7.0 + seed) - 0.5;
	float mid = fbm(rp * 42.0 + seed) - 0.5;
	vec3 c = mix(vec3(light), skin, 0.80) * (1.0 + (d.r - 0.5) * 1.1);
	c *= 1.0 + vec3(0.05, -0.16, -0.24) * big + vec3(0.02, -0.18, -0.22) * mid;
	// blood near the surface: nose, cheeks, ears, elbows, knuckles, and wherever he has been working
	float blood = d.g * 1.2;
	if (head) {
		vec3 a = vec3(abs(rp.x), rp.yz);
		blood += 0.55 * smoothstep(0.030, 0.006, length((a - vec3(0.0, 1.634, 0.165)) * vec3(1.0, 0.8, 0.7)));
		blood += 0.40 * smoothstep(0.036, 0.008, length((a - vec3(0.046, 1.636, 0.118)) * vec3(1.0, 1.1, 0.6)));
		blood += 0.25 * smoothstep(0.030, 0.0, abs(rp.y - 1.715)) * step(0.1, rp.z);
	} else blood += 0.35 * smoothstep(1.30, 1.46, rp.y) * smoothstep(0.02, 0.10, rp.z) + 0.25 * smoothstep(0.32, 0.75, fbm(rp * 11.0 + 3.0)) + 0.7 * smoothstep(0.060, 0.012, length(vec3(abs(rp.x) - 0.145, rp.y - 0.530, rp.z - 0.090)));      // chest, and knees
	if (!head) blood += 0.30 * smoothstep(0.15, 0.21, abs(rp.x)) * smoothstep(1.34, 1.42, rp.y) + 0.30 * smoothstep(0.36, 0.44, abs(rp.x));      // sun on shoulders and forearms
	blood = clamp(blood * (0.75 + mid), 0.0, 1.3);
	c = mix(c, c * vec3(1.10, 0.66, 0.60) + vec3(0.010, 0.0, 0.0), clamp(blood * mix(0.35, 0.62, pale), 0.0, 1.0));
	c = mix(c, mix(vec3(0.62, 0.36, 0.27), skin, 0.45), palm * smoothstep(0.42, 0.10, light) * 0.75);
	// eye sockets a little darker and cooler
	if (head) c *= mix(vec3(1.0), vec3(0.80, 0.70, 0.72), smoothstep(0.022, 0.006, length((vec3(abs(rp.x), rp.yz) - vec3(0.033, 1.663, 0.135)) * vec3(0.8, 1.2, 0.5))) * 0.75);
	c = mix(c, skin * mix(vec3(0.86, 0.66, 0.66), vec3(0.80, 0.56, 0.56), pale), lip * 0.70);
	float freck = spots(rp, 0.0075, 0.0011, 0.35) * smoothstep(0.42, 0.62, fbm(rp * 15.0)) * pale;
	c *= mix(vec3(1.0), vec3(0.76, 0.62, 0.52), freck * 0.75);
	float mole = spots(rp + 0.3, 0.045, 0.0017, 0.34);
	c = mix(c, c * vec3(0.38, 0.26, 0.22), mole * 0.9);

	// hair on the body is only a tint: single hairs look like scratches
	if (!head) c = mix(c, hair * 0.6 + c * 0.12, hm.r * body_hair * 0.05);
	if (leg) {      // the hair on the legs, as a soft shade: most on the shin and the calf
		float grown = smoothstep(0.09, 0.17, rp.y) * mix(1.0, 0.45, smoothstep(0.42, 0.56, rp.y)) * smoothstep(0.75, 0.66, rp.y);
		c = mix(c, hair * 0.5 + c * 0.35, grown * (0.10 + 0.20 * smoothstep(0.38, 0.62, fbm(rp * vec3(75.0, 16.0, 75.0) + seed))) * body_hair * 2.0);
	}
	if (!head) c = mix(c, c * vec3(0.80, 0.58, 0.54), 0.85 * smoothstep(0.0150, 0.0085, length(vec2(abs(rp.x) - 0.099, rp.y - 1.308))) * step(0.08, rp.z) + 0.35 * smoothstep(0.0042, 0.0028, length(vec2(abs(rp.x) - 0.099, rp.y - 1.308))) * step(0.08, rp.z));
	vec4 folds = vec4(0.5, 0.5, 0.0, 0.0);
	vec3 pore = vec3(0.5, 0.5, 0.0);
	float coarse = 0.0, age = 0.0;
	pore = texture(map_pores, UV * (head ? 17.7 : 104.0)).rgb;
	if (head) {      // open pores on the nose, the cheeks beside it and the forehead, fine ones elsewhere, none on the lips and lids
		folds = texture(map_face, (UV - vec2(0.31, 0.225)) / 0.55);
		vec3 a = vec3(abs(rp.x), rp.yz);
		// the forehead and the corners of the eyes crease first, the rest of the face years later
		float brow_line = smoothstep(1.692, 1.697, a.y), corner = smoothstep(0.044, 0.050, a.x) * smoothstep(1.645, 1.652, a.y) * (1.0 - brow_line);
		age = mix(worn * smoothstep(0.20, 1.0, worn), worn, max(brow_line, corner)) * mix(0.35, 1.45, smoothstep(0.25, 0.75, vnoise(rp * 38.0 + seed)));      // no two men crease alike
		age += 0.60 * pull.x * smoothstep(0.013, 0.009, a.x) * smoothstep(1.668, 1.672, a.y) * (1.0 - brow_line) + 0.45 * pull.y * corner;
		coarse = 0.55 + 0.60 * smoothstep(0.034, 0.010, length((a - vec3(0.014, 1.638, 0.150)) * vec3(0.8, 0.9, 0.6))) + 0.15 * smoothstep(1.685, 1.700, rp.y);
		coarse *= (1.0 - lip) * mix(1.0, 0.25, smoothstep(0.018, 0.010, length((a - vec3(0.033, 1.665, 0.14)) * vec3(0.75, 1.1, 0.3))));
	} else coarse = 0.55;
	coarse *= (woman ? 0.6 : 1.0) * mix(0.80, 1.10, smoothstep(0.0, 0.8, worn));
	c *= mix(vec3(1.0), vec3(0.62, 0.44, 0.40), clamp(pore.b * coarse * 0.62, 0.0, 1.0));
	c *= mix(vec3(1.0), vec3(0.50, 0.33, 0.31), clamp(folds.b * age * 0.70, 0.0, 1.0));
	float vein = smoothstep(0.62, 0.80, vnoise(rp * 620.0 + seed)) * smoothstep(0.45, 0.65, fbm(rp * 60.0));      // uneven, blotchy colour
	c *= mix(vec3(1.0), vec3(1.02, 0.84, 0.80), vein * (0.4 + blood));
	// damage
	vec3 h = rp - vec3(0.0, 1.668, 0.045);
	float blood_run = 0.0;
	if (head) {
		float rag = 0.006 * (vnoise(rp * 45.0) - 0.5);
		float eye = smoothstep(0.034, 0.012, length((h - vec3(0.034, -0.006, 0.088)) * vec3(0.9, 1.25, 0.5)) + rag);
		float cheek = smoothstep(0.036, 0.010, length((h - vec3(-0.045, -0.026, 0.070)) * vec3(1.0, 1.1, 0.6)) + rag);
		float jaw = smoothstep(0.030, 0.008, length((h - vec3(0.040, -0.078, 0.070)) * vec3(1.0, 1.0, 0.6)) + rag);
		float nose = smoothstep(0.022, 0.008, length((h - vec3(0.0, -0.020, 0.110)) * vec3(1.0, 0.7, 0.6)));
		c = mix(c, c * vec3(1.02, 0.60, 0.60), clamp((cheek + jaw * 0.7 + nose * 0.8) * bruise, 0.0, 0.85));
		c = mix(c, c * vec3(0.98, 0.52, 0.56), clamp(smoothstep(0.0, 0.5, eye) * bruise, 0.0, 0.8));
		c = mix(c, c * vec3(0.56, 0.36, 0.52), smoothstep(0.35, 0.95, eye) * bruise * 0.85);
		// a split brow, and one clean run of blood that thins out and ends in a drop
		vec2 g2 = vec2(h.x - 0.046, h.y - 0.0165 + (h.x - 0.046) * 0.30);
		float gash = smoothstep(1.0, 0.75, length(g2 / vec2(0.0075, 0.0022)) ) * step(0.04, h.z);
		float down = clamp((0.017 - h.y) / (0.030 + 0.080 * cut), 0.0, 1.0);
		float x0 = 0.0465 + 0.0050 * down + 0.0016 * sin(down * 5.0);
		float wide = mix(0.0024, 0.0011, down) + 0.0012 * smoothstep(0.90, 0.97, down);
		float run = smoothstep(wide, wide - 0.0007, abs(h.x - x0)) * step(h.y, 0.017) * step(down, 0.995) * step(0.0, h.z);
		float smear = smoothstep(0.022, 0.006, length((h - vec3(0.046, 0.008, 0.07)) * vec3(1.0, 1.0, 0.4)) + rag);
		c = mix(c, c * vec3(0.95, 0.42, 0.40), smear * smoothstep(0.3, 0.9, cut) * 0.7);
		blood_run = clamp(max(gash, run), 0.0, 1.0) * smoothstep(0.0, 0.25, cut);
		c = mix(c, vec3(0.27, 0.010, 0.008), blood_run * 0.95);
	} else {
		float ribs = smoothstep(0.15, 0.03, length((rp - vec3(0.12, 1.17, 0.09)) * vec3(1.0, 0.8, 0.9))) + smoothstep(0.12, 0.03, length((rp - vec3(-0.09, 1.30, 0.13)) * vec3(1.0, 0.8, 0.9)));
		c = mix(c, c * vec3(1.10, 0.55, 0.52), clamp(ribs, 0.0, 1.0) * body_red * (0.35 + 0.9 * vnoise(rp * 26.0)));
		float thigh = smoothstep(0.15, 0.03, length((rp - vec3(0.21, 0.60, 0.04)) * vec3(1.0, 0.6, 0.8)));
		float shin = smoothstep(0.10, 0.02, length((rp - vec3(0.20, 0.36, 0.05)) * vec3(1.0, 0.6, 0.8)));
		c = mix(c, c * vec3(1.08, 0.48, 0.50), clamp(thigh + 0.6 * shin, 0.0, 1.0) * leg_red * (0.45 + 0.8 * vnoise(rp * 22.0)));
	}
	// roots, stubble and brows
	float cover = 0.0;
	if (head) {
		// the fade: the skin darkens before the hair starts
		float off = receded(rp, recede);
		float roots = shaved * texture(scalp_n, UV).a * (off > 0.0 ? smoothstep(-0.005, 0.007, texture(scalp_d, UV).w - off) : 1.0);
		float stub = texture(beard_n, UV).a;
		c = mix(c, beard_hair * 1.15 + c * 0.10, stub);
		cover = max(roots, max(folds.a * (woman ? 0.72 : 0.97), min(0.55 * brow, 0.8) * smoothstep(0.15, 0.9, hm.b)));      // single hairs over a soft shade
		float fair = dot(hair, vec3(0.3, 0.55, 0.15));      // brows are darker than fair or ginger hair, but go white with it
		vec3 brows = hair * 0.60 * mix(min(1.0, 0.045 / max(fair, 0.001)), 1.0, smoothstep(0.30, 0.42, fair));
		c = mix(c, (roots > brow * hm.b ? hair * 1.15 : brows) + c * 0.10, clamp(cover, 0.0, 0.96));
	}
	float nail = 0.0, fold = 0.0;
	if (finger.w > 0.0) {      // red, wrinkled knuckles, creases on the inside of the joints, pale nails
		float back = smoothstep(-0.15, 0.35, finger.y), near = exp(-finger.x * finger.x / 0.000032);
		float close = smoothstep(0.0011, 0.00035, length(fwidth(VERTEX)));
		c = mix(c, c * vec3(1.10, 0.62, 0.56), clamp(near * back * 0.75 + 0.30 * smoothstep(0.012, 0.024, finger.x) * (1.0 - back), 0.0, 1.0) * mix(0.55, 1.0, pale) * finger.w);
		fold = 0.45 * near * back * smoothstep(-0.2, 1.0, cos(finger.x * 2100.0)) + (1.0 - back) * exp(-finger.x * finger.x / 0.0000030);      // soft, no hairlines
		fold *= close * finger.w;
		nail = smoothstep(0.25, 0.75, finger.z);
		float rim = nail * (1.0 - nail) * 4.0;
		c *= mix(vec3(1.0), vec3(0.62, 0.42, 0.40), clamp(fold * 0.60 + 0.55 * COLOR.g * finger.w + rim * 0.6 * close, 0.0, 1.0));
		c = mix(c, mix(c, vec3(0.62, 0.42, 0.36), mix(0.14, 0.45, pale)) * 1.12, nail);
	}
	if (!head) {      // creases run darker and redder, the tops of the muscles lighter
		c *= mix(vec3(1.0), vec3(0.66, 0.45, 0.43), smoothstep(0.05, 0.95, COLOR.g * definition) * (1.0 - finger.w)) * (1.0 + vec3(0.10, 0.11, 0.10) * smoothstep(0.0, 0.8, COLOR.b * definition) * (1.0 - finger.w));
	}
	float lining = head ? 0.0 : smoothstep(0.044, 0.038, rp.y > 1.63 ? 0.0 : abs(rp.x)) * smoothstep(1.562, 1.568, rp.y) * smoothstep(0.030, 0.040, rp.z);      // the lining of the mouth and the eye sockets, which come with the body
	c *= mix(vec3(1.0), vec3(0.10, 0.045, 0.045), lining);
	if (head && rp.z > 0.10) {      // the eye: it lies in shade, dark along the lashes, with a fold in the upper lid
		vec3 lid = lids(rp);
		float up = -lid.x, down = -lid.y, along = smoothstep(1.30, 0.92, abs(lid.z)), closed = smoothstep(0.45, 0.85, shut), thin = smoothstep(0.05, 0.40, shut);
		float shade = smoothstep(0.0085, 0.0005, up) * step(down, 0.0) * smoothstep(1.9, 0.7, abs(lid.z + 0.15));
		shade = max(shade, 0.75 * smoothstep(0.0045, 0.0, down) * step(up, 0.0) * smoothstep(1.6, 0.6, abs(lid.z)));
		shade = max(shade, 0.9 * smoothstep(0.0075, 0.0015, length(vec2((lid.z + 1.25) * 0.0121, rp.y - 1.6655))));      // the corner by the nose
		c *= mix(vec3(1.0), vec3(0.44, 0.31, 0.31), shade * (woman ? 0.60 : 0.85) * (1.0 - 0.6 * thin));
		float fold_ = smoothstep(0.0012, 0.0, abs(up - 0.0033)) * smoothstep(1.35, 0.9, abs(lid.z - 0.1)) * (1.0 - thin);
		c *= mix(vec3(1.0), vec3(0.58, 0.42, 0.42), 0.7 * fold_);
		// the upper lid stretches as it comes down, so this line goes as the eye shuts, and the edge of the lower one gets it
		float lash = smoothstep(mix(woman ? 0.0027 : 0.0020, 0.0005, thin), mix(0.0005, 0.0001, thin), abs(up)) * along * mix(0.65, 1.0, smoothstep(-0.9, 0.2, lid.z)) * (1.0 - thin);
		float under = smoothstep(0.0014, 0.0002, abs(down - 0.0006)) * along * mix(smoothstep(-0.8, 0.6, lid.z) * (woman ? 0.65 : 0.50), 0.95, closed);
		c = mix(c, min(hair * 0.12, vec3(0.012)) + 0.004, max(lash * 0.985, under));
	}
	float brim = head && rp.z > 0.10 ? smoothstep(0.0012, 0.0002, max(-lids(rp).x, -lids(rp).y)) * step(abs(lids(rp).z), 1.15) : 0.0;      // the edges of the lids
	ALBEDO = skin_ink(c) * mix(vec3(0.42, 0.24, 0.26), vec3(1.0), smoothstep(0.16, 0.50, nt.z));
	facing = normalize(mix(normalize(NORMAL), VIEW, lining));      // no coloured edge light in there
	if (head) {
		vec2 soft = (texture(map_soft, UV).xy * 2.0 - 1.0) * 1.15 * definition * painted;
		facing = normalize(normalize(TANGENT) * soft.x + normalize(BINORMAL) * soft.y + facing);
	}
	vec2 slope = (pore.xy * 2.0 - 1.0) * coarse * 1.15 * (1.0 - cover) + (folds.xy * 2.0 - 1.0) * age * 1.3;
	facing = normalize(normalize(TANGENT) * slope.x + normalize(BINORMAL) * slope.y + facing);
	facing = normalize(mix(facing, VIEW, 0.75 * brim));      // no coloured light on them either
	if (finger.w > 0.0 && rp.y > 0.5) {      // hands, not feet: the bones and tendons that are in the relief of the skin
		vec2 bone = textureLod(map_n, UV, 3.5).xy * 2.0 - 1.0;
		facing = normalize(normalize(TANGENT) * bone.x * 1.2 * finger.w + normalize(BINORMAL) * bone.y * 1.2 * finger.w + facing);
	}
	float film = smoothstep(0.62 - 0.40 * sweat, 0.72 - 0.30 * sweat, fbm(rp * vec3(17.0, 9.0, 17.0) + 2.0)) * smoothstep(0.02, 0.35, sweat);
	wet = clamp(nail * 0.45 + (film * 0.14 + blood_run * 0.7) * (1.0 - cover), 0.0, 1.0);
	flush = 1.0 - 0.6 * cover;
	ROUGHNESS = 0.25;
	SPECULAR = 0.0;
}
