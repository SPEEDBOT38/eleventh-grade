shader_type canvas_item;
// Global comic post-process. One full-screen ColorRect on CanvasLayer 50 (see scripts/autoload/post.gd).
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear;
uniform float aberration = 0.3;      // logical px of CMY misregistration (radial + slight horizontal)
uniform float grain = 0.03;          // paper grain amount
uniform float vignette = 0.3;
uniform vec3 vignette_col = vec3(0.09, 0.07, 0.12);
uniform float halftone = 0.3;        // strength of dark-tone halftone dots
uniform float ht_cell = 3.4;         // dot cell in logical px
uniform int tone = 0;                // 0 comedy/none, 1 myth, 2 fear, 3 flashback
uniform int split = 0;               // 1 = preview: tone chosen by screen quarter
uniform int impact = 0;              // 0 off, 1 silhouette frame, 2 inverted frame
uniform vec4 impact_col : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 ink_col : source_color = vec4(0.09, 0.07, 0.12, 1.0);
uniform float impact_thresh = 0.9;   // luminance above this = "paper" (becomes flat colour)

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

float lum(vec3 c) {
	return dot(c, vec3(0.299, 0.587, 0.114));
}

vec3 apply_tone(vec3 c, int tn, out float ht_mul, out float vig_mul) {
	ht_mul = 1.0;
	vig_mul = 1.0;
	float l = lum(c);
	if (tn == 1) { // myth: slight desaturate, indigo shadows, gold highlights
		c = mix(vec3(l), c, 0.82);
		c = mix(c, vec3(0.17, 0.14, 0.38), (1.0 - smoothstep(0.0, 0.5, l)) * 0.4);
		c = mix(c, c * vec3(1.1, 0.98, 0.78), smoothstep(0.55, 1.0, l) * 0.7);
		vig_mul = 1.3;
	} else if (tn == 2) { // fear: red-black push
		c = mix(vec3(l), c, 0.45);
		c = c * vec3(1.25, 0.5, 0.5);
		c = c * c * 1.15;
		c = mix(c, vec3(0.08, 0.0, 0.02), (1.0 - smoothstep(0.0, 0.5, l)) * 0.6);
		vig_mul = 2.2;
		ht_mul = 1.4;
	} else if (tn == 3) { // flashback: sepia + stronger halftone
		vec3 sep = vec3(l) * vec3(1.12, 0.92, 0.68) + vec3(0.04, 0.02, -0.02);
		c = mix(c, sep, 0.9);
		ht_mul = 2.2;
		vig_mul = 1.4;
	}
	return clamp(c, 0.0, 1.0);
}

void fragment() {
	vec2 suv = SCREEN_UV;
	float ps = min(1.0 / (SCREEN_PIXEL_SIZE.x * 640.0), 1.0 / (SCREEN_PIXEL_SIZE.y * 360.0)); // device px per logical px
	vec3 base = texture(screen_tex, suv).rgb;

	if (impact > 0) {
		float l = lum(base);
		bool paper = l > impact_thresh;
		if (impact == 2) paper = !paper;
		COLOR = vec4(paper ? impact_col.rgb : ink_col.rgb, 1.0);
	} else {
		vec2 d = UV - 0.5;
		vec2 o = (vec2(0.6, 0.0) + d * 2.0) * aberration * ps * SCREEN_PIXEL_SIZE;
		vec3 c = vec3(texture(screen_tex, suv + o).r, base.g, texture(screen_tex, suv - o).b);

		int tn = tone;
		if (split == 1) tn = clamp(int(UV.x * 4.0), 0, 3);
		float htm; float vgm;
		c = apply_tone(c, tn, htm, vgm);

		// halftone only in dark tones; rotated 30 deg grid, scales with resolution
		float cell = ht_cell * ps;
		vec2 fc = FRAGCOORD.xy;
		float ca = 0.5236; // 30deg
		vec2 q = vec2(cos(ca) * fc.x + sin(ca) * fc.y, -sin(ca) * fc.x + cos(ca) * fc.y) / cell;
		float dd = length(fract(q) - 0.5);
		float dark = 1.0 - smoothstep(0.05, 0.5, lum(c));
		float rad = dark * 0.55;
		float aa = 0.6 / cell + 0.04;
		float dots = smoothstep(rad + aa, rad - aa, dd);
		c = mix(c, c * 0.5 + vec3(0.02, 0.01, 0.03), dots * halftone * htm * step(0.02, dark));

		// paper grain, boils on twos
		float gt = floor(TIME * 12.0);
		float n = hash(floor(fc / max(ps, 1.0)) + gt * 7.31) - 0.5;
		c += n * grain;

		// vignette
		float v = smoothstep(0.35, 0.95, length(d * vec2(1.0, 1.15)) * 1.25);
		c = mix(c, vignette_col, clamp(v * vignette * vgm, 0.0, 0.85));
		COLOR = vec4(clamp(c, 0.0, 1.0), 1.0);
	}
}
