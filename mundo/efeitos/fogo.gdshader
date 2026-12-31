shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Labareda de desenho: três faixas de cor recortadas por ruído que sobe, sempre de frente.
uniform vec4 fora : source_color = vec4(0.95, 0.22, 0.03, 1.0);
uniform vec4 meio : source_color = vec4(1.0, 0.55, 0.08, 1.0);
uniform vec4 dentro : source_color = vec4(1.0, 0.92, 0.55, 1.0);
uniform float velocidade = 1.6;

void vertex() {
	float largura = length(MODEL_MATRIX[0].xyz);
	float altura = length(MODEL_MATRIX[1].xyz);
	vec3 lado = normalize(vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(lado * largura, 0.0), vec4(0.0, altura, 0.0, 0.0), vec4(cross(lado, vec3(0.0, 1.0, 0.0)), 0.0), MODEL_MATRIX[3]);
}

float grao(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453);
}

float ruido(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(grao(i), grao(i + vec2(1.0, 0.0)), f.x), mix(grao(i + vec2(0.0, 1.0)), grao(i + 1.0), f.x), f.y);
}

void fragment() {
	float alto = 1.0 - UV.y;
	float x = (UV.x - 0.5) * 2.0;
	float t = TIME * velocidade + NODE_POSITION_WORLD.x;
	float n = ruido(vec2(x * 2.2, alto * 2.4 - t * 1.7)) * 0.65 + ruido(vec2(x * 5.0 + 9.0, alto * 5.0 - t * 3.1)) * 0.35;
	x += (n - 0.5) * 0.7 * alto;
	float corpo = 1.0 - abs(x) / mix(0.75, 0.12, pow(alto, 0.8));
	float chama = corpo * 0.75 + (n - 0.5) * 1.3 - alto * alto * 0.65;
	if (chama < 0.05) {
		discard;
	}
	ALBEDO = chama > 0.42 ? dentro.rgb : (chama > 0.2 ? meio.rgb : fora.rgb);
	ALPHA = smoothstep(0.0, 0.08, UV.y) * smoothstep(1.0, 0.94, UV.y) > 0.0 ? 0.95 : 0.0;
}
