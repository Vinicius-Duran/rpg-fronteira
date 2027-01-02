shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;
// A mata do outro lado do túnel. Cada camada é um plano imaginário atrás da malha: quem anda vê os troncos
// de perto correrem na frente dos de longe, como se houvesse fundo de verdade.
uniform vec3 sol : source_color = vec3(1.0, 0.86, 0.55);
uniform vec3 mata : source_color = vec3(0.2, 0.34, 0.12);
uniform float noite = 0.0;
uniform sampler2D ruido : repeat_enable, filter_linear_mipmap;
varying vec3 local;
varying vec3 olho;

float acaso(float n) {
	return fract(sin(n * 91.345) * 47453.545);
}

void vertex() {
	local = VERTEX;
	olho = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

// Quanto do ponto é tronco, chão ou copa da camada.
float camada(vec2 p, float k, float largura) {
	float torto = (texture(ruido, vec2(p.y * 0.05 + k * 0.3, k * 0.17)).r - 0.5) * 0.9;
	float x = (p.x + torto) / largura + k * 3.7;
	float n = floor(x);
	float meio = 0.3 + 0.4 * acaso(n + k * 17.0);
	float grosso = largura * (0.07 + 0.07 * acaso(n * 2.3 + k)) * (1.0 + 0.7 * exp(-max(p.y, 0.0) * 1.1));
	float tronco = 1.0 - smoothstep(grosso - 0.05, grosso + 0.03, abs(fract(x) - meio) * largura);
	float relva = pow(abs(fract(p.x * 2.7 + k) - 0.5) * 2.0, 3.0) * 0.5 * acaso(floor(p.x * 2.7 + k) + k);
	float chao = (texture(ruido, vec2(p.x * 0.035 + k * 0.41, 0.3)).r - 0.35) * 1.6 + relva;
	float copa = 4.6 + k * 0.5 - (texture(ruido, p * 0.06 + k * 0.23).r - 0.5) * 5.0 - (texture(ruido, p * 0.31 + k).r - 0.5) * 2.2;
	return max(tronco, max(1.0 - smoothstep(chao - 0.03, chao + 0.05, p.y), smoothstep(copa - 0.12, copa + 0.12, p.y)));
}

void fragment() {
	vec3 raio = local - olho;
	vec2 passo = raio.xy / max(-raio.z, 0.05);
	vec2 alvo = vec2(0.6, 3.0); // de onde vem a luz
	vec2 p = local.xy + passo * 26.0;
	float longe = length((p - alvo) * vec2(0.75, 1.0));
	float clarao = exp(-longe * 0.28);
	vec3 bruma = mix(mata * 1.2, sol, 0.28);
	vec3 cor = mix(bruma, sol * 1.1, clarao);
	for (int i = 0; i < 4; i++) {
		float perto = float(i) / 3.0; // 0 é a última fileira
		float fundo = mix(19.0, 1.6, pow(perto, 0.7));
		vec2 q = local.xy + passo * fundo;
		vec3 tinta = mix(bruma * 0.72, mata * 0.22, pow(perto, 0.5));
		tinta = mix(tinta, sol, 0.16 * exp(-length(q - alvo) * 0.45)); // a luz come a borda de quem está na frente dela
		cor = mix(cor, tinta, camada(q, float(i) * 1.31 + 0.6, mix(3.4, 2.5, perto)));
	}
	// Feixes que descem da claridade por entre os troncos.
	vec2 r = local.xy + passo * 9.0 - alvo;
	float volta = atan(r.x, -r.y);
	float feixe = smoothstep(0.50, 0.72, texture(ruido, vec2(volta * 0.42 + TIME * 0.006, 0.6 + TIME * 0.004)).r);
	cor += sol * feixe * exp(-length(r) * 0.22) * mix(0.20, 0.20, noite);
	// Vaga-lumes.
	vec2 v = local.xy + passo * 3.0 + vec2(sin(TIME * 0.31), cos(TIME * 0.23)) * 0.35;
	vec2 casa = floor(v * 1.3);
	float s = acaso(casa.x * 7.1 + casa.y * 3.3);
	float ponto = length(fract(v * 1.3) - vec2(0.3 + 0.4 * s, 0.3 + 0.4 * acaso(s * 9.0)));
	cor += vec3(0.9, 1.0, 0.45) * smoothstep(0.07, 0.0, ponto) * step(0.5, s) * noite * (0.5 + 0.5 * sin(TIME * 1.7 + s * 40.0)) * 1.6;
	ALBEDO = cor;
}
