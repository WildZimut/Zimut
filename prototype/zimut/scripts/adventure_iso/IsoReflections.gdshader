shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
uniform bool fire;
varying float phase;
void vertex() {
	phase = dot(VERTEX.xz, vec2(0.72, 0.39));
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float t = TIME * (fire ? 2.6 : 0.83);
	float pulse = 0.78 + 0.13 * sin(phase + t) + 0.09 * sin(phase * 1.7 + 2.4 * t);
	float falloff = max(0.0, 1.0 - dot(p, p));
	ALBEDO = OUTPUT_IS_SRGB ? COLOR.rgb : pow(COLOR.rgb, vec3(2.2));
	ALPHA = falloff * falloff * pulse * 0.46;
}
