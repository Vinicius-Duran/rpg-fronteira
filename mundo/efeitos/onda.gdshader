shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
// Anel de impacto que corre pelo chão.
uniform vec4 cor : source_color = vec4(1.0);
uniform float progresso = 0.0;
varying vec2 ponto;

void vertex() {
	ponto = VERTEX.xz * 2.0;
}

void fragment() {
	float d = length(ponto);
	float angulo = atan(ponto.y, ponto.x);
	float serra = 0.03 * sin(angulo * 23.0) + 0.02 * sin(angulo * 41.0 + 1.7);
	float anel = smoothstep(progresso - 0.22, progresso, d + serra) * (1.0 - smoothstep(progresso, progresso + 0.02, d + serra));
	ALBEDO = cor.rgb * mix(1.0, 1.8, anel);
	ALPHA = anel * (1.0 - progresso) * cor.a;
	if (d > 1.0) discard;
}
