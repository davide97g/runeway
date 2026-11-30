// Plastica "vinile morbido" (dal prototipo runeway-toy): colore dai vertici (sfumatura alto/basso), ruvidezza alta,
// riflesso caldo sul bordo (rim fatto a mano, va anche in Compatibility), luce che "avvolge" un po' le forme
// (ombre meno dure, come i giocattoli fotografati).
// Vita senza costi per la CPU: ondeggiamento per i nodi singoli (sway) e per le mesh unite (uv_sway: UV.x ampiezza,
// UV.y fase), rotazione e saltello per le rune nelle MultiMesh (spin, bob).
// Vicino alla camera le cose spariscono piano con un retino ordinato (fade_near/fade_far): niente archi o rami che
// riempiono lo schermo. I personaggi non lo usano.
shader_type spatial;
render_mode diffuse_lambert_wrap, specular_schlick_ggx;

uniform vec4 albedo : source_color = vec4(1.0);
uniform float roughness = 0.55;
uniform float rim = 0.35;
uniform vec4 rim_color : source_color = vec4(1.0, 0.86, 0.72, 1.0);
uniform vec4 emission : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float emission_energy = 0.0;
uniform float vertex_glow = 0.0;  // il colore dei vertici fa anche luce (cristalli, finestre, lucciole)
uniform float sway = 0.0;         // ampiezza dell'ondeggiamento (metri per metro d'altezza)
uniform float sway_speed = 1.6;
uniform float sway_base = 0.0;    // da che altezza locale inizia a ondeggiare
uniform bool uv_sway = false;     // mesh unite: l'ampiezza e la fase arrivano nelle UV
uniform float spin = 0.0;         // giri al secondo (radianti) attorno a Y
uniform float bob = 0.0;          // saltello su e giù
uniform float fade_near = 0.0;
uniform float fade_far = 0.0;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	if (spin != 0.0) {
		float ph = wp.x * 0.71 + wp.z * 0.93 + wp.y * 0.37;
		float a = TIME * spin + ph;
		mat2 r = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
		VERTEX.xz = r * VERTEX.xz;
		NORMAL.xz = r * NORMAL.xz;
		VERTEX.y += sin(TIME * 3.0 + ph) * bob;
	}
	if (sway > 0.0) {
		float h = max(VERTEX.y - sway_base, 0.0);
		float t = TIME * sway_speed + wp.x * 0.37 + wp.z * 0.23;
		VERTEX.x += sin(t) * sway * h * h;
		VERTEX.z += cos(t * 0.8 + 1.3) * sway * 0.6 * h * h;
	}
	if (uv_sway && UV.x > 0.0) {
		float t = TIME * sway_speed + UV.y;
		VERTEX.x += sin(t) * UV.x;
		VERTEX.z += cos(t * 0.8 + 1.3) * UV.x * 0.6;
		VERTEX.y += sin(t * 1.7 + 0.4) * UV.x * 0.12;
	}
}

float bayer4(vec2 p) {
	int x = int(mod(p.x, 4.0));
	int y = int(mod(p.y, 4.0));
	int i = x + y * 4;
	float m[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return (m[i] + 0.5) / 16.0;
}

void fragment() {
	if (fade_far > 0.0) {
		float a = smoothstep(fade_near, fade_far, length(VERTEX));
		if (a < bayer4(FRAGCOORD.xy)) {
			discard;
		}
	}
	ALBEDO = albedo.rgb * COLOR.rgb;
	ROUGHNESS = roughness;
	SPECULAR = 0.35;
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = rim_color.rgb * f * rim + emission.rgb * emission_energy + ALBEDO * vertex_glow;
}
