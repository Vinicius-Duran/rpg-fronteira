shader_type canvas_item;
// Escurece as bordas da tela para a luz de uma suprema mandar na cena.
uniform vec4 cor : source_color = vec4(0.01, 0.03, 0.12, 1.0);
uniform float forca = 0.0;

void fragment() {
	COLOR = vec4(cor.rgb, forca * mix(0.05, 1.0, smoothstep(0.15, 0.75, distance(UV, vec2(0.5)))));
}
