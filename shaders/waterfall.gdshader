// Cascata giocattolo: strisce chiare che scendono, un po' di luce propria.
shader_type spatial;
render_mode diffuse_lambert_wrap, shadows_disabled;

varying vec3 lp;

void vertex() {
	lp = VERTEX;
}

void fragment() {
	float s = fract(lp.y * 0.45 + TIME * 1.4 + sin(lp.x * 2.7) * 0.25);
	float st = smoothstep(0.0, 0.12, s) * smoothstep(0.55, 0.35, s);
	vec3 c = mix(vec3(0.45, 0.82, 1.0), vec3(0.95, 1.0, 1.0), st * 0.85);
	ALBEDO = c;
	ROUGHNESS = 0.25;
	SPECULAR = 0.5;
	EMISSION = c * 0.35;
}
