shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Poça de sombra por onde Lycaon some e volta: negra, de borda viva, com dois olhos acesos lá embaixo.
uniform float aberta = 0.0;
uniform vec2 rumo = vec2(0.0, 1.0); // para onde corre, no plano do mundo
uniform vec4 fio : source_color = vec4(0.28, 0.5, 1.0, 1.0);
uniform vec4 olho : source_color = vec4(1.0, 0.16, 0.08, 1.0);
uniform vec2 tamanho = vec2(1.0);
varying vec2 ponto;

void vertex() {
	ponto = VERTEX.xz * 2.0;
}

void fragment() {
	float angulo = atan(ponto.y, ponto.x);
	float ondas = 0.07 * sin(angulo * 5.0 + TIME * 3.0) + 0.05 * sin(angulo * 9.0 - TIME * 4.3) + 0.04 * sin(angulo * 14.0 + TIME * 6.1);
	float raio = length(ponto) / max(aberta * (0.84 + ondas), 0.001);
	float dentro = 1.0 - smoothstep(0.92, 1.0, raio);
	float borda = smoothstep(0.72, 0.97, raio) * dentro;
	vec2 frente = normalize(rumo + vec2(0.0, 0.0001));
	vec2 p = vec2(dot(ponto, vec2(-frente.y, frente.x)), dot(ponto, frente)) / max(aberta, 0.001);
	vec2 fenda = vec2(abs(p.x) - 0.20, (p.y - 0.22 - (abs(p.x) - 0.20) * 0.45) * 2.6);
	float olhos = (1.0 - smoothstep(0.06, 0.10, length(fenda))) * step(0.05, aberta);
	float redemoinho = 0.5 + 0.5 * sin(angulo * 3.0 + raio * 9.0 - TIME * 5.0);
	ALBEDO = mix(mix(vec3(0.006, 0.01, 0.03), fio.rgb * 0.16, redemoinho * raio * 0.6), fio.rgb, borda * 0.8);
	ALBEDO = mix(ALBEDO, olho.rgb * 2.0, olhos);
	ALPHA = dentro * 0.97;
}
