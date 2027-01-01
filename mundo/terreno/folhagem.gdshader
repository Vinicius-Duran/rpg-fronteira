shader_type spatial;
render_mode cull_disabled, specular_disabled, diffuse_lambert_wrap;

// Copa, moita, capim, flor e plantação. A cor vem de um degradê de baixo para cima (ou da textura,
// nas flores), varia de planta para planta e balança com o vento.
uniform sampler2D recorte : source_color, filter_linear_mipmap, repeat_disable;
uniform bool usa_textura = false;
uniform bool recorta = true;
uniform vec3 cor_baixo : source_color = vec3(0.13, 0.30, 0.08);
uniform vec3 cor_alto : source_color = vec3(0.40, 0.62, 0.16);
uniform vec3 cor_outra : source_color = vec3(0.55, 0.62, 0.18); // para onde algumas plantas puxam
uniform float altura = 1.0;
uniform float vento = 0.05;
uniform float some_em = 0.0; // encolhe até sumir nesta distância; 0 nunca some
uniform bool normal_para_cima = false;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;

global uniform float perda_de_cor; // 0 = cor normal, 1 = quase cinza (caçada de Lycaon, ver Ceu)

varying float sorte;
varying float nivel;

void vertex() {
	vec3 raiz = MODEL_MATRIX[3].xyz;
	sorte = fract(sin(dot(raiz.xz, vec2(12.9898, 78.233))) * 43758.5453);
	nivel = clamp(VERTEX.y / altura, 0.0, 1.0);
	if (some_em > 0.0) {
		float d = distance(raiz, CAMERA_POSITION_WORLD);
		if (normal_para_cima) {
			VERTEX *= smoothstep(0.7, 2.6, d); // capim colado na câmera taparia a luta
		}
		VERTEX *= 1.0 - smoothstep(some_em * (0.62 + 0.2 * sorte), some_em, d);
	}
	float onda = sin(TIME * 1.6 + raiz.x * 0.35 + raiz.z * 0.27) + 0.5 * sin(TIME * 3.7 + raiz.x * 1.3 + VERTEX.y * 1.5);
	VERTEX.xz += vec2(1.0, 0.6) * onda * vento * nivel * nivel;
	if (normal_para_cima) {
		NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.8));
	}
}

void fragment() {
	vec4 amostra = texture(recorte, UV);
	if (recorta) {
		ALPHA = amostra.a;
		ALPHA_SCISSOR_THRESHOLD = 0.5;
	}
	vec3 cor = mix(cor_baixo, cor_alto, nivel);
	cor = mix(cor, cor_outra * mix(0.6, 1.0, nivel), smoothstep(0.45, 1.0, sorte) * 0.65);
	if (usa_textura) {
		cor = amostra.rgb;
	}
	cor = mix(cor, dot(cor, vec3(0.3, 0.6, 0.1)) * vec3(0.84, 0.96, 1.20), perda_de_cor * 0.85);
	ALBEDO = cor * mix(0.86, 1.12, fract(sorte * 7.0));
	ROUGHNESS = 1.0;
	BACKLIGHT = ALBEDO * 0.35;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
