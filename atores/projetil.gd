class_name Projetil
extends Node3D
## Flecha ou magia solta por um golpe do herói. Voa, fere quem encontrar e termina na parede, no fim do
## alcance ou, se a regra pede, numa explosão que fere em volta.

const PARADA := 2.5 # a flecha cravada fica à vista
const SHADER_RASTRO := "shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 cor : source_color;
uniform float forca = 1.0;
void fragment() {
	float eixo = 1.0 - abs(UV.x * 2.0 - 1.0);
	float v = pow(1.0 - UV.y, 1.6) * eixo * eixo * forca;
	ALBEDO = mix(cor.rgb, vec3(1.0), clamp(v - 0.5, 0.0, 1.0)) * v * 1.6;
}"

static var _shader: Shader

var _heroi: Jogador
var _golpe: Dictionary
var _regra: Dictionary
var _carga: float
var _velocidade: Vector3
var _andou: float = 0.0
var _atingidos: Array[Monstro] = []
var _feridos_no_leque: Array[Monstro] = [] # a mesma lista em todos os que saíram juntos
var _cor: Color
var _parado: float = -1.0
var _rastro: Node3D
var _comprimento: float

## Solta de `de` rumo a `alvo`; `desvio` é em radianos, para os lados.
static func soltar(heroi: Jogador, golpe: Dictionary, carga: float, de: Vector3, alvo: Vector3, desvio: float, nivel: int) -> Projetil:
	var novo := Projetil.new()
	novo._heroi = heroi
	novo._golpe = golpe
	novo._regra = golpe.projetil
	novo._carga = carga
	var rapidez := float(novo._regra.velocidade) * (1.0 + 0.3 * carga)
	var ate := alvo - de
	novo._velocidade = ate.normalized().rotated(Vector3.UP, desvio) * rapidez
	# Sobe o bastante para a queda do caminho terminar no alvo.
	novo._velocidade.y += float(novo._regra.get("queda", 0.0)) * ate.length() / rapidez / 2.0
	heroi.get_tree().root.add_child(novo)
	novo.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	novo.global_position = de
	novo._vestir(nivel)
	novo._apontar()
	novo.reset_physics_interpolation()
	return novo

func _vestir(nivel: int) -> void:
	var tamanho := float(_regra.get("tamanho", 1.0)) * (1.0 + _carga * 0.5)
	if _regra.tipo == "flecha":
		_cor = Espada.COR_FORTE if _golpe.get("forte", false) else Espada.COR_LEVE
		add_child(Forja.flecha(nivel))
		_rastro = _fita(0.05 * tamanho, 2.6 if _golpe.get("forte", false) else 1.7)
		if _golpe.get("forte", false):
			_nucleo(0.7 * tamanho)
	else:
		_cor = Forja.LUZ_CAJADO[nivel - 1]
		_nucleo(1.1 * tamanho)
		var bola := MeshInstance3D.new()
		bola.mesh = SphereMesh.new()
		bola.material_override = Efeitos._material(preload("res://mundo/efeitos/esfera.gdshader"))
		bola.material_override.set_shader_parameter("cor", _cor)
		bola.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bola.scale = Vector3.ONE * 0.26 * tamanho
		add_child(bola)
		_rastro = _fita(0.15 * tamanho, 1.5 + 0.5 * tamanho)
		Efeitos.aura(self, 0.10 * tamanho, 0.12, 14, _cor, 0.16 * tamanho, true).lifetime = 0.5
	var luz := OmniLight3D.new()
	luz.light_color = _cor
	luz.light_energy = 1.6 * tamanho / int(_regra.get("leque", 1))
	luz.omni_range = 4.0
	add_child(luz)

func _nucleo(tamanho: float) -> void:
	EfeitosCombate._chapa(self, Vector3.ZERO, tamanho, EfeitosCombate._material(EfeitosCombate.SHADER_CLARAO, _cor))

## Duas fitas cruzadas que somem para trás.
func _fita(meia: float, comprimento: float) -> Node3D:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER_RASTRO
	_comprimento = comprimento
	var material := ShaderMaterial.new()
	material.shader = _shader
	material.set_shader_parameter("cor", _cor)
	material.set_shader_parameter("forca", 1.0)
	var fita := Node3D.new()
	add_child(fita)
	for giro: float in [0.0, PI / 2.0]:
		var chapa := MeshInstance3D.new()
		chapa.mesh = QuadMesh.new()
		chapa.mesh.size = Vector2(meia * 2.0, comprimento)
		chapa.material_override = material
		chapa.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		chapa.basis = Basis(Vector3.BACK, giro) * Basis(Vector3.RIGHT, -PI / 2.0)
		chapa.position.z = comprimento / 2.0
		fita.add_child(chapa)
	fita.scale.z = 0.01
	return fita

func _apontar() -> void:
	var frente := _velocidade.normalized()
	basis = Basis.looking_at(frente, Vector3.UP if absf(frente.y) < 0.99 else Vector3.RIGHT)

func _physics_process(delta: float) -> void:
	if _parado >= 0.0:
		_parado += delta
		if _parado > PARADA:
			queue_free()
		return
	if not is_instance_valid(_heroi) or not _heroi.is_inside_tree():
		queue_free()
		return
	_velocidade.y -= float(_regra.get("queda", 0.0)) * delta
	var de := global_position
	var ate := de + _velocidade * delta
	var parede := Monstro.raio_no_cenario(self, de, ate)
	if not parede.is_empty():
		ate = parede.position
	_andou += de.distance_to(ate)
	if _acertar(de, ate):
		return
	global_position = ate
	_rastro.scale.z = clampf(_andou / _comprimento, 0.01, 1.0) # o rastro nasce na arma, não atrás dela
	_apontar()
	if not parede.is_empty():
		_bater(parede.normal)
	elif _andou > float(_regra.alcance):
		_terminar()

## Fere quem o caminho deste tique tocou. Verdadeiro se o voo acabou ali.
func _acertar(de: Vector3, ate: Vector3) -> bool:
	var raio := 0.15 * float(_regra.get("tamanho", 1.0)) * (1.0 + _carga * 0.5)
	for monstro: Monstro in get_tree().get_nodes_in_group("monstros"):
		if monstro.estado == "morto" or monstro in _atingidos:
			continue
		var pe := monstro.ponto_perto(de)
		var perto := Geometry3D.get_closest_points_between_segments(de, ate, pe, pe + Vector3.UP * monstro.altura())
		if perto[0].distance_to(perto[1]) > monstro.raio() + raio:
			continue
		_atingidos.append(monstro)
		if _regra.has("explosao"):
			global_position = perto[0]
			_explodir()
			return true
		var golpe := _golpe
		if monstro in _feridos_no_leque: # o leque é para o grupo: no mesmo alvo só o primeiro dói inteiro
			golpe = _golpe.duplicate()
			golpe.mult = float(_golpe.mult) * float(_regra.repetido)
		_feridos_no_leque.append(monstro)
		_heroi.acertar_monstro(golpe, _carga, monstro, _velocidade, perto[0], false)
		if _atingidos.size() > int(_regra.get("atravessa", 0)):
			global_position = perto[0]
			_terminar()
			return true
	return false

func _bater(normal: Vector3) -> void:
	EfeitosCombate.faiscas(get_tree().root, global_position, normal, 8, _cor, 5.0)
	if _regra.has("explosao"):
		global_position += normal * 0.1 # do lado de cá da parede
		_explodir()
	elif _regra.tipo == "flecha":
		_parado = 0.0
		for filho in get_children(): # só a flecha fica
			if filho is OmniLight3D or filho is MeshInstance3D or filho == _rastro:
				filho.queue_free()
	else:
		_terminar()

func _explodir() -> void:
	var raio := float(_regra.explosao) * (1.0 + 0.5 * _carga)
	var raiz := get_tree().root
	EfeitosCombate.clarao(raiz, global_position, raio * 2.2, _cor, 0.35)
	EfeitosCombate.faiscas(raiz, global_position, Vector3.UP, 26, _cor, 10.0)
	Efeitos.brilho(_heroi.get_parent(), global_position, _cor, raio * 2.4, 0.35)
	var chao := Monstro.raio_no_cenario(self, global_position + Vector3.UP * 0.3, global_position + Vector3.DOWN * 3.0)
	if not chao.is_empty():
		EfeitosCombate.onda(raiz, chao.position, raio * 1.15, _cor, 0.45)
		EfeitosCombate.poeira(raiz, chao.position, raio * 0.35)
	_heroi.tremer(2.0)
	Som.tocar("magia_explosao", global_position)
	for monstro: Monstro in get_tree().get_nodes_in_group("monstros"):
		var ate := monstro.ponto_perto(global_position) + Vector3.UP * minf(monstro.altura() / 2.0, 1.5) - global_position
		if monstro.estado != "morto" and ate.length() <= raio + monstro.raio() and Monstro.raio_no_cenario(self, global_position, global_position + ate).is_empty():
			_heroi.acertar_monstro(_golpe, _carga, monstro, ate if ate.length() > 0.2 else _velocidade, monstro.ponto_perto(global_position) + Vector3.UP * minf(1.1, monstro.altura() * 0.6), false)
	queue_free()

func _terminar() -> void:
	EfeitosCombate.clarao(get_tree().root, global_position, 0.8, _cor, 0.2)
	queue_free()
