shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Feixe de sol entre as copas: faixa que some nas bordas, de perto e de longe, com poeira subindo.
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform vec3 cor : source_color = vec3(1.0, 0.86, 0.52);
uniform float forca = 0.0; // quanto há de sol (ver alvorada.gd)

varying float longe;
varying float sorte;

void vertex() {
	sorte = fract(sin(dot(MODEL_MATRIX[3].xz, vec2(12.9898, 78.233))) * 43758.5453);
	longe = distance((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, CAMERA_POSITION_WORLD);
}

void fragment() {
	float lados = pow(sin(UV.x * PI), 2.0);
	float alto = smoothstep(0.0, 0.22, UV.y) * smoothstep(1.0, 0.45, UV.y);
	float po = texture(ruido, vec2(UV.x * 0.5 + sorte, UV.y * 0.35 - TIME * 0.012)).r;
	float risco = 0.55 + 0.45 * texture(ruido, vec2(UV.x * 1.3 + sorte * 3.0 + TIME * 0.006, 0.3)).g;
	float some = smoothstep(2.0, 9.0, longe) * (1.0 - smoothstep(55.0, 85.0, longe));
	ALBEDO = cor;
	ALPHA = lados * alto * risco * mix(0.5, 1.2, po) * some * forca * 0.34;
}
