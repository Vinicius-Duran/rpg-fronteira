shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Lua crescente: fio branco na frente, corpo azul em chamas que se desfaz para trás e contorno escuro.
uniform float forca = 1.0;

float acaso(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float ruido(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(acaso(i), acaso(i + vec2(1.0, 0.0)), f.x), mix(acaso(i + vec2(0.0, 1.0)), acaso(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	float chama = ruido(vec2(UV.x * 14.0, UV.y * 3.0 + TIME * 9.0)) * 0.6 + ruido(vec2(UV.x * 30.0, UV.y * 6.0 + TIME * 16.0)) * 0.4;
	float corpo = UV.y - (1.0 - UV.y) * chama * 0.9;
	float dentro = step(0.12, corpo);
	float contorno = 1.0 - max(step(0.965, UV.y), 1.0 - smoothstep(0.14, 0.32, corpo));
	float fio = smoothstep(0.78, 0.9, UV.y);
	vec3 azul = mix(vec3(0.02, 0.10, 0.75), vec3(0.25, 0.75, 1.0), smoothstep(0.2, 0.75, corpo));
	vec3 cor = mix(azul * 1.5, vec3(2.2), fio);
	ALBEDO = mix(vec3(0.01, 0.01, 0.05), cor, contorno);
	ALPHA = dentro * forca;
}
