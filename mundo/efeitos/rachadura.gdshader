shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Marca que fica no chão: fendas com brasa que esfria, ou sulco queimado pelo feixe.
uniform vec4 brasa : source_color = vec4(1.0, 0.45, 0.1, 1.0);
uniform float calor = 1.0;
uniform float apagar = 0.0;
uniform bool sulco = false;
uniform vec2 tamanho = vec2(1.0);
varying vec2 ponto;

void vertex() {
	ponto = VERTEX.xz;
}

vec2 sorteio(vec2 p) {
	return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453);
}

// Distância até a fronteira entre células: vira a fenda.
float fenda(vec2 p) {
	vec2 base = floor(p);
	vec2 resto = fract(p);
	float perto = 8.0;
	float segundo = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 vizinho = vec2(float(x), float(y));
			float d = length(vizinho + sorteio(base + vizinho) - resto);
			if (d < perto) {
				segundo = perto;
				perto = d;
			} else if (d < segundo) {
				segundo = d;
			}
		}
	}
	return segundo - perto;
}

void fragment() {
	vec2 metros = ponto * tamanho;
	float fora = sulco ? abs(ponto.x) * 2.0 : length(ponto) * 2.0;
	float ponta = sulco ? smoothstep(0.5, 0.44, abs(ponto.y)) : 1.0;
	float miolo = 1.0 - smoothstep(0.35, 1.0, fora + 0.12 * sin(metros.x * 5.0 + sin(metros.y * 4.0) * 2.0));
	float f = 1.0 - smoothstep(0.0, 0.10 + 0.12 * miolo, fenda(metros * 1.5 + 7.0));
	float queimado = (sulco ? miolo * 0.8 : miolo * miolo * 0.45) * ponta;
	float quente = (sulco ? max(f, 1.0 - smoothstep(0.0, 0.5, fora)) : f) * miolo * calor * ponta;
	ALBEDO = mix(vec3(0.05, 0.035, 0.03), brasa.rgb * 1.8, quente);
	ALPHA = clamp(max(queimado, f * miolo * ponta), 0.0, 1.0) * (1.0 - apagar);
}
