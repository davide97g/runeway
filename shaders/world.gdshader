// Mondo: texture in pixel art (nearest), luce a gradini, nebbia per distanza, bagliore del bastone.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque;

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

uniform float mip_bias = 0.6;
uniform sampler2D tex : source_color, filter_nearest_mipmap, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec2 uv_scale = vec2(1.0);
uniform vec2 uv_scroll = vec2(0.0);
uniform float emission = 0.0;
uniform float alpha_cut = 0.5;
uniform float fog_mul = 1.0;
uniform float lit = 1.0;

varying float vdist;
varying vec3 wnorm;
varying vec3 wpos;

void vertex() {
	UV = UV * uv_scale + uv_scroll * TIME;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vdist = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
}

void fragment() {
	vec4 c = texture(tex, UV, mip_bias) * tint * COLOR;
	if (c.a < alpha_cut) discard;
	float d = dot(wnorm, normalize(sun_dir));
	float band = d > 0.35 ? 1.0 : (d > -0.1 ? 0.82 : 0.66);
	vec3 col = c.rgb * mix(vec3(1.0), mix(shadow_col.rgb, vec3(1.0), band), lit) * ambient.rgb;
	float ld = length(wpos - light_pos);
	float g = clamp(1.0 - ld / light_rad, 0.0, 1.0);
	col += c.rgb * light_col.rgb * g * g * 0.45 * lit;
	col = mix(col, c.rgb * 1.15, emission);
	float f = smoothstep(fog_near, fog_far, vdist) * fog_max * fog_mul;
	ALBEDO = mix(col, fog_color.rgb, f);
}
