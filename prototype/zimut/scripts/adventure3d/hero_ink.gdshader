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
	float middle = smoothstep(-0.06-aa, -0.06+aa, lit);
	float highlight = smoothstep(0.43-aa, 0.43+aa, lit);
	vec3 shade = mix(vec3(0.68, 0.62, 0.76), vec3(0.90, 0.83, 0.89), middle);
	shade = mix(shade, vec3(1.04, 1.015, 0.98), highlight);
	// Conserver les plans dans les tons clairs et un reflet chaud au sol.
	vec3 soft = mix(vec3(0.56,0.45,0.61),vec3(1.16,1.10,1.02),lit*0.5+0.5);
	shade = mix(shade, soft, 0.57);
	vec3 paint = clamp(base * shade, vec3(0.0), vec3(1.0));
	// Tone-on-tone drawn edge. Single pass, no expanded mesh or extra draw.
	float facing = max(dot(n, VIEW), 0.0);
	// Le métal capte une bande claire et un reflet froid sur les biseaux.
	float metal = 1.0 - COLOR.a;
	float glint = dot(n, vec3(-0.253, 0.431, 0.866));
	float band = smoothstep(0.79-aa,0.84+aa,glint);
	float sky = smoothstep(0.18,0.84,n.y);
	float rim = (1.0-smoothstep(0.14,0.50,facing))*sky;
	paint *= 0.94 + 0.085 * sky + 0.065 * lit;
	paint += vec3(0.053,0.031,0.024)*max(0.0,-n.y);
	paint += vec3(0.78,0.88,1.0) * (rim * 0.125 + metal * (0.075 * sky + 0.175 * band));
	float edge = (1.0 - smoothstep(0.09, 0.24, facing)) * ink_strength;
	vec3 ink = paint * vec3(0.5, 0.45, 0.55);
	paint = clamp(mix(paint, ink, edge), vec3(0.0), vec3(1.0));
	if (atelier) {
		// Réserver le reflet le plus vif aux biseaux métalliques. Ombre
		// pourpre côté opposé et lumière renvoyée par le sol sous le menton.
		float key = dot(n, vec3(-0.548, 0.626, 0.555));
		float value = 0.78 * smoothstep(-0.61, 0.96, key)
			+ 0.22 * smoothstep(0.20-aa, 0.20+aa, key);
		vec3 light_color = mix(vec3(0.51,0.406,0.55),vec3(1.16,1.10,1.053),value);
		float sheen = smoothstep(0.91,0.99,glint);
		float reflected = smoothstep(0.42,0.91,dot(n,vec3(0.856,0.41,-0.295)));
		vec3 enamel = vec3(0.79,0.88,1.0) * (0.32*sheen+0.12*sky+0.044*band);
		paint = base*light_color + vec3(0.09,0.051,0.044)*max(0.0,-n.y);
		paint += metal*enamel + vec3(1.0,0.82,0.66)*(0.109*rim+0.18*reflected+0.036*sheen);
		paint = mix(paint,base,0.58*(1.0-smoothstep(0.0,0.35,ink_strength)));
		paint = clamp(paint*(1.0-0.42*edge),vec3(0.0),vec3(1.0));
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
