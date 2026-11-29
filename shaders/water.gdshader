// Acqua: cascate (strisce che scendono) e lago/mare di nubi (onde lente). mode 0 cascata, 1 piano.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque;

global uniform vec4 fog_color;
global uniform float fog_near;
global uniform float fog_far;
global uniform float fog_max;

uniform int mode = 0;
uniform vec4 c1 : source_color = vec4(0.82, 0.93, 0.95, 1.0);
uniform vec4 c2 : source_color = vec4(0.6, 0.8, 0.85, 1.0);
uniform vec4 c3 : source_color = vec4(0.98, 1.0, 1.0, 1.0);
uniform float speed = 1.0;
uniform float px = 24.0;
uniform sampler2D tex : source_color, filter_nearest_mipmap, repeat_enable;
uniform float use_tex = 0.0;
uniform float tex_scale = 0.02;
uniform float fog_mul = 1.0;

varying float vdist;
varying vec3 wpos;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vdist = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
}

void fragment() {
	vec3 col;
	if (mode == 0) {
		vec2 q = floor(UV * vec2(px, px * 3.0));
		float colh = hash(vec2(q.x, 1.0));
		float s = fract(UV.y * 3.0 - TIME * speed * (0.8 + colh * 0.6) + colh);
		col = s < 0.25 ? c3.rgb : (s < 0.6 ? c1.rgb : c2.rgb);
		float edge = min(UV.x, 1.0 - UV.x);
		if (edge < 0.08 && hash(q + floor(TIME * 6.0)) > 0.5) discard;
		if (UV.y > 0.92) col = c3.rgb;
	} else {
		vec2 q = floor(wpos.xz * 0.5);
		float w = sin(q.x * 0.35 + TIME * speed) + sin(q.y * 0.27 - TIME * speed * 0.8);
		col = w > 1.2 ? c3.rgb : (w > -0.4 ? c1.rgb : c2.rgb);
		if (use_tex > 0.0) {
			vec4 t = texture(tex, wpos.xz * tex_scale + vec2(TIME * 0.004 * speed, 0.0));
			col = mix(col, t.rgb, use_tex);
		}
	}
	float f = smoothstep(fog_near, fog_far, vdist) * fog_max * fog_mul;
	ALBEDO = mix(col, fog_color.rgb, f);
}
