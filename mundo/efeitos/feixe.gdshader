shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled;
// Coluna de energia: branca no miolo, da cor na borda, com ondas que correm para a ponta. Mistura
// em vez de somar: somada ao céu claro do dia, a borda azul viraria branco e o feixe sumiria.
uniform vec4 cor : source_color = vec4(0.12, 0.5, 1.0, 1.0);
uniform float comprimento = 1.0; // metros
uniform float miolo = 0.55; // quanto da largura é branca
uniform float forca = 1.0;
varying float ao_longo; // metros desde a origem
varying float volta;
varying vec3 eixo;

float onda(float a, float m, float t) {
	return sin(m * 2.1 - t * 34.0 + a * 2.0) * 0.5 + sin(m * 4.7 - t * 51.0 - a * 3.0) * 0.3 + sin(m * 0.9 - t * 19.0 + a) * 0.4;
}

void vertex() {
	ao_longo = (VERTEX.y + 0.5) * comprimento;
	volta = atan(VERTEX.x, VERTEX.z);
	eixo = normalize((MODELVIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	float saida = smoothstep(0.0, 1.4, ao_longo);
	VERTEX.xz *= mix(0.4, 1.0, saida) * (1.0 + 0.09 * onda(volta, ao_longo, TIME));
}

void fragment() {
	// Só o que é perpendicular ao eixo conta: assim o miolo segue branco mesmo visto quase de ponta.
	vec3 lado = normalize(NORMAL - eixo * dot(NORMAL, eixo));
	float centro = clamp(dot(lado, normalize(VIEW - eixo * dot(VIEW, eixo))), 0.0, 1.0);
	float o = onda(volta, ao_longo, TIME);
	float branco = smoothstep(1.0 - miolo - 0.12, 1.0 - miolo + 0.14, centro + o * 0.07);
	float fio = smoothstep(0.75, 1.0, sin(volta * 2.0 + ao_longo * 1.4 - TIME * 30.0)) * 0.55;
	ALBEDO = mix(cor.rgb * 1.25, vec3(1.5), max(branco, fio * smoothstep(0.1, 0.4, centro)));
	ALPHA = smoothstep(0.0, 0.32, centro + o * 0.05) * forca * smoothstep(0.0, 0.35, ao_longo);
}
