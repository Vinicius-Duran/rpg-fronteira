shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Muralha de névoa (cilindro) e bruma rasteira (disco), com o mesmo ruído andando em duas camadas.
uniform sampler2D ruido : repeat_enable, filter_linear_mipmap;
uniform sampler2D fundo : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec4 cor : source_color = vec4(0.10, 0.14, 0.27, 1.0);
uniform vec4 clara : source_color = vec4(0.30, 0.38, 0.60, 1.0);
uniform float forca = 1.0;
uniform bool rasteira = false;
varying vec3 local;
varying flat float de_fora;

void vertex() {
	local = VERTEX;
	vec3 camera = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	de_fora = step(25.0, length(camera.xz));
}

void fragment() {
	// De fora, o lado de lá da muralha seria pintado por cima do lado de cá.
	if (!rasteira && de_fora > 0.5 && !FRONT_FACING) {
		discard;
	}
	vec2 uv = rasteira ? local.xz * 0.035 : vec2(UV.x * 7.0, local.y * 0.055);
	vec2 vento = rasteira ? vec2(TIME * 0.011, TIME * 0.006) : vec2(TIME * 0.016, -TIME * 0.010);
	float a = texture(ruido, uv + vento).r;
	float b = texture(ruido, uv * 2.0 - vento * 1.7 + 0.37).r;
	float n = a * 0.65 + b * 0.35;
	float corpo;
	if (rasteira) {
		// De raspão o disco viraria um risco no horizonte.
		corpo = smoothstep(0.03, 0.22, abs(dot(VIEW, NORMAL))) * smoothstep(0.40, 0.75, n) * 0.55 * (1.0 - smoothstep(0.9, 1.0, length(local.xz) / 25.0));
	} else {
		float alto = local.y / 18.0 + 0.5; // 0 no chão, 1 no topo
		corpo = 1.0 - smoothstep(0.30, 1.0, alto + (n - 0.5) * 1.1);
	}
	float z = texture(fundo, SCREEN_UV).r;
	vec4 atras = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
	float folga = VERTEX.z - atras.z / atras.w;
	ALBEDO = mix(cor.rgb, clara.rgb, smoothstep(0.35, 0.75, n) * 0.8);
	ALPHA = corpo * forca * smoothstep(0.0, rasteira ? 0.5 : 1.5, folga) * smoothstep(0.3, 3.0, -VERTEX.z);
}
