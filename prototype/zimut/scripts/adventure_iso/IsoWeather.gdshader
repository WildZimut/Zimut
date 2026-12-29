shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

// Une nappe centrée sur l'explorateur. Les particules restent dans le
// repère du monde et ne bouclent qu'en dehors du champ rapproché.
uniform bool volcanic;
global uniform float iso_day_phase;
global uniform float iso_arena_on;
uniform vec3 origin;
uniform float age = 10.0;
varying vec4 tint;
varying flat int kind;
varying float wing;

void vertex() {
	float id = float(INSTANCE_ID);
	float seed = fract(id * 0.618034 + 0.14);
	vec2 rnd = fract(vec2(id * 0.323, id * 0.711) + vec2(seed, seed * seed));
	float gust = smoothstep(0.61, 0.95, sin(TIME * 0.172 - 1.0));
	float night = smoothstep(0.70, 0.84, iso_day_phase) * (1.0 - smoothstep(0.88, 0.99, iso_day_phase));
	vec2 center = MODEL_MATRIX[3].xz;
	vec2 xz = rnd * 32.0;
	float y = 0.0;
	vec2 scale = vec2(1.0);
	float lean = 0.0;
	wing = sin(TIME * (15.0 + 5.0 * seed) + id);
	kind = 0;
	if (id < 8.0) {
		// Petite envolée déclenchée par le passage à proximité d'un arbre
		// ou projections balistiques au bord d'une coulée.
		float t = max(0.0, age - 0.34 * seed);
		vec3 pos = origin;
		if (volcanic) {
			pos.xz += (rnd - 0.5) * 2.4 * t;
			pos.y += t * (4.8 + 4.0 * seed - 6.4 * t);
			scale = vec2(0.075, 0.14) * (1.0 + seed);
			tint = vec4(1.0, 0.38 + seed * 0.55, 0.035, smoothstep(0.1, 0.5, pos.y));
		} else {
			kind = 1;
			// Les oiseaux s'écartent en éventail puis planent.
			float glide = smoothstep(0.75, 1.55, t);
			wing = mix(wing, 0.24 + 0.09 * sin(t * 3.0 + id), glide);
			pos.xz += vec2(1.0, -0.75) * t * (2.1 + seed) + (rnd - 0.5) * (0.65 + t * 1.8);
			pos.y += 1.3 + (1.0 - exp(-t * 1.45)) * (2.5 + seed) + 0.11 * wing;
			scale = vec2(0.65, 0.39);
			tint = vec4(0.105, 0.13, 0.18, smoothstep(0.0, 0.22, t) * (1.0 - smoothstep(1.2, 2.5, t)));
		}
		xz = pos.xz;
		y = pos.y;
	} else {
		float cycle = fract(TIME * (volcanic ? 0.33 : 1.78) + seed);
		if (id < 27.0) {
			// Papillons ou lucioles. Au Brasier, braises emportées par les rafales.
			xz += vec2(sin(id + TIME * 0.85), cos(2.0 * id + TIME * 0.55)) * 1.4;
			y = 1.02 + 0.47 * sin(TIME * 1.8 + id);
			scale = vec2(0.25, 0.21);
			kind = volcanic || seed > 0.5 ? 2 : 3;
			tint = volcanic ? vec4(1.0, 0.41, 0.05, 0.88) : vec4(1.0, 0.96, 0.36, 0.94);
			if (kind == 2) {
				// Les lucioles battent chacune à leur rythme. Le halo s'élargit
				// légèrement entre deux éclats sans éclairage supplémentaire.
				float pulse = sin(TIME * (volcanic ? 3.2 : 1.75 + seed * 1.56) + id);
				tint.a *= 0.68 + 0.32 * pulse;
				if (!volcanic) {
					scale *= 1.58 + 0.22 * pulse;
					tint.rgb = mix(vec3(0.75, 1.0, 0.43), vec3(1.0, 0.83, 0.21), seed);
				}
				if (volcanic) { y += cycle * 2.0; tint.a *= sin(cycle * PI); }
			} else {
				// Deux couleurs franches. Éviter les tons gris entre orange et bleu.
				tint.rgb = seed < 0.25 ? vec3(0.28, 0.82, 0.98) : vec3(1.0, 0.64, 0.20);
				scale *= 1.18;
				lean = 0.16 * sin(TIME * 1.75 + id);
			}
		} else if (id < 32.0 && !volcanic) {
			kind = 4;
			xz.x += 2.0 * sin(TIME * 0.19 + id);
			y = 3.7;
			scale = vec2(2.25, 9.0);
			lean = -0.39;
			tint = vec4(1.0, 0.96, 0.65, 0.115 * (1.0 - gust));
		} else {
			// Pluie passagère ou pluie de cendres.
			xz.x += TIME * (volcanic ? 2.7 : 1.4);
			y = (1.0 - cycle) * 7.0;
			scale = volcanic ? vec2(0.07, 0.09) : vec2(0.038, 0.62);
			lean = volcanic ? -1.2 : -0.2;
			tint = volcanic ? vec4(0.91, 0.78, 0.61, 0.56) : vec4(0.74, 0.93, 1.0, 0.48);
			tint.a *= gust * sin(PI * cycle);
		}
		vec2 local = mod(xz - center + 16.0, vec2(32.0)) - 16.0;
		tint.a *= 1.0 - smoothstep(12.0, 16.0, max(abs(local.x), abs(local.y)));
		// Un papillon s'écarte et prend de la hauteur à l'approche du héros.
		// Les lucioles restent groupées, même quand le joueur s'arrête.
		if (!volcanic && kind == 3) {
			float near_hero = 1.0 - smoothstep(0.0, 3.4, length(local));
			y += 1.15 * near_hero;
			local += near_hero * (local + vec2(0.27, -0.13)) * 0.86;
		}
		xz = center + local;
	}
	if (!volcanic) {
		if (kind == 2) { tint.a *= night * (1.0 - 0.55 * gust); }
		if (kind == 1 || kind == 3 || kind == 4) { tint.a *= 1.0 - night; }
		if (kind == 3) { tint.a *= 1.0 - gust; }
		tint.a *= 1.0 - iso_arena_on;
	}
	vec2 p = VERTEX.xy * scale;
	p.x += p.y * lean;
	if (tint.a < 0.003) { p = vec2(0.0); }
	vec3 world = vec3(xz.x, y, xz.y) + INV_VIEW_MATRIX[0].xyz * p.x + INV_VIEW_MATRIX[1].xyz * p.y;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.0);
}

void fragment() {
	vec2 p = abs(UV - 0.5) * 2.0;
	vec3 color = tint.rgb;
	float radius = length(p);
	float alpha = 1.0 - smoothstep(0.25, 1.0, radius);
	if (kind == 1) {
		float arc = (UV.y - 0.56) * 2.0 + p.x * 0.75 * wing + sin(PI * p.x) * 0.26;
		alpha = 1.0 - smoothstep(0.02, 0.22 - 0.17 * p.x, abs(arc));
	} else if (kind == 2) {
		if (volcanic) {
			alpha *= alpha;
		} else {
			float core = 1.0 - smoothstep(0.09, 0.32, radius);
			alpha = max(core, 0.38 * alpha * alpha);
			color = mix(color, vec3(1.0, 1.0, 0.83), core);
		}
	} else if (kind == 3) {
		// Aile antérieure élancée et aile postérieure plus ronde.
		float v = UV.y * 2.0 - 1.0;
		float span = 0.67 + 0.29 * wing;
		float x = p.x / span;
		float front = length(vec2((x - 0.47 + v * 0.19) * 2.12, (v + 0.29) * 1.92));
		float back = length(vec2((x - 0.37) * 2.77, (v - 0.34) * 2.48));
		float wings = min(front, back);
		float body = 1.0 - smoothstep(0.52, 1.0, length(vec2(p.x * 9.0, v * 1.54)));
		alpha = max(body, 1.0 - smoothstep(0.76, 1.0, wings));
		color = mix(color, vec3(1.0, 0.98, 0.71), 0.48 * (1.0 - smoothstep(0.15, 0.46, front)));
		color = mix(color, vec3(0.17, 0.13, 0.24), max(body, 0.76 * smoothstep(0.63, 0.88, wings)));
	} else if (kind == 4) {
		alpha = (1.0 - smoothstep(0.04, 0.96, p.x)) * (1.0 - p.y * p.y);
	}
	ALBEDO = color;
	ALPHA = alpha * tint.a;
}
