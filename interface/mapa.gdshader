shader_type canvas_item;
// A pintura do mapa com a névoa por cima do que ainda não foi visitado.
// O alfa da pintura diz onde é terra: o mar só escurece.

const int MAXIMO = 96;

// Círculo: centro em UV, raio em fração da largura, 0. Faixa vertical: de u, até u, 0, 1.
uniform vec4 abertos[MAXIMO];
uniform int quantos = 0;
uniform float proporcao = 0.625; // altura sobre largura
uniform float rastro = 0.0; // quanto do relevo se adivinha por baixo da névoa
uniform vec4 escuro : source_color;
uniform vec4 claro : source_color;
uniform vec4 holo : source_color;

varying vec4 tom; // o "modulate" da tela: sem ele a pintura não acompanharia um fade

void vertex() {
	tom = COLOR;
}

float acaso(vec2 p) {
	// Inteiros: com seno, cada placa arredonda de um jeito e a névoa sai em cacos.
	uvec2 q = uvec2(ivec2(p) + 4096) * uvec2(1597334673u, 3812015801u);
	uint n = (q.x ^ q.y) * 1597334673u;
	return float(n ^ (n >> 16u)) / 4294967295.0;
}

float ruido(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(acaso(i), acaso(i + vec2(1.0, 0.0)), f.x), mix(acaso(i + vec2(0.0, 1.0)), acaso(i + vec2(1.0, 1.0)), f.x), f.y);
}

float nuvem(vec2 p) {
	float soma = 0.0;
	float peso = 0.5;
	for (int i = 0; i < 5; i++) {
		soma += ruido(p) * peso;
		p = mat2(vec2(1.6, 1.2), vec2(-1.2, 1.6)) * p;
		peso *= 0.5;
	}
	return soma;
}

void fragment() {
	vec4 pintura = texture(TEXTURE, UV);
	vec2 p = vec2(UV.x, UV.y * proporcao);
	float campo = -1.0;
	for (int i = 0; i < quantos; i++) {
		vec4 a = abertos[i];
		float d = a.w > 0.5 ? min(UV.x - a.x, a.y - UV.x) : a.z - distance(p, vec2(a.x, a.y * proporcao));
		campo = max(campo, d);
	}
	campo += (nuvem(p * 26.0) - 0.5) * 0.035;
	float aberto = smoothstep(-0.007, 0.009, campo);

	// A névoa se dobra sobre si mesma e anda devagar.
	vec2 dobra = vec2(nuvem(p * 5.0 + TIME * 0.012), nuvem(p * 5.0 + 7.3 - TIME * 0.009));
	float massa = smoothstep(0.25, 0.8, nuvem(p * 7.0 + dobra * 2.6));
	float luz = dot(pintura.rgb, vec3(0.3, 0.59, 0.11));
	vec3 nevoa = mix(escuro.rgb, claro.rgb, massa * 0.85);
	nevoa = mix(nevoa, nevoa * (0.45 + luz * 1.7), rastro);
	float terra = smoothstep(0.55, 0.95, pintura.a);
	vec3 coberto = mix(pintura.rgb * 0.72, nevoa, terra);
	vec3 cor = mix(coberto, pintura.rgb, aberto);
	// O limite do explorado, riscado como as janelas do sistema.
	cor = mix(cor, holo.rgb, (1.0 - smoothstep(0.0, 0.0016, abs(campo + 0.006))) * 0.55 * terra);
	COLOR = vec4(cor, 1.0) * tom;
}
