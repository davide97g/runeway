// Piano lontano sotto il sentiero (chiome del bosco, mare di nubi, lago): onde lente, bordo che svanisce a retino.
shader_type spatial;
render_mode unshaded, cull_disabled;

global uniform vec4 fog_color;
global uniform float fog_near;
global uniform float fog_far;
global uniform float fog_max;

uniform vec4 c1 : source_color;
uniform vec4 c2 : source_color;
uniform vec4 c3 : source_color;
uniform float speed = 0.5;
uniform sampler2D tex : source_color, filter_nearest_mipmap, repeat_enable;
uniform float use_tex = 0.0;
uniform vec2 center;
uniform float fade0 = 180.0;
uniform float fade1 = 330.0;
uniform vec4 deep : source_color = vec4(0.0);  // alfa > 0: colore del fondo lontano (lago)
uniform float shimmer = 0.0;

varying vec3 wpos;
varying float vdist;

const float bayer[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vdist = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
}

void fragment() {
	float r = length(wpos.xz - center);
	ivec2 p = ivec2(FRAGCOORD.xy) % 4;
	float b = (bayer[p.y * 4 + p.x] + 0.5) / 16.0;
	if (smoothstep(fade0, fade1, r) > b) discard;
	vec2 q = floor(wpos.xz * 0.35);
	float w = sin(q.x * 0.31 + TIME * speed) + sin(q.y * 0.23 - TIME * speed * 0.7) + sin((q.x + q.y) * 0.11 + TIME * speed * 0.4);
	vec3 col = w > 1.4 ? c3.rgb : (w > -0.6 ? c1.rgb : c2.rgb);
	if (deep.a > 0.0) {
		// lago: increspature fini a tre toni, scuro al largo, chiaro vicino al sentiero
		vec2 q2 = floor(wpos.xz * 1.1);
		float w2 = sin(q2.x * 0.55 + q2.y * 0.2 + TIME * 1.1) + sin(q2.y * 0.47 - q2.x * 0.15 - TIME * 0.8);
		col = w2 > 1.1 ? c3.rgb : (w2 > -0.3 ? c1.rgb : c2.rgb);
		float k = smoothstep(3.0, 32.0, r);
		col = mix(col, deep.rgb, floor(k * 5.0) / 5.0 * 0.9);
		// increspature: anelli lenti attorno a punti fissi
		vec2 cell = floor(wpos.xz / 9.0);
		vec2 cc = (cell + 0.5) * 9.0;
		float rr = length(wpos.xz - cc);
		float ring = step(0.82, fract(rr * 0.35 - TIME * 0.35 + fract(sin(dot(cell, vec2(12.9, 78.2))) * 437.5)));
		col = mix(col, c3.rgb, ring * 0.35 * (1.0 - k));
	}
	if (shimmer > 0.0) {
		vec2 sp = floor(wpos.xz * 1.2);
		float h = fract(sin(dot(sp, vec2(41.3, 289.1))) * 43758.5);
		float tw = step(0.985, h) * step(0.5, fract(TIME * (0.4 + h) + h * 7.0));
		col = mix(col, vec3(1.0, 1.0, 0.95), tw * shimmer);
	}
	if (use_tex > 0.0) {
		vec3 t = texture(tex, wpos.xz * 0.06, 0.6).rgb;
		col = mix(col, t, use_tex);
	}
	float f = smoothstep(fog_near, fog_far, vdist) * fog_max;
	ALBEDO = mix(col, fog_color.rgb, f);
}
