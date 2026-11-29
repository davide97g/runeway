// Personaggi chibi: tre toni per materiale (luce, mezzatinta, ombra fredda), luce di bordo, bagliore del bastone.
shader_type spatial;
render_mode unshaded, cull_back;

global uniform vec4 fog_color;
global uniform float fog_near;
global uniform float fog_far;
global uniform float fog_max;
global uniform vec3 sun_dir;
global uniform vec4 ambient;
global uniform vec3 light_pos;
global uniform vec4 light_col;
global uniform float light_rad;

uniform vec4 albedo : source_color = vec4(1.0);
uniform vec4 shade : source_color = vec4(0.55, 0.6, 0.85, 1.0); // tinta dell'ombra
uniform float emission = 0.0;
uniform float rim = 0.35;
uniform sampler2D tex : source_color, filter_nearest, repeat_enable;
uniform float use_tex = 0.0;

varying vec3 wnorm;
varying vec3 wpos;
varying float vdist;

void vertex() {
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vdist = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
}

void fragment() {
	vec3 base = albedo.rgb;
	if (use_tex > 0.0) base *= texture(tex, UV).rgb;
	float d = dot(normalize(wnorm), normalize(sun_dir + vec3(0.0, 0.6, 0.0)));
	vec3 lit = base * 1.06;
	vec3 mid = base * mix(vec3(1.0), shade.rgb, 0.45);
	vec3 dark = base * mix(vec3(1.0), shade.rgb, 0.8);
	vec3 col = d > 0.45 ? lit : (d > -0.05 ? mid : dark);
	// luce di bordo color crema
	float r = 1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
	col = mix(col, vec3(1.0, 0.97, 0.88), step(0.72, r) * rim * (d > -0.2 ? 1.0 : 0.4));
	col *= ambient.rgb;
	float ld = length(wpos - light_pos);
	float g = clamp(1.0 - ld / (light_rad * 0.6), 0.0, 1.0);
	col += base * light_col.rgb * floor(g * g * 3.0) / 3.0 * 0.5;
	col = mix(col, albedo.rgb * 1.2, emission);
	float f = smoothstep(fog_near, fog_far, vdist) * fog_max * 0.6;
	ALBEDO = mix(col, fog_color.rgb, f);
}
