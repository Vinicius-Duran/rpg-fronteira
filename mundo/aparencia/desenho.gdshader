shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_opaque;

// Shader de "desenho animado": luz em faixas (não em gradiente) e contorno escuro.
//
// Um único arquivo serve às duas passadas de cada malha (ver mundo/aparencia/desenho.gd):
// a passada principal (modo_contorno = false) pinta a textura própria da malha com a luz em
// faixas; a passada de contorno (modo_contorno = true, encadeada via `next_pass`) estende a
// malha ao longo da normal e desenha só o lado de dentro — o contorno clássico de "casca
// invertida". As duas passadas usam `cull_disabled` e descartam metade das faces no fragment(),
// em vez de fixar cull_back/cull_front no render_mode, porque o render_mode é fixo por arquivo e
// as duas passadas precisam vir do mesmo shader.
uniform bool modo_contorno = false;
uniform float espessura_contorno : hint_range(0.0, 0.1, 0.001) = 0.012;
uniform vec4 cor_contorno : source_color = vec4(0.04, 0.04, 0.07, 1.0);
uniform sampler2D textura_albedo : source_color;
uniform int faixas : hint_range(2, 6) = 3;

void vertex() {
	if (modo_contorno) {
		VERTEX += NORMAL * espessura_contorno;
	}
}

void fragment() {
	if (modo_contorno) {
		if (FRONT_FACING) {
			discard;
		}
		ALBEDO = cor_contorno.rgb;
		EMISSION = cor_contorno.rgb;
	} else {
		if (!FRONT_FACING) {
			discard;
		}
		ALBEDO = texture(textura_albedo, UV).rgb;
	}
}

void light() {
	// `return` não é permitido dentro de light() — por isso o corpo inteiro fica no `if`, em vez
	// de sair cedo quando modo_contorno é verdadeiro.
	if (!modo_contorno) {
		// Chão de 0,08 em vez de 0: faces de costas para a luz ficam na faixa mais escura, não em
		// preto puro — o shader não soma luz ambiente própria, só a de cada DirectionalLight3D/
		// OmniLight3D da cena.
		float intensidade = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
		float faixa = ceil(max(intensidade, 0.08) * float(faixas)) / float(faixas);
		DIFFUSE_LIGHT += faixa * ALBEDO * ATTENUATION * LIGHT_COLOR;
	}
}
