// Bolla di sapone giocattolo: trasparente al centro, bordo iridescente, riflesso morbido in alto.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, unshaded, shadows_disabled;

uniform vec4 tint : source_color = vec4(0.6, 0.85, 1.0, 1.0);

void fragment() {
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	vec3 iri = 0.5 + 0.5 * cos(6.2831 * (f * 0.9 + vec3(0.0, 0.33, 0.67)) + TIME * 0.6);
	float hl = smoothstep(0.82, 0.97, dot(NORMAL, normalize(vec3(-0.4, 0.7, 0.6))));
	ALBEDO = mix(tint.rgb, iri, 0.4) + vec3(0.35) * f + vec3(hl);
	ALPHA = clamp(0.06 + f * 0.6 + hl * 0.7, 0.0, 0.9);
}
