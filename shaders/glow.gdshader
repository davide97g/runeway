// Bagliore additivo (cristallo, rune, scudo, anelli runici).
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

uniform vec4 col : source_color = vec4(0.6, 0.85, 1.0, 1.0);
uniform float power = 1.0;
uniform float pulse = 0.0;
uniform int shape = 0; // 0 disco, 1 anello, 2 bolla (bordo), 3 fascio di luce (forte in alto)

void fragment() {
	vec2 d = UV - 0.5;
	float r = length(d) * 2.0;
	float a;
	if (shape == 0) a = clamp(1.0 - r, 0.0, 1.0);
	else if (shape == 1) a = clamp(1.0 - abs(r - 0.8) * 6.0, 0.0, 1.0);
	else if (shape == 2) a = 1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	else a = clamp(1.0 - abs(UV.x - 0.5) * 2.0, 0.0, 1.0) * mix(1.0, 0.0, UV.y) * 0.8;
	a = floor(a * a * 4.0) / 4.0;
	a *= power * (1.0 + pulse * sin(TIME * 6.0));
	ALBEDO = col.rgb * a;
}
