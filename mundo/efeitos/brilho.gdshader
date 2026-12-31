shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled;
// Estrela de quatro pontas sempre virada para a câmera: o "agora!" de um golpe.
uniform vec4 cor : source_color = vec4(1.0);
uniform float forca = 1.0;

void vertex() {
	float escala = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * escala, INV_VIEW_MATRIX[1] * escala, INV_VIEW_MATRIX[2] * escala, MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = abs(UV * 2.0 - 1.0);
	float raios = max(0.0, 1.0 - p.x) * exp(-p.y * 26.0) + max(0.0, 1.0 - p.y) * exp(-p.x * 26.0);
	float miolo = exp(-dot(p, p) * 14.0);
	ALBEDO = mix(cor.rgb, vec3(1.0), clamp(miolo + raios * 0.4, 0.0, 1.0));
	ALPHA = clamp(raios * 0.9 + miolo, 0.0, 1.0) * forca;
}
