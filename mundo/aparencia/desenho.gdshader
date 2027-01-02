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
// Teto na tela, em parte da altura dela (3 pixels em 1080): de perto, a espessura em metros viraria uma
// faixa descolada do desenho. Da distância do jogo ele não age.
const float CONTORNO_NA_TELA = 0.0028;
// Metros na linha da câmera: muda quem cobre quem, não o lugar na tela. Contorno recuado só sobra na
// silhueta (o pano dobrado mostraria o dele por cima); cinto e correia vêm à frente da roupa que apertam.
uniform float recuo = 0.0;
// Pano de herói, no espaço do esqueleto: o que passaria do chão se deita nele, camada sobre camada.
// É a altura em que fica: o forro, que de costas é a camada de cima, mais alto que a saia.
uniform float rente = 0.0;
uniform vec4 cor_contorno : source_color = vec4(0.04, 0.04, 0.07, 1.0);
uniform sampler2D textura_albedo : source_color, filter_linear_mipmap, hint_default_white;
uniform vec4 cor_albedo : source_color = vec4(1.0, 1.0, 1.0, 1.0);
// Kits que pintam por cor de vértice (a textura é só o relevo do metal). Desligado, ficam cinzas.
uniform bool cor_do_vertice = false;
uniform vec4 tom = vec4(1.0); // tingimento passageiro (fúria do rei)
// 1 = inteiro, 0 = sumido. Por malha, não por material: o herói some quando a câmera encosta nele.
instance uniform float presenca : hint_range(0.0, 1.0) = 1.0;
// Herói criado pelo jogador. 1 = folha do rosto, que traz pele, íris, cílios e sobrancelha em zonas do
// mesmo mapa; 2 = pele do corpo. `cor_albedo` é a cor da pele nos dois. 3 = rosto de morador, só pela luz.
uniform int zona = 0;
// Formato do rosto, de -1 a 1: largura, queixo, abertura e inclinação dos olhos.
uniform vec4 formato = vec4(0.0);
uniform vec4 cor_olhos : source_color = vec4(1.0);
uniform vec4 cor_pelo : source_color = vec4(1.0);
uniform vec4 cor_pintura : source_color = vec4(1.0);
uniform vec4 cor_escamas : source_color = vec4(1.0);
uniform sampler2D sobrancelhas : filter_linear, hint_default_black;
uniform float sobrancelha = 0.0; // qual das seis faixas
uniform sampler2D pintura : filter_linear, hint_default_black;
uniform sampler2D cicatriz : filter_linear, hint_default_black;
uniform sampler2D escamas : source_color, filter_linear, hint_default_transparent;
uniform int faixas : hint_range(2, 6) = 3;

// Desloca o rosto em volta dos olhos e do queixo. Pele, cílios e íris andam juntos porque o
// deslocamento só depende do lugar. Medidas no espaço do osso da cabeça, iguais nos oito rostos.
vec3 dar_formato(vec3 p) {
	float baixo = smoothstep(0.075, -0.005, p.y) * smoothstep(0.03, -0.03, p.z);
	p.x *= 1.0 + formato.x * 0.11 * baixo;
	p.y += formato.y * -0.011 * smoothstep(0.02, -0.035, p.y) * smoothstep(0.0, -0.05, p.z);
	float lado = p.x < 0.0 ? -1.0 : 1.0;
	vec2 d = vec2(p.x * lado, p.y) - vec2(0.0425, 0.059);
	float perto = smoothstep(0.046, 0.024, length(d * vec2(1.0, 1.25))) * smoothstep(-0.03, -0.055, p.z);
	d.y += d.y * formato.z * 0.24 * perto + d.x * formato.w * 0.26 * perto;
	return vec3(p.x, d.y + 0.059, p.z);
}

void vertex() {
	if (zona == 1) {
		VERTEX = dar_formato(VERTEX);
	}
	if (rente > 0.0 && VERTEX.y < 2.0 * rente) {
		VERTEX.y = rente * (1.0 + exp(VERTEX.y / rente - 2.0));
	}
	if (modo_contorno) {
		float fundo = (PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0))).w;
		VERTEX += NORMAL * min(espessura_contorno, CONTORNO_NA_TELA * 2.0 * fundo / abs(PROJECTION_MATRIX[1][1]));
	}
	if (recuo != 0.0) {
		VERTEX += normalize(VERTEX - (inverse(MODELVIEW_MATRIX) * vec4(0.0, 0.0, 0.0, 1.0)).xyz) * recuo;
	}
}

// As texturas trazem o corado de uma pele clara. Em pele azul, rosa ou verde ele viraria outra cor: aí da
// textura só fica o claro e escuro, abrandado. No rosto sobra `calor`, que é a boca, o nariz e as faces.
const vec3 TOM_DA_PELE = vec3(0.905, 0.730, 0.577);
const vec3 BRILHO = vec3(0.2126, 0.7152, 0.0722);
vec3 tingir_pele(vec3 textura, float calor) {
	vec3 cor = cor_albedo.rgb;
	float corada = max(calor, smoothstep(0.0, 0.08, min(cor.r - cor.g, cor.g - cor.b) / max(cor.r, 0.001)));
	float claro = dot(textura, BRILHO) / dot(TOM_DA_PELE, BRILHO);
	claro = claro < 0.25 ? claro : mix(claro, 1.0, 0.6);
	return cor * mix(TOM_DA_PELE * claro, textura, corada);
}

vec4 pele_marcada(vec4 pele, vec2 uv) {
	vec4 telha = texture(escamas, uv);
	pele.rgb = mix(pele.rgb, telha.rgb * cor_escamas.rgb, telha.a * 0.9);
	pele.rgb = mix(pele.rgb, pele.rgb * vec3(0.72, 0.42, 0.38), texture(cicatriz, uv).r);
	pele.rgb = mix(pele.rgb, cor_pintura.rgb, texture(pintura, uv).r * 0.92);
	return pele;
}

vec4 rosto_pintado(vec2 uv) {
	vec4 cor = texture(textura_albedo, uv);
	float claro = dot(cor.rgb, vec3(0.3, 0.59, 0.11));
	if (uv.y < 0.5) {
		return pele_marcada(vec4(tingir_pele(cor.rgb, 0.6), cor.a), uv * vec2(1.0, 2.0));
	}
	if (uv.y < 0.625 && uv.x >= 0.5) {
		cor.rgb = cor_olhos.rgb * (0.12 + claro * 3.2);
	} else if (uv.y >= 0.875) {
		vec2 faixa = vec2(uv.x, (sobrancelha + clamp((uv.y - 0.875) * 16.0, 0.02, 0.98)) / 6.0);
		cor = vec4(cor_pelo.rgb * 0.55, texture(sobrancelhas, faixa).r);
	} else if (uv.y >= 0.75) {
		cor.rgb = vec3(0.06, 0.04, 0.05);
	}
	return cor;
}

void fragment() {
	// Pontilhado em vez de transparência: o corpo não mostra o contorno e as camadas de dentro. A sombra fica.
	if (!IN_SHADOW_PASS && presenca < 1.0 && fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))) >= presenca) {
		discard;
	}
	vec4 amostra = texture(textura_albedo, UV) * cor_albedo;
	if (zona == 1) {
		amostra = rosto_pintado(UV);
	} else if (zona == 2) {
		amostra = pele_marcada(vec4(tingir_pele(texture(textura_albedo, UV).rgb, 0.0), amostra.a), UV);
	}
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
		if (zona == 1 || zona == 3) {
			// A frente do rosto é um plano: a faixa muda nela toda, e de uma vez piscaria quando a cabeça vira.
			// Adiantada, para o rosto nunca ficar uma faixa abaixo do pescoço.
			float nivel = max(intensidade, 0.08) * float(faixas) + 0.7;
			faixa = min((floor(nivel) + smoothstep(0.0, 0.7, fract(nivel))) / float(faixas), 1.0);
		}
		// LIGHT_COLOR já vem multiplicado por PI no Godot 4 (doc oficial do spatial shader, seção
		// light(); o próprio exemplo Lambert da doc divide por PI) — sem a divisão, a faixa mais
		// clara valia ~3,1 em vez de 1,0 e qualquer albedo acima de ~0,32 estourava (code review
		// ciclo 1, achado 1: capuz marrom do goblin saindo salmão, moletom branco sem faixa).
		DIFFUSE_LIGHT += faixa * ATTENUATION * LIGHT_COLOR / PI;
	}
}
