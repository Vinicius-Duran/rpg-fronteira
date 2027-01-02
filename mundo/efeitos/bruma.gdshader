shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Véu de névoa iluminada por trás, atravessado no túnel: mais denso junto do chão e sumindo perto da câmera.
uniform vec3 cor : source_color = vec3(1.0, 0.86, 0.55);
uniform float forca = 0.4;
uniform sampler2D ruido : repeat_enable, filter_linear_mipmap;
uniform sampler2D fundo : hint_depth_texture, repeat_disable, filter_nearest;
varying vec3 mundo;

void vertex() {
	mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = vec2(mundo.x + mundo.z, mundo.y) * 0.07;
	float n = texture(ruido, uv + vec2(TIME * 0.011, -TIME * 0.006)).r * 0.6 + texture(ruido, uv * 2.1 - vec2(TIME * 0.017, 0.0)).r * 0.4;
	vec2 c = UV * 2.0 - 1.0;
	float borda = (1.0 - smoothstep(0.45, 1.0, length(c * vec2(1.0, 0.8))));
	float z = texture(fundo, SCREEN_UV).r;
	vec4 atras = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
	ALBEDO = cor;
	ALPHA = borda * smoothstep(0.30, 0.72, n) * mix(0.45, 1.0, UV.y) * forca * smoothstep(0.0, 0.9, VERTEX.z - atras.z / atras.w) * smoothstep(1.0, 4.0, -VERTEX.z);
}
