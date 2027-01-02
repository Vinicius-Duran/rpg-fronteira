class_name Porta
extends Node3D

## Porta que abre para dentro quando o herói chega perto e fecha quando ele se afasta. A origem é a
## dobradiça. A folha perde a colisão assim que começa a abrir, para nunca prender o herói no vão; como
## a câmera também passa por ela, a folha some enquanto está colada na câmera ou entre ela e o herói.

const DISTANCIA_ABRIR := 2.6
const ANGULO_ABERTO := 105.0
const DURACAO := 0.45
const LARGURA := 1.02
const ALTURA := 2.3
const PERTO_DA_CAMERA := 0.6
const DURACAO_SUMIR := 0.15

var peca := "vila/Door_4_Round"
var cores := {}
## Da folha começar a abrir até encostar de novo: é quando se vê o lado de dentro.
var aberta := false:
	set(valor):
		aberta = valor
		set_process(valor)
var _trava: CollisionShape3D
var _folha: Node3D
var _giro: Tween
var _heroi: Node3D


func _ready() -> void:
	_folha = Node3D.new()
	add_child(_folha)
	for par in Pecas.malhas(peca, cores):
		var malha := MeshInstance3D.new()
		malha.mesh = par[0]
		malha.transform = par[1]
		_folha.add_child(malha)
	var corpo := StaticBody3D.new()
	_trava = _caixa(Vector3(LARGURA, ALTURA, 0.12))
	corpo.add_child(_trava)
	add_child(corpo)
	var area := Area3D.new()
	var perto := CollisionShape3D.new()
	var esfera := SphereShape3D.new()
	esfera.radius = DISTANCIA_ABRIR
	perto.shape = esfera
	perto.position = Vector3(LARGURA / 2.0, 1.0, 0.0)
	area.add_child(perto)
	area.body_entered.connect(_ao_mudar.bind(true))
	area.body_exited.connect(_ao_mudar.bind(false))
	add_child(area)
	set_process(false)


func _caixa(tamanho: Vector3) -> CollisionShape3D:
	var colisao := CollisionShape3D.new()
	var forma := BoxShape3D.new()
	forma.size = tamanho
	colisao.shape = forma
	colisao.position = Vector3(LARGURA / 2.0, tamanho.y / 2.0, 0.0)
	return colisao


func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null or not is_instance_valid(_heroi):
		return
	var olho := _folha.to_local(camera.global_position)
	var caixa := AABB(Vector3(0.0, 0.0, -0.06), Vector3(LARGURA, ALTURA, 0.12))
	var tapa: bool = caixa.grow(PERTO_DA_CAMERA).has_point(olho) or caixa.intersects_segment(olho, _folha.to_local(_heroi.global_position + Vector3.UP * 1.3)) != null
	for malha: MeshInstance3D in _folha.get_children():
		malha.transparency = move_toward(malha.transparency, float(tapa), delta / DURACAO_SUMIR)
		malha.visible = malha.transparency < 1.0


func _ao_mudar(quem: Node3D, abrir: bool) -> void:
	if not quem.is_in_group("jogador") or not is_inside_tree():
		return
	_trava.set_deferred("disabled", abrir)
	aberta = true
	_heroi = quem
	Som.tocar("porta_abrir" if abrir else "porta_fechar", global_position)
	if _giro:
		_giro.kill()
	_giro = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	# A frente do prédio é +Z e a folha sai da dobradiça para +X: ângulo positivo a leva para -Z.
	_giro.tween_property(_folha, "rotation:y", deg_to_rad(ANGULO_ABERTO) if abrir else 0.0, DURACAO)
	if not abrir:
		_giro.tween_callback(_ao_fechar)


func _ao_fechar() -> void:
	aberta = false
	for malha: MeshInstance3D in _folha.get_children():
		malha.transparency = 0.0
		malha.visible = true
