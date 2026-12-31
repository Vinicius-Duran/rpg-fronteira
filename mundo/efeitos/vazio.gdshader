shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_opaque, cull_disabled, shadows_disabled, fog_disabled;
// O espaço do Vazio Ilimitado, pintado pela direção do olhar: por fora a esfera já parece uma janela
// para ele. Riscos de luz correm para um centro escuro cercado por um anel; tudo desliza, nada pisca.
uniform vec3 centro = vec3(0.0, 0.3, -1.0);

float sorteio(vec2 p) {
	// Com inteiros: a versão com seno varia entre células vizinhas e deixa arestas no céu.
	uvec2 q = uvec2(ivec2(p)) * uvec2(1597334673u, 3812015801u);
	return float((q.x ^ q.y) * 1597334673u) / 4294967295.0;
}

float ruido(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(sorteio(i), sorteio(i + vec2(1.0, 0.0)), f.x), mix(sorteio(i + vec2(0.0, 1.0)), sorteio(i + vec2(1.0)), f.x), f.y);
}

float riscos(float angulo, float funil, float colunas, float passo, float semente) {
	float x = angulo / TAU * colunas;
	float coluna = mod(floor(x), colunas);
	float sorte = sorteio(vec2(coluna, semente));
	float corrida = fract(funil * 0.35 + TIME * passo * (0.5 + sorte) + sorte * 7.0);
	float comprido = smoothstep(0.0, 0.5, corrida) * (1.0 - smoothstep(0.5, 0.55, corrida));
	return smoothstep(0.5, 0.0, abs(fract(x) - 0.5) * (2.0 + 5.0 * sorte)) * comprido * step(0.45, sorte);
}

void fragment() {
	vec3 olhar = normalize((INV_VIEW_MATRIX * vec4(-VIEW, 0.0)).xyz);
	vec3 frente = normalize(centro);
	vec3 lado = normalize(cross(frente, vec3(0.0, 1.0, 0.0)));
	vec3 alto = cross(lado, frente);
	float longe = acos(clamp(dot(olhar, frente), -1.0, 1.0)); // 0 no centro, PI atrás
	float angulo = atan(dot(olhar, alto), dot(olhar, lado)) + PI;
	float funil = log(longe + 0.02) * 2.0;
	vec3 cor = mix(vec3(0.002, 0.003, 0.012), vec3(0.008, 0.005, 0.028), ruido(vec2(longe * 3.0, sin(angulo) * 2.0) + TIME * 0.05));
	float nuvem = ruido(vec2(cos(angulo), sin(angulo)) * 2.5 + vec2(funil - TIME * 0.25, 0.0));
	cor += vec3(0.012, 0.03, 0.10) * nuvem * nuvem * smoothstep(2.4, 0.4, longe);
	float r = riscos(angulo, funil, 90.0, 0.30, 1.0) + riscos(angulo, funil, 150.0, 0.45, 5.0) * 0.7;
	cor += mix(vec3(0.35, 0.6, 1.0), vec3(1.0), 0.45) * r * smoothstep(0.30, 0.9, longe) * (1.0 - smoothstep(2.2, 3.0, longe));
	float anel = exp(-abs(longe - 0.27) * 34.0) + 0.12 * exp(-abs(longe - 0.27) * 9.0);
	cor += mix(vec3(0.45, 0.7, 1.0), vec3(1.0), exp(-abs(longe - 0.27) * 60.0)) * anel * (0.75 + 0.25 * sin(angulo * 2.0 - TIME * 1.2));
	cor *= smoothstep(0.20, 0.26, longe);
	ALBEDO = cor;
}
