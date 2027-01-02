shader_type spatial;
render_mode cull_back, depth_draw_always, blend_mix;
// Gel: o que está dentro e atrás aparece torcido e tingido, mais escuro onde o corpo é grosso. A borda escura
// faz o papel do contorno do desenho. O corpo ondula sozinho e balança com `inercia`, que o script empurra.
uniform sampler2D tela : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D textura_albedo : source_color, filter_linear_mipmap;
uniform vec3 inercia = vec3(0.0); // metros que o topo fica para trás, no espaço do corpo
uniform float fervura = 1.0;
uniform float contorno : hint_range(0.0, 1.0) = 1.0; // a poça do morto não tem borda
uniform float altura = 0.85;
uniform vec3 fundo : source_color = vec3(0.10, 0.34, 0.10);
instance uniform float presenca : hint_range(0.0, 1.0) = 1.0;

void vertex() {
	float h = clamp(VERTEX.y / altura, 0.0, 1.5);
	float onda = sin(VERTEX.y * 9.0 - TIME * 3.1 + VERTEX.x * 5.0) + sin(VERTEX.x * 8.0 + VERTEX.z * 7.0 + TIME * 2.3);
	VERTEX += NORMAL * onda * 0.011 * fervura * smoothstep(0.02, 0.25, h);
	VERTEX += inercia * h * h;
}

void fragment() {
	float frente = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 pele = texture(textura_albedo, UV).rgb;
	vec3 atras = texture(tela, SCREEN_UV - NORMAL.xy * 0.035 * (1.0 - frente * 0.6)).rgb;
	// Três espessuras chapadas em vez de degradê.
	float grosso = floor(smoothstep(0.15, 0.95, frente) * 3.0 + 0.5) / 3.0;
	// Gel deitado visto de raspão é chão, e não contorno.
	float para_cima = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	float borda = smoothstep(0.34, 0.26, frente) * smoothstep(0.85, 0.65, para_cima) * contorno;
	EMISSION = atras * mix(vec3(1.0), pele, mix(0.62, 0.78, grosso)) * (1.0 - borda);
	ALBEDO = mix(pele * mix(0.40, 0.13, grosso), fundo * 0.25, borda);
	ROUGHNESS = 1.0;
	ALPHA = presenca;
}

void light() {
	float intensidade = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	float faixa = ceil(max(intensidade, 0.08) * 3.0) / 3.0;
	DIFFUSE_LIGHT += faixa * ATTENUATION * LIGHT_COLOR / PI;
	// Brilho molhado, recortado.
	float lustro = step(0.965, dot(NORMAL, normalize(LIGHT + VIEW))) + 0.35 * step(0.90, dot(NORMAL, normalize(LIGHT + VIEW)));
	SPECULAR_LIGHT += min(lustro, 1.0) * 0.55 * ATTENUATION * LIGHT_COLOR / PI;
}
