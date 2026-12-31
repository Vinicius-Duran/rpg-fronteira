shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Lente voltada para a câmera: a imagem atrás é torcida e puxada para o centro, onde há uma esfera acesa.
uniform sampler2D tela : hint_screen_texture, filter_linear;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	VERTEX *= length(MODEL_MATRIX[0].xyz);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0) {
		discard;
	}
	float puxao = pow(1.0 - r, 1.5);
	float angulo = puxao * 3.5;
	vec2 girado = mat2(vec2(cos(angulo), sin(angulo)), vec2(-sin(angulo), cos(angulo))) * p;
	vec2 desvio = (girado * (1.0 + puxao) - p) * 0.13;
	vec3 fundo = texture(tela, SCREEN_UV + desvio).rgb;
	float a = atan(p.y, p.x);
	float braco = pow(0.5 + 0.5 * sin(a * 3.0 + log(r + 0.05) * 7.0 + TIME * 16.0), 4.0) * smoothstep(1.0, 0.5, r) * smoothstep(0.12, 0.3, r);
	float miolo = smoothstep(0.27, 0.24, r);
	float brilho = exp(-r * 5.0) * 1.6;
	float orla = smoothstep(0.86, 0.95, r) * smoothstep(1.0, 0.96, r);
	vec3 azul = vec3(0.08, 0.35, 1.0);
	vec3 esfera = mix(vec3(0.02, 0.12, 0.9), vec3(0.9, 0.97, 1.0), smoothstep(0.2, 0.02, length(p - vec2(-0.05, -0.06))));
	ALBEDO = mix(fundo * mix(vec3(1.0), vec3(0.12, 0.25, 0.75), puxao) + azul * (brilho + braco * 1.1 + orla * 0.5), esfera * 1.5, miolo);
	ALPHA = 1.0;
}
