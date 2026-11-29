// Strato dei personaggi (960x540, sfondo trasparente): contorno colorato (tinta più scura del pezzo accanto,
// mai nero) spesso un pixel del mondo, e colori ridotti a pochi toni per restare pixel art.
shader_type canvas_item;

uniform float levels = 14.0;
uniform float outline = 1.0;

vec3 deep(vec3 c) {
	// più scuro e un po' più saturo, verso il blu-viola nelle ombre
	return clamp(c * vec3(0.5, 0.48, 0.62) + vec3(0.02, 0.02, 0.06), 0.0, 1.0);
}

void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE;
	vec4 c = texture(TEXTURE, UV);
	if (c.a < 0.5) {
		if (outline <= 0.0) discard;
		vec4 best = vec4(0.0);
		for (int i = 1; i <= 2; i++) {
			vec4 n1 = texture(TEXTURE, UV + vec2(px.x * float(i), 0.0));
			vec4 n2 = texture(TEXTURE, UV - vec2(px.x * float(i), 0.0));
			vec4 n3 = texture(TEXTURE, UV + vec2(0.0, px.y * float(i)));
			vec4 n4 = texture(TEXTURE, UV - vec2(0.0, px.y * float(i)));
			if (n1.a > 0.5) best = n1;
			if (n2.a > 0.5) best = n2;
			if (n3.a > 0.5) best = n3;
			if (n4.a > 0.5) best = n4;
		}
		if (best.a < 0.5) discard;
		COLOR = vec4(deep(best.rgb), 1.0);
	} else {
		vec3 q = floor(c.rgb * levels + 0.5) / levels;
		COLOR = vec4(q, 1.0);
	}
}
