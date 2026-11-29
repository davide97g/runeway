// Strato dei personaggi (480x270 come il mondo, sfondo trasparente): contorno di 1 pixel colorato (tinta più
// scura del pezzo accanto, mai nero) e colori presi dalla tavolozza: sembra uno sprite disegnato a mano.
shader_type canvas_item;

uniform sampler2D palette : filter_nearest;
uniform int pal_size = 64;
uniform float outline = 1.0;
uniform float strength = 1.0;

vec3 deep(vec3 c) {
	return clamp(c * vec3(0.45, 0.43, 0.58) + vec3(0.03, 0.02, 0.07), 0.0, 1.0);
}

vec3 snap(vec3 c) {
	vec3 best = c;
	float bd = 1e9;
	for (int i = 0; i < pal_size; i++) {
		vec3 q = texelFetch(palette, ivec2(i, 0), 0).rgb;
		vec3 e = (q - c) * vec3(0.9, 1.2, 0.7);
		float d = dot(e, e);
		if (d < bd) { bd = d; best = q; }
	}
	return mix(c, best, strength);
}

void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE;
	vec4 c = texture(TEXTURE, UV);
	if (c.a < 0.5) {
		if (outline <= 0.0) discard;
		vec4 best = vec4(0.0);
		vec4 n1 = texture(TEXTURE, UV + vec2(px.x, 0.0));
		vec4 n2 = texture(TEXTURE, UV - vec2(px.x, 0.0));
		vec4 n3 = texture(TEXTURE, UV + vec2(0.0, px.y));
		vec4 n4 = texture(TEXTURE, UV - vec2(0.0, px.y));
		if (n1.a > 0.5) best = n1;
		if (n2.a > 0.5) best = n2;
		if (n3.a > 0.5) best = n3;
		if (n4.a > 0.5) best = n4;
		if (best.a < 0.5) discard;
		COLOR = vec4(snap(deep(best.rgb)), 1.0);
	} else {
		COLOR = vec4(snap(c.rgb), 1.0);
	}
}
