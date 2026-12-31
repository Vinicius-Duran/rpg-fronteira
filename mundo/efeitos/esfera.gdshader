shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled;
// Bola de energia: miolo branco, casca da cor, superfície fervendo.
uniform vec4 cor : source_color = vec4(0.12, 0.5, 1.0, 1.0);
uniform float miolo = 0.4;
uniform float forca = 1.0;

void vertex() {
	float ferve = sin(VERTEX.x * 9.0 + TIME * 23.0) * sin(VERTEX.y * 11.0 - TIME * 31.0) + sin(VERTEX.z * 13.0 + TIME * 27.0) * 0.5;
	VERTEX += NORMAL * ferve * 0.014;
}

void fragment() {
	float centro = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float branco = smoothstep(1.0 - miolo - 0.15, 1.0 - miolo + 0.2, centro);
	ALBEDO = mix(cor.rgb * 1.25, vec3(1.5), branco);
	ALPHA = smoothstep(0.0, 0.5, centro) * forca;
}
