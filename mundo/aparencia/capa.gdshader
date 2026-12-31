shader_type spatial;
render_mode cull_disabled;
// Pano com a mesma luz em faixas do desenho.gdshader, que balança com o vento e fica para trás
// quando o dono corre.
uniform vec4 cor : source_color = vec4(0.45, 0.04, 0.07, 1.0);
uniform vec4 forro : source_color = vec4(0.16, 0.03, 0.05, 1.0);
uniform vec4 barra : source_color = vec4(0.86, 0.62, 0.20, 1.0);
uniform float arrasto = 0.0; // 0 parado, 1 correndo

void vertex() {
	float solto = UV.y * UV.y;
	float onda = sin(TIME * 2.6 + UV.y * 4.0 + UV.x * 3.0) * 0.05 + sin(TIME * 4.3 + UV.x * 9.0) * 0.02;
	VERTEX.z -= solto * (arrasto * 0.75 - onda * (1.0 + 2.0 * arrasto));
	VERTEX.y += solto * arrasto * 0.3;
}

void fragment() {
	vec3 pano = FRONT_FACING ? cor.rgb : forro.rgb;
	float faixa = step(0.03, UV.x) * step(UV.x, 0.075) + step(0.925, UV.x) * step(UV.x, 0.97);
	ALBEDO = FRONT_FACING ? mix(pano, barra.rgb, clamp(faixa, 0.0, 1.0)) : pano;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	float faixa = ceil(max(clamp(dot(NORMAL, LIGHT), 0.0, 1.0), 0.08) * 3.0) / 3.0;
	DIFFUSE_LIGHT += faixa * ATTENUATION * LIGHT_COLOR / PI;
}
