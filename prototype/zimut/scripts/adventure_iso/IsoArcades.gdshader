shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float motion = 1.0;
uniform bool fire;
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 c = COLOR.rgb;
	float phase = dot(world.xz, vec2(0.73, 0.41));
	float time = TIME * motion;
	// UV.x désigne la matière, UV.y la distance au seuil de la baie.
	if (UV.x > 0.5) {
		float beat = sin(phase + time * (fire ? 2.4 : 0.84) - UV.y * 1.8);
		float light = 0.91 + 0.09 * beat;
		if (fire) {
			float coal = sin(phase * 9.0 + sin(phase * 2.0 + time) - UV.y * 5.0 + time * 3.2);
			light += 0.14 * coal;
			c.g += 0.14 * smoothstep(0.2, 1.0, coal) * c.r;
		}
		c *= light;
	} else {
		// De fines stries suivent la matière des montants.
		c *= 0.97 + 0.03 * sin(phase * 38.0 + 1.5 * sin(world.y * 3.0));
	}
	c *= 1.0 - 0.64 * smoothstep(4.5, 9.0, world.y);
	ALBEDO = OUTPUT_IS_SRGB ? c : pow(max(c, vec3(0.0)), vec3(2.2));
}
