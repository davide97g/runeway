// Panorama lontano: cilindro attorno alla camera, due panorami in dissolvenza.
shader_type spatial;
render_mode unshaded, cull_front, skip_vertex_transform, fog_disabled;

uniform sampler2D pano_a : source_color, filter_nearest, repeat_enable;
uniform sampler2D pano_b : source_color, filter_nearest, repeat_enable;
uniform float mixv = 0.0;
uniform vec4 top_a : source_color;
uniform vec4 top_b : source_color;
uniform float reps = 3.0;
uniform float v0 = 0.0;
uniform float v1 = 1.0;

varying float vy;

void vertex() {
	VERTEX = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vy = UV.y;
}

void fragment() {
	vec2 uv = vec2(UV.x * reps, (UV.y - v0) / (v1 - v0));
	vec4 a = texture(pano_a, vec2(uv.x, clamp(uv.y, 0.002, 0.998)));
	vec4 b = texture(pano_b, vec2(uv.x, clamp(uv.y, 0.002, 0.998)));
	if (uv.y < 0.0) { a = top_a; b = top_b; }
	ALBEDO = mix(a.rgb, b.rgb, mixv);
}
