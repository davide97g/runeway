// Quinte dipinte: billboard sull'asse Y, ritaglio alfa, nebbia, piccolo galleggiamento per le isole.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque;

global uniform vec4 fog_color;
global uniform float fog_near;
global uniform float fog_far;
global uniform float fog_max;
global uniform vec4 ambient;

uniform float mip_bias = 0.5;
uniform sampler2D tex : source_color, filter_nearest_mipmap, repeat_disable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float bob = 0.0;
uniform float sway = 0.0;
uniform float fog_mul = 1.0;
uniform float emission = 0.0;

varying float vdist;

void vertex() {
	float ph = MODEL_MATRIX[3].x * 0.07 + MODEL_MATRIX[3].z * 0.05;
	vec3 v = VERTEX;
	v.x += sway * sin(TIME * 1.3 + ph) * max(0.0, UV.y < 0.5 ? (0.5 - UV.y) * 2.0 : 0.0);
	vec3 right = normalize(vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z));
	vec3 fwd = vec3(-right.z, 0.0, right.x);
	float sx = length(MODEL_MATRIX[0].xyz);
	float sy = length(MODEL_MATRIX[1].xyz);
	vec3 world = MODEL_MATRIX[3].xyz + right * v.x * sx + vec3(0.0, 1.0, 0.0) * v.y * sy;
	world.y += bob * sin(TIME * 0.6 + ph);
	vec4 vp = VIEW_MATRIX * vec4(world, 1.0);
	vdist = length(vp.xyz);
	POSITION = PROJECTION_MATRIX * vp;
}

void fragment() {
	vec4 c = texture(tex, UV, mip_bias) * tint * COLOR;
	if (c.a < 0.5) discard;
	vec3 col = mix(c.rgb * ambient.rgb, c.rgb, emission);
	float f = smoothstep(fog_near, fog_far, vdist) * fog_max * fog_mul;
	ALBEDO = mix(col, fog_color.rgb, f);
}
