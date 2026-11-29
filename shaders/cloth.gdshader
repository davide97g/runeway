// Stoffa che sventola (mantello, bandiere). UV.y = 0 attaccato, 1 libero.
shader_type spatial;
render_mode unshaded, cull_disabled;

global uniform vec4 fog_color;
global uniform float fog_near;
global uniform float fog_far;
global uniform float fog_max;
global uniform vec3 sun_dir;
global uniform vec4 ambient;
global uniform vec4 shadow_col;
global uniform vec3 light_pos;
global uniform vec4 light_col;
global uniform float light_rad;

uniform sampler2D tex : source_color, filter_nearest, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float flutter = 1.0;   // velocità del vento
uniform float lift = 0.0;      // salto: il mantello va su
uniform vec3 back_dir = vec3(0.0, 0.0, 1.0); // in spazio locale
uniform float freq = 7.0;
uniform float outline = 0.0;
uniform vec4 lining : source_color = vec4(0.0);  // fodera (lato interno), alfa 0 = stessa stoffa
uniform vec4 outline_col : source_color = vec4(0.16, 0.2, 0.24, 1.0);

varying float vdist;
varying vec3 wpos;
varying float shade;

void vertex() {
	float k = UV.y;
	float w = sin(TIME * freq + UV.y * 5.0 + UV.x * 2.5) * 0.5 + sin(TIME * freq * 1.7 + UV.x * 6.0) * 0.25;
	VERTEX += back_dir * k * (0.25 * flutter + w * 0.12 * flutter);
	VERTEX.y += k * lift * 0.45 + w * 0.05 * k * flutter;
	VERTEX.x += sin(TIME * freq * 0.8 + UV.y * 4.0) * 0.04 * k * flutter;
	if (outline > 0.0) VERTEX += NORMAL * outline;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vdist = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	shade = 0.85 + 0.15 * w;
}

void fragment() {
	vec4 c = texture(tex, UV) * tint;
	if (c.a < 0.5) discard;
	vec3 col = c.rgb * (FRONT_FACING ? 1.0 : 0.8) * (shade > 0.9 ? 1.0 : 0.9) * ambient.rgb;
	if (!FRONT_FACING && lining.a > 0.0) col = lining.rgb * (shade > 0.9 ? 1.0 : 0.88) * ambient.rgb;
	float ld = length(wpos - light_pos);
	float g = clamp(1.0 - ld / light_rad, 0.0, 1.0);
	col += c.rgb * light_col.rgb * g * g;
	if (outline > 0.0) col = outline_col.rgb;
	float f = smoothstep(fog_near, fog_far, vdist) * fog_max;
	ALBEDO = mix(col, fog_color.rgb, f);
}
