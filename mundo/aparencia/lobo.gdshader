shader_type spatial;
render_mode cull_disabled, specular_disabled;
// Pelo de Lycaon: quase preto, azulado, com a luz em faixas e um fio frio na silhueta, que é o que o
// separa da noite. Com "ondular", as pontas (UV.y = 1) tremulam como chama e clareiam.
uniform vec4 cor : source_color = vec4(0.17, 0.21, 0.36, 1.0);
uniform vec4 fio : source_color = vec4(0.30, 0.52, 1.0, 1.0);
uniform float ondular = 0.0;
uniform float solidez = 1.0; // o clone de sombra deixa ver através dele
uniform float escala = 1.0; // a distância em que se abre diante da câmera acompanha o tamanho dele
uniform float clarao = 0.0; // acerto: o pelo inteiro clareia, e o que está aberto continua aberto
uniform vec3 heroi = vec3(0.0, -1000.0, 0.0); // no mundo; o corpo se abre entre ele e a câmera

void vertex() {
	float solto = ondular * UV.y * UV.y;
	float t = TIME * 3.1 + VERTEX.x * 2.3;
	VERTEX += vec3(0.05 * sin(t * 0.8), 0.11 * sin(t), 0.10 * sin(t * 1.3 + VERTEX.y * 3.0)) * solto;
}

void fragment() {
	// Colado na câmera, ou entre ela e o herói, ele se desfaz em pontos, para não tapar a luta.
	float grao = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	if (IN_SHADOW_PASS) {
		if (grao > solidez + 0.02) { // quem ainda está surgindo não projeta sombra inteira
			discard;
		}
	} else {
		vec3 ate = (VIEW_MATRIX * vec4(heroi, 1.0)).xyz;
		float ao_longo = dot(VERTEX, ate) / dot(ate, ate);
		float tapa = (1.0 - smoothstep(0.85, 1.0, ao_longo)) * (1.0 - smoothstep(1.5, 4.5, length(VERTEX - ate * ao_longo)));
		if (grao > min(smoothstep(escala, 3.0 * escala, length(VERTEX)), 1.0 - 0.92 * tapa) * solidez + 0.02) {
			discard;
		}
	}
	vec3 normal = FRONT_FACING ? NORMAL : -NORMAL;
	NORMAL = normal;
	float borda = 1.0 - clamp(dot(normalize(normal), normalize(VIEW)), 0.0, 1.0);
	borda *= float(FRONT_FACING); // por dentro, com a frente desfeita, fica escuro
	float ponta = ondular * UV.y;
	ALBEDO = mix(cor.rgb, fio.rgb * 0.45, ponta * ponta);
	EMISSION = fio.rgb * (smoothstep(0.62, 0.80, borda) * 0.32 + ponta * ponta * 0.10) + vec3(0.07, 0.10, 0.16) * clarao; // enorme, todo branco ele cegaria
	ROUGHNESS = 1.0;
}

void light() {
	float faixa = ceil(max(dot(NORMAL, LIGHT), 0.0) * 3.0) / 3.0;
	DIFFUSE_LIGHT += faixa * ATTENUATION * LIGHT_COLOR / PI;
}
