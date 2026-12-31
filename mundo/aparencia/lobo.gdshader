shader_type spatial;
render_mode cull_disabled, specular_disabled;
// Pelo de Lycaon: quase preto, azulado, com a luz em faixas e um fio frio na silhueta, que é o que o
// separa da noite. Com "ondular", as pontas (UV.y = 1) tremulam como chama e clareiam.
uniform vec4 cor : source_color = vec4(0.17, 0.21, 0.36, 1.0);
uniform vec4 fio : source_color = vec4(0.30, 0.52, 1.0, 1.0);
uniform float ondular = 0.0;

void vertex() {
	float solto = ondular * UV.y * UV.y;
	float t = TIME * 3.1 + VERTEX.x * 2.3;
	VERTEX += vec3(0.05 * sin(t * 0.8), 0.11 * sin(t), 0.10 * sin(t * 1.3 + VERTEX.y * 3.0)) * solto;
}

void fragment() {
	// Colado na câmera ele se desfaz em pontos, para não tapar a luta.
	float grao = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	if (grao > smoothstep(1.2, 4.0, length(VERTEX)) + 0.02) {
		discard;
	}
	vec3 normal = FRONT_FACING ? NORMAL : -NORMAL;
	NORMAL = normal;
	float borda = 1.0 - clamp(dot(normalize(normal), normalize(VIEW)), 0.0, 1.0);
	float ponta = ondular * UV.y;
	ALBEDO = mix(cor.rgb, fio.rgb * 0.45, ponta * ponta);
	EMISSION = fio.rgb * (smoothstep(0.62, 0.80, borda) * 0.32 + ponta * ponta * 0.10);
	ROUGHNESS = 1.0;
}

void light() {
	float faixa = ceil(max(dot(NORMAL, LIGHT), 0.0) * 3.0) / 3.0;
	DIFFUSE_LIGHT += faixa * ATTENUATION * LIGHT_COLOR / PI;
}
