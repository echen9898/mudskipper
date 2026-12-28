shader_type canvas_item;
// Water for a baked map, drawn live from its data layer (tools/bake_map.py):
// R metres out from the coast * 10, G island shadow, B beach weight.
// Mirrors water() in art/_style_lab/lab.py, plus animation: breathing surf,
// twinkling glints and wave crests that rise and fall.

const vec3 BANDS[6] = vec3[](vec3(0.424, 0.776, 0.733), vec3(0.333, 0.702, 0.690), vec3(0.275, 0.612, 0.659), vec3(0.231, 0.525, 0.616), vec3(0.208, 0.447, 0.573), vec3(0.184, 0.388, 0.522));
const float EDGES[5] = float[](1.5, 4.0, 7.5, 12.0, 17.0);
const vec3 FOAM = vec3(0.847, 0.941, 0.902);
const vec3 SAND = vec3(0.624, 0.863, 0.769);
const vec3 SHADE = vec3(0.7, 0.76, 0.86);
const vec3 GLINT = vec3(0.749, 0.902, 0.918);
const vec3 CREST = vec3(0.886, 0.957, 0.933);

float bayer(ivec2 p) {
	const float M[16] = float[](0., 8., 2., 10., 12., 4., 14., 6., 3., 11., 1., 9., 15., 7., 13., 5.);
	return M[(p.y & 3) * 4 + (p.x & 3)] / 16.0;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	ivec2 px = ivec2(floor(UV / TEXTURE_PIXEL_SIZE));
	vec4 w = texelFetch(TEXTURE, px, 0);
	float d = w.r * 25.5;
	bool shade = w.g > 0.5;
	float jitter = (bayer(px) - 0.5) * 0.8;
	int band = 0;
	for (int k = 0; k < 5; k++) {
		band += int(d + jitter > EDGES[k]);
	}
	vec3 rgb = BANDS[band];
	if (w.b > 0.5 && d + jitter * 1.5 < 2.6) {
		rgb = mix(rgb, SAND, 0.55);
	}
	vec2 p = vec2(px);
	// surf: the line on the coast breathes; the broken second line drifts in and out
	float breathe = sin(TIME * 1.3 + p.x * 0.04 + p.y * 0.07);
	float second = 1.4 + 0.25 * sin(TIME * 0.9 + p.x * 0.03);
	bool broken = hash(floor(p / vec2(5.0, 3.0))) > 0.45;
	bool surf = d < 0.4 + 0.12 * breathe || (abs(d - second) < 0.22 && broken);
	if (surf) {
		rgb = FOAM;
	} else if (shade) {
		rgb *= SHADE;
	}
	if (!surf && !shade && d > 3.0) {
		// glints: short dashes that blink on and off
		vec2 gc = floor(p / vec2(9.0, 3.0));
		float g = hash(gc);
		if (d > 5.0 && g > 0.93 && fract(TIME * 0.35 + g * 17.0) < 0.35 && mod(p.y, 3.0) < 1.0) {
			rgb = mix(rgb, GLINT, 0.5);
		}
		// wave crests: one small mark per 26 px cell, rising and falling
		vec2 cell = floor(p / 26.0);
		float h = hash(cell + 3.1);
		vec2 q = p - cell * 26.0 - floor(vec2(hash(cell + 7.7) * 18.0, hash(cell + 9.3) * 22.0));
		float phase = fract(TIME * 0.22 + h * 5.0);
		bool wide = h > 0.6;
		bool lit = false;
		bool dark = false;
		if (h > 0.25 && phase < 0.55) {
			if (phase < 0.12) {
				lit = q == vec2(2.0, 1.0);
			} else if (wide) {
				lit = (q.y == 0.0 && q.x >= 1.0 && q.x <= 3.0) || (q.y == 1.0 && (q.x == 0.0 || q.x == 4.0));
				dark = q.y == 2.0 && q.x >= 1.0 && q.x <= 3.0;
			} else {
				lit = (q.y == 0.0 && (q.x == 1.0 || q.x == 2.0)) || (q.y == 1.0 && (q.x == 0.0 || q.x == 3.0));
			}
		}
		if (lit) {
			rgb = mix(rgb, CREST, 0.6);
		} else if (dark) {
			rgb *= 0.86;
		}
	}
	COLOR = vec4(rgb, 1.0);
}
