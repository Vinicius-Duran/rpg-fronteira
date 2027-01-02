shader_type spatial;
render_mode cull_disabled;
// Vidro opaco. A face externa da parede é +Z na peça: de que lado dela está a câmera diz se quem olha
// está na rua (reflexo escuro, aceso à noite) ou na sala (claridade do dia).
uniform float noite = 0.0;
uniform vec3 aceso : source_color = vec3(1.0, 0.62, 0.25);
uniform vec3 dia : source_color = vec3(0.78, 0.89, 1.0);

varying flat float na_sala;
varying float altura;

void vertex() {
	// O vidro da lucarna olha para +X e nunca é visto de dentro.
	na_sala = abs(NORMAL.z) > 0.5 && (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).z < -0.1 ? 1.0 : 0.0;
	altura = VERTEX.y;
}

void fragment() {
	ALBEDO = mix(vec3(0.022, 0.040, 0.073), vec3(0.02), na_sala);
	ROUGHNESS = mix(0.15, 0.6, na_sala);
	SPECULAR = mix(0.8, 0.2, na_sala);
	vec3 claridade = dia * mix(0.75, 1.25, smoothstep(1.0, 2.7, altura)) * (1.0 - noite) + vec3(0.015, 0.03, 0.075) * noite;
	EMISSION = mix(aceso * noite * 1.3, claridade, na_sala);
}
