shader_type spatial;
render_mode unshaded, cull_disabled;

uniform sampler2D paving : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 enamel : source_color;
uniform vec3 metal : source_color;
uniform vec2 center;
uniform bool fire;
uniform float petals;
uniform float motion;
varying vec2 pos;

void vertex() {
	pos = VERTEX.xz - center;
}

// Marqueterie dans la texture du plateau. Les cases de déplacement et de portée
// sont dessinées au-dessus et les ouvertures de la salle restent découpées.
void fragment() {
	vec3 base = texture(paving, UV).rgb;
	vec2 p = pos / center;
	float r = length(p);
	float aa = max(fwidth(r), 0.001);
	float a = atan(p.y, p.x + 0.00001);
	float wave = cos(a * petals);
	float edge = smoothstep(0.52, 1.12, r);
	// Rosace à feuilles lancéolées ou roue de forge à dents anguleuses.
	float lobe = fire ? abs(fract(a * petals / 6.2831853) - 0.5) * 2.0 : 0.5 + 0.5 * wave;
	float leaf = abs(r - 0.41) + 0.145 * lobe;
	float groove = min(abs(leaf - 0.123), abs(abs(r - 0.598) - 0.021));
	float line = 1.0 - smoothstep(0.004, 0.006 + aa, groove);
	float bevel = 1.0 - smoothstep(0.010, 0.014 + aa, groove);
	float inset = 1.0 - smoothstep(0.10, 0.12, leaf);
	vec3 col = mix(base, base * (0.66 + enamel * 0.54), inset);
	col *= 1.0 - bevel * 0.22;
	col = mix(col, metal * (0.80 + 0.15 * sin(a * 2.0)), line * 0.32);
	// Lumière rasante sur le pourtour uniquement, fixe en mode Économie.
	float glow = 0.84 + 0.16 * sin(TIME * motion + 3.0 * a);
	col = col * (1.0 - 0.19 * edge) + enamel * edge * glow * 0.105;
	ALBEDO = col;
}
