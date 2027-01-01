shader_type sky;

// Céu pintado: degradê, sol, nuvens de contorno limpo, serra ao longe, estrelas e lua.
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform vec3 topo : source_color;
uniform vec3 horizonte : source_color;
uniform vec3 cor_sol : source_color;
uniform vec3 nuvem_clara : source_color;
uniform vec3 nuvem_escura : source_color;
uniform vec3 direcao_sol = vec3(0.0, 1.0, 0.0);
uniform vec3 direcao_lua = vec3(0.0, 1.0, 0.0);
uniform float noite = 0.0;
uniform float escuridao = 0.0; // apaga lua e estrelas

float sorte(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float nuvem(vec2 p) {
	float grande = textureLod(ruido, p * 0.055 + vec2(TIME * 0.00035, 0.0), 0.0).r;
	float media = textureLod(ruido, p * 0.17 + vec2(TIME * 0.0009, 0.3), 0.0).g;
	float fina = textureLod(ruido, p * 0.55 + vec2(0.0, TIME * 0.0012), 0.0).b;
	return grande * 0.58 + media * 0.30 + fina * 0.12;
}

void sky() {
	vec3 d = EYEDIR;
	float alto = max(d.y, 0.0);
	vec3 cor = mix(horizonte, topo, pow(smoothstep(0.0, 0.75, alto), 0.62));

	// Clarão em volta do sol e disco.
	float perto_sol = max(dot(d, direcao_sol), 0.0);
	cor += cor_sol * (pow(perto_sol, 6.0) * 0.22 + pow(perto_sol, 60.0) * 0.45) * (1.0 - noite);
	float disco = smoothstep(0.99925, 0.99955, perto_sol) * (1.0 - noite);

	float acesa = noite * (1.0 - escuridao);
	if (acesa > 0.01) {
		vec2 g = vec2(atan(d.x, d.z) * 95.0, asin(clamp(d.y, -1.0, 1.0)) * 120.0);
		vec2 casa = floor(g);
		float s = sorte(casa);
		float brilho = smoothstep(0.22, 0.0, length(fract(g) - 0.5 - 0.3 * (vec2(sorte(casa + 3.0), sorte(casa + 7.0)) - 0.5)) / (0.35 + 0.65 * fract(s * 37.0)));
		float pisca = 0.7 + 0.3 * sin(TIME * 2.0 + s * 90.0);
		cor += vec3(0.85, 0.92, 1.0) * brilho * step(0.945, s) * pisca * acesa * smoothstep(0.02, 0.3, d.y);
		// Faixa leitosa.
		float faixa = exp(-pow(dot(d, normalize(vec3(0.6, 0.35, -0.7))) * 4.5, 2.0));
		cor += vec3(0.20, 0.24, 0.42) * faixa * acesa * textureLod(ruido, d.xz * 0.9, 0.0).r * 0.7;
		float lua = dot(d, direcao_lua);
		cor += vec3(0.35, 0.45, 0.75) * pow(max(lua, 0.0), 90.0) * 0.5 * acesa;
		float cratera = textureLod(ruido, d.xy * 3.0 + d.zz, 0.0).r;
		cor = mix(cor, vec3(0.93, 0.95, 1.0) * mix(0.78, 1.0, smoothstep(0.42, 0.55, cratera)), smoothstep(0.9985, 0.99865, lua) * acesa);
	}
	cor = mix(cor, vec3(1.0, 0.97, 0.88) * 1.6, disco);

	if (d.y > 0.01) {
		vec2 p = d.xz / (d.y + 0.16) * 3.0;
		float n = nuvem(p);
		float corpo = smoothstep(0.525, 0.575, n);
		vec3 lado = mix(direcao_sol, direcao_lua, step(0.5, noite));
		float luz = smoothstep(-0.03, 0.07, n - nuvem(p + lado.xz * 0.55));
		vec3 c = mix(nuvem_escura, nuvem_clara, luz * 0.75 + 0.25 * smoothstep(0.70, 0.56, n));
		c += cor_sol * pow(perto_sol, 10.0) * 0.35 * (1.0 - noite);
		cor = mix(cor, c, corpo * smoothstep(0.02, 0.16, d.y) * 0.95);
	}

	// Duas serras ao longe, sumindo no ar.
	float volta = atan(d.x, d.z) / 6.2831853;
	float serra_a = 0.05 + 0.13 * textureLod(ruido, vec2(volta * 2.0, 0.21), 0.0).r + 0.02 * textureLod(ruido, vec2(volta * 9.0, 0.6), 0.0).g;
	float serra_b = 0.01 + 0.12 * textureLod(ruido, vec2(volta * 3.0, 0.77), 0.0).g + 0.02 * textureLod(ruido, vec2(volta * 14.0, 0.1), 0.0).r;
	cor = mix(cor, mix(horizonte, topo * 0.75, 0.42), smoothstep(0.003, -0.003, d.y - serra_a));
	cor = mix(cor, mix(horizonte, topo * 0.45, 0.62), smoothstep(0.003, -0.003, d.y - serra_b));
	cor = mix(horizonte, cor, smoothstep(-0.02, 0.10, d.y));
	COLOR = cor;
}
