shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Piso do Vazio: anéis de luz fracos que se abrem devagar, só para dar onde pisar.
uniform vec2 tamanho = vec2(1.0);
varying vec2 ponto;

void vertex() {
	ponto = VERTEX.xz * tamanho;
}

void fragment() {
	float d = length(ponto);
	float anel = pow(0.5 + 0.5 * cos((d - TIME * 0.7) * 2.6), 14.0);
	float borda = 1.0 - smoothstep(tamanho.x * 0.25, tamanho.x * 0.5, d);
	ALBEDO = vec3(0.25, 0.45, 1.0);
	ALPHA = (anel * 0.16 + 0.012) * borda;
}
