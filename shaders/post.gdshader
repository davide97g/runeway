// Dopo il 3D a 480x270: tavolozza del concept + dithering ordinato leggero + linee di velocità + vignetta.
shader_type canvas_item;

uniform sampler2D screen : hint_screen_texture, filter_nearest;
uniform sampler2D palette : filter_nearest;
uniform int pal_size = 59;
uniform float dither = 0.045;
uniform float strength = 1.0;
uniform float speed_lines = 0.0;
uniform float flash = 0.0;
uniform vec4 flash_col : source_color = vec4(1.0);
uniform float vignette = 0.0;
uniform vec4 vignette_col : source_color = vec4(0.25, 0.2, 0.35, 1.0);

const float bayer[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);

float hash(float n) { return fract(sin(n) * 43758.5453); }

void fragment() {
	vec3 c = texture(screen, SCREEN_UV).rgb;
	ivec2 p = ivec2(FRAGCOORD.xy) % 4;
	float b = bayer[p.y * 4 + p.x] / 16.0 - 0.47;
	vec2 d = SCREEN_UV - vec2(0.5, 0.55);
	if (speed_lines > 0.0) {
		float ang = atan(d.y, d.x);
		float seg = floor(ang * 40.0);
		float r = length(d);
		float t = fract(hash(seg) + TIME * (1.5 + hash(seg + 3.0) * 2.0));
		float line = step(0.8, hash(seg + floor(TIME * 8.0))) * smoothstep(0.18, 0.55, r) * step(abs(r - t * 0.8), 0.12);
		c = mix(c, vec3(0.97, 1.0, 0.97), line * speed_lines * 0.7);
	}
	c += b * dither;
	vec3 best = c;
	float bd = 1e9;
	for (int i = 0; i < pal_size; i++) {
		vec3 q = texelFetch(palette, ivec2(i, 0), 0).rgb;
		vec3 e = (q - c) * vec3(0.9, 1.2, 0.7);
		float dd = dot(e, e);
		if (dd < bd) { bd = dd; best = q; }
	}
	c = mix(c - b * dither, best, strength);
	float v = smoothstep(0.35, 0.75, length(d * vec2(1.0, 0.8)));
	c = mix(c, vignette_col.rgb, v * vignette);
	c = mix(c, flash_col.rgb, flash);
	COLOR = vec4(c, 1.0);
}
