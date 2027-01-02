shader_type spatial;
render_mode unshaded, cull_back, specular_disabled;

// The illustrated palette is computed in sRGB for identical bands in
// Compatibility, Mobile and Forward+. GLB vertex colors are linear.
uniform bool atelier = false;
uniform bool pigment_is_srgb = false;
uniform bool use_pigment = true;
uniform vec3 tint_srgb = vec3(1.0);
uniform float ink_strength : hint_range(0.0, 1.0) = 0.55;
// ISO bridge depth override; zero in every other view.
uniform float front_bias = 0.0;
uniform bool sylve_light = false;
// Les surfaces non équipées gardent une intensité nulle.
uniform vec4 inlay = vec4(0.0);
uniform vec4 heraldry = vec4(0.0);
global uniform float iso_day_phase;

vec3 to_srgb(vec3 rgb) {
	return mix(12.92 * rgb, 1.055 * pow(max(rgb, vec3(0.0)), vec3(1.0 / 2.4)) - 0.055,
		step(vec3(0.0031308), rgb));
}

vec3 to_linear(vec3 rgb) {
	return mix(rgb / 12.92, pow((rgb + 0.055) / 1.055, vec3(2.4)),
		step(vec3(0.04045), rgb));
}

void vertex() {
	// Always write POSITION (including at rest) for mobile compatibility.
	vec4 vp = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vp.z += front_bias;
	POSITION = PROJECTION_MATRIX * vp;
}

void fragment() {
	vec3 base = pigment_is_srgb ? COLOR.rgb : to_srgb(COLOR.rgb);
	base = (use_pigment ? base : vec3(1.0)) * tint_srgb;
	vec3 n = normalize(NORMAL);
	// A stable, camera-relative illustration key: no per-light band popping.
	// Use a small derivative-aware transition to avoid shimmering on mobile.
	float lit = dot(n, normalize(vec3(-0.44, 0.55, 0.71)));
	float aa = clamp(fwidth(lit) * 0.65, 0.069, 0.135);
	float facing = max(dot(n, VIEW), 0.0);
	float metal = 1.0 - COLOR.a;
	float glint = dot(n, vec3(-0.253, 0.431, 0.866));
	float sky = smoothstep(0.18,0.84,n.y);
	float rim = (1.0-smoothstep(0.14,0.50,facing))*sky;
	vec3 paint;
	if (!atelier) {
		float middle = smoothstep(-0.06-aa, -0.06+aa, lit);
		float highlight = smoothstep(0.43-aa, 0.43+aa, lit);
		vec3 shade = mix(vec3(0.68, 0.62, 0.76), vec3(0.90, 0.83, 0.89), middle);
		shade = mix(shade, vec3(1.04, 1.015, 0.98), highlight);
		// Conserver les plans dans les tons clairs et un reflet chaud au sol.
		vec3 soft = mix(vec3(0.56,0.45,0.61),vec3(1.16,1.10,1.02),lit*0.5+0.5);
		shade = mix(shade, soft, 0.57);
		paint = clamp(base * shade, vec3(0.0), vec3(1.0));
		// Tone-on-tone drawn edge. Single pass, no expanded mesh or extra draw.
		// Le métal capte une bande claire et un reflet froid sur les biseaux.
		float band = smoothstep(0.79-aa,0.84+aa,glint);
		paint *= 0.94 + 0.085 * sky + 0.065 * lit;
		paint += vec3(0.053,0.031,0.024)*max(0.0,-n.y);
		paint += vec3(0.78,0.88,1.0) * (rim * 0.125 + metal * (0.075 * sky + 0.175 * band));
		float edge = (1.0 - smoothstep(0.09, 0.24, facing)) * ink_strength;
		vec3 ink = paint * vec3(0.5, 0.45, 0.55);
		paint = clamp(mix(paint, ink, edge), vec3(0.0), vec3(1.0));
	} else {
		// Aplats à seuils amortis. Face chaude, demi-teinte prune et reflet
		// bleu sur le bord opposé. Conserver les pigments sombres des cils.
		float key = dot(n, vec3(-0.49, 0.57, 0.66));
		float lit_plane = smoothstep(0.13-aa, 0.22+aa, key);
		float key_value = 0.52 * smoothstep(-0.70, 0.98, key) + 0.48 * lit_plane;
		vec3 shadow = base * vec3(0.56, 0.43, 0.65) + vec3(0.021, 0.014, 0.049);
		vec3 sun = base * vec3(1.115, 1.074, 1.00);
		paint = mix(shadow, sun, key_value);
		// Réserver le reflet pour les arêtes. Les creux restent plus froids.
		float value = dot(base, vec3(0.24,0.64,0.12));
		float chroma = max(base.r,max(base.g,base.b)) - min(base.r,min(base.g,base.b));
		float enamel = smoothstep(0.12,0.49,chroma) * smoothstep(0.15,0.56,value);
		paint *= mix(vec3(0.92,0.98,1.04),vec3(1.0),key_value);
		paint += vec3(0.050,0.028,0.004) * smoothstep(0.68-aa,0.82+aa,key) * (1.0-value);
		paint = mix(paint,heraldry.rgb * (0.50+key_value*0.60),heraldry.a*enamel);
		float bounce = max(-n.y,0.0) * (1.0-key_value);
		paint += vec3(0.126, 0.058, 0.044) * bounce;
		// Deux reflets de largeur distincte, réservés aux pièces métalliques.
		float cut = smoothstep(0.92-aa*0.36, 0.975+aa*0.24, glint);
		float stripe = 1.0 - smoothstep(0.025,0.084+aa,abs(glint-0.60));
		paint += metal * (vec3(0.37,0.407,0.46)*cut + vec3(0.09,0.14,0.21)*stripe + 0.07*sky);
		float backlight = smoothstep(0.54,0.95,dot(n,vec3(0.877,0.476,-0.063)));
		paint += vec3(0.29,0.30,0.35)*backlight + vec3(0.19,0.133,0.064)*rim;
		// La rareté accroche les biseaux et les sertissages, sans pulsation.
		float bevel = (1.0-smoothstep(0.24,0.68,facing))*smoothstep(0.04,0.29,facing);
		float polish = max(0.48*bevel,metal*(0.39*cut+0.46*stripe));
		paint += inlay.rgb * inlay.a * (polish+0.15*sky+0.12*enamel);
		// Le regard garde ses points blancs quelle que soit l'inclinaison.
		paint = mix(paint,base,0.76*(1.0-smoothstep(0.0,0.35,ink_strength)));
		float stroke = mix(0.43,0.26,key_value);
		float contour = 1.0-smoothstep(0.07,stroke+aa*0.44,facing);
		vec3 outline = vec3(0.063,0.035,0.102)+base*vec3(0.108,0.056,0.104);
		paint = mix(paint,outline,clamp(contour*ink_strength*1.42,0.0,1.0));
		paint = clamp(paint,vec3(0.0),vec3(1.0));
	}
	// Seules les copies de matériaux du héros en exploration activent ce reflet.
	if (sylve_light) {
		float night = smoothstep(0.70, 0.84, iso_day_phase) * (1.0 - smoothstep(0.88, 0.99, iso_day_phase));
		float rain = smoothstep(0.61, 0.95, sin(TIME * 0.172 - 1.0));
		float cool = max(night, rain * 0.56);
		vec3 reflected_sky = mix(vec3(1.0, 0.81, 0.42), vec3(0.44, 0.76, 1.0), cool);
		paint *= mix(vec3(1.0), vec3(0.88, 0.93, 1.02), cool);
		paint = min(vec3(1.0), paint + reflected_sky * rim * 0.105 * ink_strength);
	}
	ALBEDO = OUTPUT_IS_SRGB ? paint : to_linear(paint);
}
