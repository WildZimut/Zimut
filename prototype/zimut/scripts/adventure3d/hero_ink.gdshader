shader_type spatial;
render_mode unshaded, cull_back, specular_disabled;

// The illustrated palette is computed in sRGB for identical bands in
// Compatibility, Mobile and Forward+. GLB vertex colors are linear.
uniform bool pigment_is_srgb = false;
uniform bool use_pigment = true;
uniform vec3 tint_srgb = vec3(1.0);
uniform float ink_strength : hint_range(0.0, 1.0) = 0.55;
// ISO bridge depth override; zero in every other view.
uniform float front_bias = 0.0;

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
	float lit = dot(n, normalize(vec3(-0.45, 0.64, 0.62)));
	float aa = clamp(fwidth(lit) * 0.65, 0.01, 0.055);
	float middle = smoothstep(-0.06-aa, -0.06+aa, lit);
	float highlight = smoothstep(0.43-aa, 0.43+aa, lit);
	vec3 shade = mix(vec3(0.68, 0.61, 0.72), vec3(0.91, 0.84, 0.87), middle);
	shade = mix(shade, vec3(1.045, 1.025, 0.975), highlight);
	vec3 paint = clamp(base * shade, vec3(0.0), vec3(1.0));
	// Tone-on-tone drawn edge. Single pass, no expanded mesh or extra draw.
	float facing = max(dot(n, VIEW), 0.0);
	float edge = (1.0 - smoothstep(0.07, 0.18, facing)) * ink_strength;
	vec3 ink = paint * vec3(0.5, 0.45, 0.55);
	paint = mix(paint, ink, edge);
	ALBEDO = OUTPUT_IS_SRGB ? paint : to_linear(paint);
}
