class_name Raios
extends MeshInstance3D
## Relâmpagos em zigue-zague entre pares de pontos do mundo, redesenhados várias vezes por segundo.

const TREMIDAS_POR_SEGUNDO := 24.0
const PEDACOS := 7
const SHADER := "shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec4 cor : source_color = vec4(0.12, 0.45, 1.0, 1.0);
void fragment() {
	float d = abs(UV.y * 2.0 - 1.0);
	float fio = smoothstep(0.2, 0.05, d);
	float halo = pow(1.0 - d, 2.5) * 0.9;
	ALBEDO = (mix(cor.rgb, vec3(1.0), fio) * fio * 1.6 + cor.rgb * halo) * COLOR.a;
}"

var _ate_tremer: float = 0.0

func _init() -> void:
	top_level = true # os pontos já são do mundo
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := ShaderMaterial.new()
	material.shader = Shader.new()
	material.shader.code = SHADER
	material_override = material

## `arcos`: lista de [de, até, largura]. Chame todo quadro; o desenho só muda no próprio ritmo.
func desenhar(arcos: Array, delta: float) -> void:
	_ate_tremer -= delta
	if _ate_tremer > 0.0:
		return
	_ate_tremer = 1.0 / TREMIDAS_POR_SEGUNDO
	var olho := get_viewport().get_camera_3d().global_position
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for arco in arcos:
		_arco(st, arco[0], arco[1], arco[2], olho)
	mesh = st.commit()

func apagar() -> void:
	mesh = null

func _arco(st: SurfaceTool, de: Vector3, ate: Vector3, largura: float, olho: Vector3) -> void:
	var desvio := de.distance_to(ate) * 0.16
	var pontos: Array[Vector3] = []
	for i in PEDACOS + 1:
		var t := i / float(PEDACOS)
		var solto := sin(PI * t) # as pontas ficam presas
		pontos.append(de.lerp(ate, t) + Vector3(randfn(0.0, desvio), randfn(0.0, desvio), randfn(0.0, desvio)) * solto)
	for i in PEDACOS:
		var a := pontos[i]
		var b := pontos[i + 1]
		var lado := (b - a).cross(olho - a).normalized() * largura / 2.0
		for canto in [[a - lado, 0.0], [a + lado, 1.0], [b + lado, 1.0], [a - lado, 0.0], [b + lado, 1.0], [b - lado, 0.0]]:
			st.set_color(Color.WHITE)
			st.set_uv(Vector2(0.0, canto[1]))
			st.add_vertex(canto[0])
