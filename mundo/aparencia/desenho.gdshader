shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_opaque;

// Dois passes no mesmo material (next_pass): preenchimento (faixas de luz) + contorno (casco
// invertido, VERTEX empurrado para fora ao longo da normal). `dois_lados` e `recorta_alpha` vêm de
// Aparencia.aplicar, lidos do material original de cada superfície (cabelo/cílios/roupas da VRoid
// são cull_mode = CULL_DISABLED e vários têm transparency != DISABLED): sem eles o cabelo ficaria só
// de um lado e o recorte alpha (franja, cílios) mostraria uma chapa preta atrás do que deveria vazar.
//
// O contorno SEMPRE descarta a face da frente, não importa `dois_lados`: ele só deve aparecer na
// borda da silhueta (é assim que a técnica de casco invertido funciona). Aplicar a mesma exceção de
// `dois_lados` do passe principal aqui pintava o contorno por cima da superfície inteira em
// qualquer material de dois lados (cabelo, moletom, calça — a maior parte do herói), cobrindo a cor
// real com a cor quase preta do contorno.
uniform bool modo_contorno = false;
uniform bool dois_lados = false;
uniform bool recorta_alpha = false;
uniform float limiar_alpha : hint_range(0.0, 1.0, 0.01) = 0.5;
uniform float espessura_contorno : hint_range(0.0, 0.1, 0.001) = 0.012;
uniform vec4 cor_contorno : source_color = vec4(0.04, 0.04, 0.07, 1.0);
uniform sampler2D textura_albedo : source_color, filter_linear_mipmap, hint_default_white;
uniform vec4 cor_albedo : source_color = vec4(1.0, 1.0, 1.0, 1.0);
// Kits que pintam por cor de vértice (a textura é só o relevo do metal). Desligado, ficam cinzas.
uniform bool cor_do_vertice = false;
uniform vec4 tom = vec4(1.0); // tingimento passageiro (fúria do rei)
// 1 = inteiro, 0 = sumido. Por malha, não por material: o herói some quando a câmera encosta nele.
instance uniform float presenca : hint_range(0.0, 1.0) = 1.0;
uniform int faixas : hint_range(2, 6) = 3;

void vertex() {
	if (modo_contorno) {
		VERTEX += NORMAL * espessura_contorno;
	}
}

void fragment() {
	// Pontilhado em vez de transparência: o corpo não mostra o contorno e as camadas de dentro. A sombra fica.
	if (!IN_SHADOW_PASS && presenca < 1.0 && fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))) >= presenca) {
		discard;
	}
	vec4 amostra = texture(textura_albedo, UV) * cor_albedo;
	if (cor_do_vertice) {
		amostra.rgb *= COLOR.rgb;
	}
	if (recorta_alpha && amostra.a < limiar_alpha) {
		discard;
	}
	if (modo_contorno) {
		if (FRONT_FACING) {
			discard;
		}
		ALBEDO = cor_contorno.rgb;
		EMISSION = cor_contorno.rgb;
	} else {
		if (!FRONT_FACING && !dois_lados) {
			discard;
		}
		ALBEDO = amostra.rgb * tom.rgb;
		if (!FRONT_FACING) {
			NORMAL = -NORMAL;
		}
	}
}

void light() {
	if (!modo_contorno) {
		float intensidade = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
		float faixa = ceil(max(intensidade, 0.08) * float(faixas)) / float(faixas);
		// LIGHT_COLOR já vem multiplicado por PI no Godot 4 (doc oficial do spatial shader, seção
		// light(); o próprio exemplo Lambert da doc divide por PI) — sem a divisão, a faixa mais
		// clara valia ~3,1 em vez de 1,0 e qualquer albedo acima de ~0,32 estourava (code review
		// ciclo 1, achado 1: capuz marrom do goblin saindo salmão, moletom branco sem faixa).
		DIFFUSE_LIGHT += faixa * ATTENUATION * LIGHT_COLOR / PI;
	}
}
