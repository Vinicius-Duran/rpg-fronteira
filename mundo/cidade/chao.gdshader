shader_type spatial;

// Chão da cidade: calçamento, terra batida e mato, conforme o mapa pintado por firstia.gd
// (R = calçamento, G = terra). O ruído quebra a borda reta do mapa.
uniform sampler2D mapa : filter_linear, repeat_disable;
uniform sampler2D pedra : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D pedra_relevo : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 origem;
uniform vec2 tamanho;

varying vec2 lugar;

float sorteio(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float ruido(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(sorteio(i), sorteio(i + vec2(1.0, 0.0)), f.x),
		mix(sorteio(i + vec2(0.0, 1.0)), sorteio(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	lugar = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float grande = ruido(lugar * 0.35) * 0.6 + ruido(lugar * 1.3) * 0.4;
	float fino = ruido(lugar * 7.0) * 0.6 + ruido(lugar * 19.0) * 0.4;
	vec2 torto = vec2(ruido(lugar * 1.7), ruido(lugar * 1.7 + 31.0)) - 0.5;
	vec3 onde = texture(mapa, (lugar + torto * 0.9 - origem) / tamanho).rgb;

	vec3 mato = mix(vec3(0.10, 0.20, 0.035), vec3(0.24, 0.33, 0.07), grande) * (0.75 + 0.5 * fino);
	vec3 terra = mix(vec3(0.26, 0.18, 0.10), vec3(0.40, 0.29, 0.17), grande) * (0.80 + 0.4 * fino);
	vec4 laje = texture(pedra, lugar * 0.36);
	vec3 calcada = laje.rgb * mix(vec3(0.80, 0.80, 0.90), vec3(1.12, 1.06, 1.0), grande);
	// Musgo e terra tomam primeiro as juntas da pedra, e só depois a pedra.
	float junta = smoothstep(0.02, 0.10, laje.r - laje.b);
	calcada = mix(calcada, mix(terra, mato * 0.7, smoothstep(0.55, 0.85, grande) * 0.6) * 0.9, junta * 0.65);

	float e_terra = smoothstep(0.35, 0.65, onde.g + (fino - 0.5) * 0.5 + (grande - 0.5) * 0.5);
	float e_pedra = smoothstep(0.42, 0.58, onde.r + (fino - 0.5) * 0.25 + (grande - 0.5) * 0.35);
	ALBEDO = mix(mix(mato, terra, e_terra), calcada, e_pedra);
	NORMAL_MAP = mix(vec3(0.5, 0.5, 1.0), texture(pedra_relevo, lugar * 0.36).rgb, e_pedra);
	ROUGHNESS = mix(0.95, 0.75, e_pedra);
	SPECULAR = 0.3;
}
