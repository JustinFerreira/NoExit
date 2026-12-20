// An office computer screen, drawn in the shader (no textures): what's on it
// depends on `mode`. Each screen is shifted in time by where it stands, so
// screens showing the same thing don't move in step.
shader_type spatial;

uniform int mode = 0;   // 0 screensaver, 1 working, 2 pong, 3 solitaire
uniform float energy = 1.6;

float hash(float n) { return fract(sin(n) * 43758.5453); }
// 0..L..0 back and forth
float tri(float x, float l) { return l - abs(mod(x, 2.0 * l) - l); }
float box(vec2 p, vec2 lo, vec2 hi) {
	return step(lo.x, p.x) * step(lo.y, p.y) * step(p.x, hi.x) * step(p.y, hi.y);
}

vec3 screensaver(vec2 p, float t) {
	// a logo bouncing round the screen, changing colour at each wall
	vec2 size = vec2(0.9, 0.5);
	vec2 span = vec2(4.0, 3.0) - size;
	vec2 run = t * vec2(0.55, 0.4);
	vec2 at = vec2(tri(run.x, span.x), tri(run.y, span.y));
	float hits = floor(run.x / span.x) + floor(run.y / span.y);
	vec3 hue = 0.5 + 0.5 * cos(6.2831 * (hash(hits) + vec3(0.0, 0.33, 0.67)));
	vec2 q = p - at;
	float logo = box(q, vec2(0.0), size);
	float letters = box(q, vec2(0.12, 0.17), size - vec2(0.12, 0.17))
			* step(0.5, fract(q.x * 6.0));
	vec3 col = vec3(0.01, 0.01, 0.03);
	col = mix(col, hue * 0.9, logo);
	return mix(col, hue * 0.25, letters);
}

vec3 working(vec2 p, float t, float seed) {
	vec3 col = vec3(0.08, 0.32, 0.42);                                    // desktop
	float win = box(p, vec2(0.15), vec2(3.85, 2.85));
	col = mix(col, vec3(0.92), win);
	col = mix(col, vec3(0.12, 0.25, 0.62), box(p, vec2(0.15), vec2(3.85, 0.4)));  // title bar
	if (seed > 0.5) {
		// spreadsheet: a grid with figures in it, one cell filling at a time
		vec2 cell = (p - vec2(0.3, 0.55)) / vec2(0.6, 0.18);
		vec2 id = floor(cell);
		vec2 f = fract(cell);
		float inside = box(p, vec2(0.3, 0.55), vec2(3.7, 2.7));
		float grid = inside * (step(f.x, 0.04) + step(f.y, 0.08));
		float filled = step(id.y * 6.0 + id.x, mod(t * 2.0, 72.0));
		float figure = inside * filled * box(f, vec2(0.12, 0.3), vec2(0.15 + 0.7 * hash(dot(id, vec2(7.0, 13.0)) + seed), 0.7));
		col = mix(col, vec3(0.7), grid);
		col = mix(col, vec3(0.15), figure);
		col = mix(col, vec3(0.75, 0.85, 1.0), inside * step(id.y, 0.0));   // header row
	} else {
		// a letter being typed, line by line, with a blinking cursor
		float row = floor((p.y - 0.6) / 0.17);
		float typed = mod(t * 1.2, 15.0);
		float len = 0.6 + 2.6 * hash(row * 3.1 + seed * 50.0);
		len = row < floor(typed) ? len : (row == floor(typed) ? len * fract(typed) : 0.0);
		float y = fract((p.y - 0.6) / 0.17);
		float line = box(p, vec2(0.45, 0.6), vec2(0.45 + len, 2.7)) * step(0.35, y) * step(y, 0.65)
				* step(0.25, fract(p.x * 5.0 + hash(row)));
		float cursor = box(p, vec2(0.45 + len, 0.6), vec2(0.48 + len, 2.7)) * step(row, floor(typed))
				* step(floor(typed), row) * step(0.2, y) * step(y, 0.8) * step(0.5, fract(t * 1.5));
		col = mix(col, vec3(0.2), max(line, cursor));
	}
	return col;
}

vec3 pong(vec2 p, float t) {
	vec2 ball = vec2(0.3 + tri(t * 1.6, 3.4), 0.1 + tri(t * 1.13, 2.75));
	float lag = 0.25;
	float left = clamp(0.1 + tri((t - lag) * 1.13, 2.75), 0.35, 2.65);
	float right = clamp(0.1 + tri((t - lag * 0.6) * 1.13, 2.75), 0.35, 2.65);
	float on = box(p, ball - 0.06, ball + 0.06);
	on += box(p, vec2(0.15, left - 0.32), vec2(0.25, left + 0.32));
	on += box(p, vec2(3.75, right - 0.32), vec2(3.85, right + 0.32));
	on += box(p, vec2(1.98, 0.0), vec2(2.02, 3.0)) * step(0.5, fract(p.y * 5.0));
	float score = floor(mod(t / 7.0, 9.0));
	on += box(p, vec2(1.3, 0.15), vec2(1.3 + 0.08 * score, 0.3)) * step(0.4, fract(p.x / 0.08));
	on += box(p, vec2(2.4, 0.15), vec2(2.4 + 0.08 * floor(score * 0.7), 0.3)) * step(0.4, fract(p.x / 0.08));
	return mix(vec3(0.0), vec3(0.85), clamp(on, 0.0, 1.0));
}

vec3 card(vec2 q, float face, float red) {
	// q: 0..1 across the card
	vec3 back = vec3(0.12, 0.2, 0.6) * (0.8 + 0.2 * step(0.5, fract((q.x + q.y) * 6.0)));
	vec3 front = vec3(0.95);
	float pip = box(q, vec2(0.12, 0.08), vec2(0.32, 0.22));
	front = mix(front, red > 0.5 ? vec3(0.8, 0.1, 0.1) : vec3(0.05), pip);
	vec3 c = mix(back, front, face);
	float edge = 1.0 - box(q, vec2(0.04), vec2(0.96));
	return mix(c, vec3(0.25), edge);
}

vec3 solitaire(vec2 p, float t, float seed) {
	vec3 col = vec3(0.04, 0.38, 0.14);
	vec2 size = vec2(0.42, 0.6);
	// stock and the four foundations along the top
	for (int i = 0; i < 7; i++) {
		if (i == 1 || i == 2) continue;
		vec2 at = vec2(0.25 + float(i) * 0.52, 0.15);
		float in_card = box(p, at, at + size);
		if (in_card > 0.0) {
			if (i == 0) col = card((p - at) / size, 0.0, 0.0);
			else col = mix(vec3(0.03, 0.3, 0.1), card((p - at) / size, 1.0, float(i % 2)), step(float(i - 3), floor(mod(t / 9.0, 5.0))));
		}
	}
	// seven columns: face-down cards, then face-up ones fanned below
	for (int c = 0; c < 7; c++) {
		float down = float(c);
		float up = 1.0 + floor(hash(float(c) + seed * 9.0) * 4.0);
		for (int k = 0; k < 11; k++) {
			float fk = float(k);
			if (fk >= down + up) break;
			vec2 at = vec2(0.25 + float(c) * 0.52, 0.95 + (fk < down ? fk * 0.07 : down * 0.07 + (fk - down) * 0.16));
			if (box(p, at, at + size) > 0.0)
				col = card((p - at) / size, step(down, fk), hash(fk + float(c) * 11.0 + seed));
		}
	}
	// a card being dragged up to a foundation every few seconds
	float m = fract(t / 4.5);
	vec2 from = vec2(0.25 + floor(hash(floor(t / 4.5) + seed) * 7.0) * 0.52, 1.9);
	vec2 to = vec2(0.25 + 3.0 * 0.52, 0.15);
	vec2 at = mix(from, to, smoothstep(0.2, 0.7, m));
	if (m < 0.75 && box(p, at, at + size) > 0.0)
		col = card((p - at) / size, 1.0, 1.0);
	return col;
}

void fragment() {
	vec2 p = UV * vec2(4.0, 3.0);
	float seed = hash(dot(NODE_POSITION_WORLD.xz, vec2(12.9898, 78.233)));
	float t = TIME + seed * 100.0;
	vec3 col;
	if (mode == 0) col = screensaver(p, t);
	else if (mode == 1) col = working(p, t, seed);
	else if (mode == 2) col = pong(p, t);
	else col = solitaire(p, t, seed);
	col *= 0.92 + 0.08 * sin(UV.y * 600.0);   // scanlines
	ALBEDO = vec3(0.0);
	ROUGHNESS = 0.9;
	SPECULAR = 0.0;
	EMISSION = col * energy;
}
