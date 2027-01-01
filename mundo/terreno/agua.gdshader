shader_type spatial;
render_mode cull_disabled, depth_draw_never;

// Água rasa de desenho: tinta pela profundidade, espuma na beira e brilhos que correm com o fluxo
// (UV.y cresce rio abaixo, em metros).
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform sampler2D fundo : hint_depth_texture, filter_nearest;
uniform vec3 raso : source_color = vec3(0.16, 0.50, 0.50);
uniform vec3 funda : source_color = vec3(0.03, 0.20, 0.32);
uniform float correnteza = 0.9;
uniform float cascata = 0.0;

void fragment() {
	float z_tela = texture(fundo, SCREEN_UV).r;
	vec4 atras = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z_tela, 1.0);
	float agua = max((-atras.z / atras.w) - (-VERTEX.z), 0.0);
	vec2 corrente = vec2(0.0, -TIME * correnteza);
	float a = texture(ruido, (UV + corrente) / vec2(7.0, 11.0)).r;
	float b = texture(ruido, (UV * 1.7 + corrente * 1.4 + 3.1) / vec2(5.0, 9.0)).g;
	float risco = smoothstep(0.60, 0.66, a * 0.5 + b * 0.5);
	float espuma = 1.0 - smoothstep(0.02, 0.22 + 0.25 * (b - 0.3), agua);
	espuma = max(espuma, cascata * smoothstep(0.40, 0.62, a * 0.6 + b * 0.4));
	vec3 cor = mix(raso, funda, smoothstep(0.1, 2.6, agua));
	float rasante = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	cor = mix(cor, vec3(0.42, 0.68, 0.80), rasante * 0.45);
	ALBEDO = mix(cor + risco * 0.16, vec3(0.92, 0.97, 0.98), espuma);
	ALPHA = mix(mix(0.55, 0.93, smoothstep(0.0, 1.4, agua)), 0.95, max(espuma, cascata * 0.8));
	ROUGHNESS = 0.25;
	SPECULAR = 0.3;
}
