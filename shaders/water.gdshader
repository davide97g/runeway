// Lago turchese della caverna: increspature lente, scintille, un po' di luce propria (rimbalza dai cristalli).
shader_type spatial;
render_mode diffuse_lambert_wrap;

uniform vec4 shallow : source_color = vec4(0.25, 0.88, 0.82, 1.0);
uniform vec4 deep : source_color = vec4(0.08, 0.45, 0.6, 1.0);

varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wp.xz;
	float r = sin(p.x * 0.7 + TIME * 1.1 + sin(p.y * 0.45)) * sin(p.y * 0.8 - TIME * 0.8 + sin(p.x * 0.35));
	float r2 = sin(p.x * 2.1 - TIME * 1.7 + p.y * 0.6) * sin(p.y * 1.9 + TIME * 1.3);
	float sp = smoothstep(0.88, 0.98, r2 * 0.6 + r * 0.4);
	ALBEDO = mix(deep.rgb, shallow.rgb, 0.55 + 0.25 * r);
	ROUGHNESS = 0.12;
	SPECULAR = 0.6;
	vec3 wn = normalize(vec3(r * 0.12, 1.0, r2 * 0.12));
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	EMISSION = ALBEDO * 0.28 + vec3(sp) * 0.7;
}
