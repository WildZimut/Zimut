shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

global uniform float iso_arena_on;
uniform sampler2D clouds : repeat_enable, filter_linear_mipmap;
uniform bool volcanic;
varying float seed;

void vertex() {
	seed = fract(dot(MODEL_MATRIX[3].xz, vec2(0.135, 0.317)));
	float height = 1.0 - UV.y;
	VERTEX.x += height * (0.12 + 0.09 * sin(1.3 * TIME + seed * 20.0 + height * 3.0));
}

void fragment() {
	vec2 p = vec2(UV.x - 0.5, 1.0 - UV.y);
	float t = TIME * (volcanic ? 0.27 : 0.16);
	vec2 field = vec2(p.x, (p.y - t) * 1.4) + seed;
	float n = texture(clouds, field * 0.55).r * 0.64 + texture(clouds, field + vec2(0.1 * t, 0.0)).r * 0.36;
	float veil = 1.0 - smoothstep(0.04, 0.26 + 0.21 * p.y, abs(p.x + (n - 0.5) * 0.26));
	veil *= smoothstep(0.02, 0.24, p.y) * (1.0 - smoothstep(0.34, 1.0, p.y));
	veil *= smoothstep(0.26, 0.78, n) * (volcanic ? 0.68 : 0.32);
	vec3 mist = volcanic ? mix(vec3(0.95, 0.27, 0.045), vec3(0.24, 0.18, 0.24), smoothstep(0.04, 0.58, p.y)) : vec3(0.72, 0.98, 0.95);
	// Une étincelle par strate, avec une dérive différente à chaque passage.
	vec2 s = vec2(p.x * 3.0, (p.y - t * 1.7) * 3.0 + seed);
	float h = fract(sin(dot(floor(s), vec2(17.23, 8.31)) + seed) * 125.34);
	vec2 d = fract(s) - vec2(0.5 + 0.31 * sin(6.28 * h + t * 3.0), 0.2 + 0.6 * h);
	float spark = (1.0 - smoothstep(0.025, 0.13, length(d))) * smoothstep(0.03, 0.15, p.y)
			* (1.0 - smoothstep(0.6, 0.94, p.y)) * (1.0 - smoothstep(0.3, 0.48, abs(p.x)));
	ALBEDO = mix(mist, volcanic ? vec3(1.0, 0.78, 0.22) : vec3(0.96, 1.0, 0.54), spark);
	ALPHA = max(veil, spark) * (1.0 - clamp(iso_arena_on, 0.0, 1.0));
}
