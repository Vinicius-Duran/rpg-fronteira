shader_type spatial;

// Telha do kit em outra cor: troca só o vermelho da textura, preservando sombra pintada e musgo.
uniform sampler2D textura : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D relevo : hint_normal, filter_linear_mipmap_anisotropic;
uniform vec4 cor : source_color = vec4(0.7, 0.3, 0.2, 1.0);

void fragment() {
	vec3 base = texture(textura, UV).rgb;
	float telha = smoothstep(-0.05, 0.10, base.r - base.g);
	float claridade = dot(base, vec3(0.5, 0.35, 0.15)) / 0.22;
	ALBEDO = mix(base * vec3(0.8, 0.7, 0.5), cor.rgb * claridade, telha);
	NORMAL_MAP = texture(relevo, UV).rgb;
	ROUGHNESS = 0.85;
}
