// Contorno a guscio rovesciato per il personaggio e lo spettro.
shader_type spatial;
render_mode unshaded, cull_front, depth_draw_opaque;

uniform float width = 0.025;
uniform vec4 col : source_color = vec4(0.17, 0.22, 0.24, 1.0);

void vertex() {
	VERTEX += normalize(NORMAL) * width;
}

void fragment() {
	ALBEDO = col.rgb;
}
