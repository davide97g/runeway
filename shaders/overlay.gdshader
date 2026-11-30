// Sopra il mondo: bordo viola quando lo Spettro è vicino, strisce di velocità in ipervelocità.
shader_type canvas_item;

uniform float vignette = 0.0;
uniform float speed_lines = 0.0;
uniform float aspect = 1.7778;

void fragment() {
	vec2 c = UV - 0.5;
	c.x *= aspect;
	float d = length(c);
	float v = smoothstep(0.45, 1.0, d) * vignette * 1.4;
	float ang = atan(c.y, c.x) / 6.2831 + 0.5;
	float slot = floor(ang * 72.0);
	float rnd = fract(sin(slot * 12.9898 + floor(TIME * 14.0) * 78.233) * 43758.5453);
	float thin = 1.0 - abs(fract(ang * 72.0) - 0.5) * 2.0;
	float l = step(0.72, rnd) * smoothstep(0.4, 0.9, thin) * smoothstep(0.3, 0.75, d) * speed_lines;
	vec3 col = mix(vec3(0.32, 0.08, 0.42), vec3(1.0, 0.98, 0.95), clamp(l / (l + v + 0.001), 0.0, 1.0));
	COLOR = vec4(col, clamp(max(v, l * 0.55), 0.0, 0.85));
}
