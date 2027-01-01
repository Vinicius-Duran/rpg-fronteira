shader_type spatial;
render_mode cull_back, specular_disabled;

// Chão de fora: mistura grama, terra, chão de mata e rocha. A cor do vértice traz distâncias, não
// máscaras (ver ferramentas/mundo/assar.gd): distância interpola bem numa grade de 2 m, e o ruído
// recorta a borda aqui.
//   r = distância ao caminho / 16 m    g = distância à água / 16 m
//   b = quanto é mata                  a = 0,5 + distância à lavoura / 32 m (menor que 0,5: dentro)
uniform sampler2D grama : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D terra : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mata : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rocha : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;

global uniform float perda_de_cor; // 0 = cor normal, 1 = quase cinza (caçada de Lycaon, ver Ceu)

varying vec3 mundo;
varying vec3 normal_mundo;

void vertex() {
	mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	normal_mundo = NORMAL;
}

void fragment() {
	vec2 p = mundo.xz;
	vec3 largo = texture(ruido, p / 140.0).rgb;
	vec3 medio = texture(ruido, p / 31.0).rgb;
	float fino = texture(ruido, p / 6.0).r - 0.5;
	float d_caminho = COLOR.r * 16.0;
	float d_agua = COLOR.g * 16.0;
	float d_lavoura = (COLOR.a - 0.5) * 32.0;

	// Duas escalas com giro diferente quebram a repetição.
	vec3 c_grama = mix(texture(grama, p / 4.0).rgb, texture(grama, mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p / 11.0).rgb, 0.4);
	c_grama *= mix(vec3(0.80, 0.98, 0.72), vec3(1.22, 1.08, 0.78), smoothstep(0.25, 0.75, largo.r));
	c_grama *= mix(0.80, 1.06, medio.g);
	c_grama = mix(vec3(dot(c_grama, vec3(0.3, 0.6, 0.1))), c_grama, 0.82);
	vec3 c_mata = texture(mata, p / 4.5).rgb * mix(vec3(0.85, 1.0, 0.85), vec3(1.25, 1.12, 0.9), medio.r);
	c_mata = mix(c_mata, c_grama * 0.72, smoothstep(0.52, 0.66, medio.g + fino * 0.35));
	vec3 cor = mix(c_grama, c_mata, smoothstep(0.32, 0.62, COLOR.b + (medio.r - 0.5) * 0.7));

	vec3 c_terra = mix(texture(terra, p / 5.0).rgb, texture(terra, p.yx / 13.0).rgb, 0.35);
	c_terra *= mix(1.0, 0.78, COLOR.b);
	// Manchas de terra batida soltas no mato.
	cor = mix(cor, c_terra * 0.95, 0.75 * smoothstep(0.66, 0.76, medio.r + fino * 0.4));

	// Lavoura: sulcos ao longo de x.
	float arado = 1.0 - smoothstep(-0.3, 0.5, d_lavoura + fino * 1.5);
	float sulco = sin(p.y * 6.2831853 / 1.1);
	cor = mix(cor, c_terra * vec3(0.72, 0.62, 0.55) * (0.86 + 0.26 * sulco), arado);

	// Beira d'água: barro escuro e seixo.
	float beira = 1.0 - smoothstep(2.6, 5.2, d_agua + fino * 3.0);
	cor = mix(cor, c_terra * vec3(0.70, 0.68, 0.62), beira);

	// Caminho, com trilhos mais claros no meio e capim avançando pelas bordas.
	float borda = d_caminho + fino * 2.6 + (medio.g - 0.5) * 1.4;
	float caminho = 1.0 - smoothstep(1.7, 2.5, borda);
	vec3 c_caminho = c_terra * (1.12 - 0.16 * smoothstep(0.9, 1.5, abs(d_caminho - 0.1)));
	cor = mix(cor, cor * 0.72, (1.0 - smoothstep(2.4, 3.6, borda)) * (1.0 - caminho));
	cor = mix(cor, c_caminho, caminho);

	// Rocha onde é íngreme, projetada pelos lados para não esticar.
	vec3 pesos = pow(abs(normal_mundo), vec3(5.0));
	pesos /= pesos.x + pesos.y + pesos.z;
	vec3 c_rocha = texture(rocha, mundo.zy / vec2(11.0, 24.0)).rgb * pesos.x + texture(rocha, p / 15.0).rgb * pesos.y + texture(rocha, mundo.xy / vec2(11.0, 24.0)).rgb * pesos.z;
	c_rocha = mix(vec3(0.34), c_rocha, 0.5) * mix(vec3(0.66, 0.70, 0.78), vec3(0.94, 0.84, 0.72), largo.g);
	// Camadas deitadas, como rocha sedimentar.
	c_rocha *= mix(0.62, 1.12, smoothstep(0.32, 0.62, texture(ruido, vec2((p.x + p.y) * 0.35, mundo.y * 3.2) / 60.0).r));
	float ingreme = 1.0 - normal_mundo.y;
	float pedra = smoothstep(0.17, 0.27, ingreme + (medio.r - 0.5) * 0.16 + fino * 0.08);
	// Musgo nas partes menos íngremes do paredão.
	c_rocha = mix(c_rocha, c_grama * 0.7, 0.7 * smoothstep(0.55, 0.7, medio.g + fino * 0.3) * (1.0 - smoothstep(0.35, 0.6, ingreme)));
	cor = mix(cor, c_rocha, pedra);

	ALBEDO = mix(cor, dot(cor, vec3(0.3, 0.6, 0.1)) * vec3(0.84, 0.96, 1.20), perda_de_cor * 0.85);
	ROUGHNESS = 1.0;
}
