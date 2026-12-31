shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Aviso de golpe no chão. A borda mostra a área inteira desde o início; o preenchimento cresce e
// encosta na borda no instante do golpe.
uniform int forma = 0; // 0 círculo, 1 faixa, 2 leque
uniform vec4 cor : source_color = vec4(1.0, 0.62, 0.15, 1.0);
uniform float progresso = 0.0;
uniform float apagar = 0.0;
uniform float meio_angulo = 1.0; // leque, em radianos
uniform vec2 tamanho = vec2(1.0);
uniform bool perigo = false; // golpe que não se apara: listras

varying vec2 ponto;

void vertex() {
	ponto = VERTEX.xz; // -0,5 a 0,5; +Z é a frente
}

void fragment() {
	float distancia; // 0 no início do golpe, 1 na borda
	float borda; // distância até a borda mais próxima, em metros
	if (forma == 1) {
		distancia = ponto.y + 0.5;
		borda = min((0.5 - abs(ponto.x)) * tamanho.x, min(distancia, 1.0 - distancia) * tamanho.y);
	} else {
		distancia = length(ponto) * 2.0;
		borda = (1.0 - distancia) * tamanho.x * 0.5;
		if (forma == 2) {
			float angulo = abs(atan(ponto.x, ponto.y));
			borda = min(borda, (meio_angulo - angulo) * distancia * tamanho.x * 0.5);
		}
	}
	if (borda < 0.0) {
		discard;
	}
	float linha = 1.0 - smoothstep(0.05, 0.11, borda);
	float brilho_borda = exp(-borda * 3.5) * 0.45;
	float cheio = step(distancia, progresso);
	float frente = exp(-abs(distancia - progresso) * 22.0) * step(distancia, progresso + 0.02);
	float listra = 1.0;
	if (perigo) {
		listra = 0.55 + 0.45 * step(0.5, fract((ponto.x * tamanho.x + ponto.y * tamanho.y) * 0.9));
	}
	ALBEDO = mix(cor.rgb, vec3(1.0), max(linha * 0.12, frente * 0.6));
	ALPHA = clamp(max(linha * 0.95, max(brilho_borda, cheio * 0.5 * listra + frente * 0.6)), 0.0, 1.0) * (1.0 - apagar);
}
