class_name Rastro
extends MeshInstance3D
## Fita de luz varrida por dois pontos presos a um nó (fio de lâmina, garra, olho). Liga e desliga
## por "ativo"; as amostras antigas somem sozinhas.

const DURACAO := 0.22

var ativo: bool = false
var _alvo: Node3D
var _pontas: Array[Vector3]
var _cor: Color
var _amostras: Array = [] # [a, b, idade]

static func criar(alvo: Node3D, a: Vector3, b: Vector3, cor: Color) -> Rastro:
	var rastro := Rastro.new()
	rastro._alvo = alvo
	rastro._pontas = [a, b]
	rastro._cor = cor
	rastro.top_level = true
	rastro.mesh = ImmediateMesh.new()
	rastro.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	rastro.material_override = material
	alvo.add_child(rastro)
	return rastro

func colorir(cor: Color) -> void:
	_cor = cor

func _process(delta: float) -> void:
	global_transform = Transform3D.IDENTITY
	for amostra in _amostras:
		amostra[2] += delta
	while not _amostras.is_empty() and _amostras[0][2] > DURACAO:
		_amostras.pop_front()
	if ativo:
		_amostras.append([_alvo.global_transform * _pontas[0], _alvo.global_transform * _pontas[1], 0.0])
	var malha: ImmediateMesh = mesh
	malha.clear_surfaces()
	if _amostras.size() < 2:
		return
	malha.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for amostra in _amostras:
		var forca := 1.0 - float(amostra[2]) / DURACAO
		malha.surface_set_color(Color(_cor, 0.05 * forca))
		malha.surface_add_vertex(amostra[0])
		malha.surface_set_color(Color(_cor.lerp(Color.WHITE, forca * 0.5), forca * 0.85))
		malha.surface_add_vertex(amostra[1])
	malha.surface_end()
