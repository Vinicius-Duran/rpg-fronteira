class_name CorpoSerpente
extends SkeletonModifier3D
## O corpo da serpente atrás da origem: uma corda que segue por onde a cabeça passou, e por cima dela a onda que
## corre do pescoço à cauda. O que foi engolido desce como um caroço.
## ponytail: cada anel desvia da parede por raios à altura do corpo. Muro mais fino que a folga, ou quina em que
## nenhum desvio cabe, ainda pode ser cortado; se incomodar, guardar o caminho da cabeça e seguir por ele.

const ANEL := 0.27 # metros entre ossos do corpo; o mesmo de ferramentas/criaturas/serpente.py
const DOBRA := 0.62 # quanto um anel pode virar em relação ao anterior, em radianos
const ONDA := 0.72 # radianos de fase por anel
const ALTO_DO_RAIO := 0.18
const FOLGA := 0.20 # do meio do corpo até a parede
const DESVIOS: Array[float] = [0.3, -0.3, 0.6, -0.6, 0.9, -0.9, 1.2, -1.2, 1.6, -1.6, 2.1, -2.1]
const RASTEJO := 2.6 # radianos de fase por metro andado

var agitacao := 1.0 # 0 deixa o corpo mole
var tombo := 0.0 # 1 é de barriga para cima
var caroco := -99.0 # anel onde está o que foi engolido; negativo é no pescoço

var _nos: PackedVector3Array = []
var _ossos: PackedInt32Array = []
var _pescoco: PackedInt32Array = []
var _fase := randf() * TAU
var _tempo := 0.0
var _andando := 0.0
var _raio := PhysicsRayQueryParameters3D.new()
var _volta := PhysicsShapeQueryParameters3D.new()
var _livre := false # nenhum obstáculo em volta do corpo inteiro neste quadro


func _preparar(esqueleto: Skeleton3D) -> void:
	while esqueleto.find_bone("corpo%d" % _ossos.size()) >= 0:
		_ossos.append(esqueleto.find_bone("corpo%d" % _ossos.size()))
	while esqueleto.find_bone("pescoco%d" % _pescoco.size()) >= 0:
		_pescoco.append(esqueleto.find_bone("pescoco%d" % _pescoco.size()))


## Nasce já em curva, e não esticada como um cano.
func _enrolar(mundo: Transform3D, anel: float) -> void:
	_nos = [mundo.origin]
	var giro := 0.0
	for k in _ossos.size():
		giro += 0.30
		_nos.append(_nos[k] - (mundo.basis.z.normalized() * anel).rotated(Vector3.UP, giro - 0.9))


func _process_modification_with_delta(delta: float) -> void:
	var esqueleto := get_skeleton()
	if esqueleto == null:
		return
	if _ossos.is_empty():
		_preparar(esqueleto)
	var mundo := esqueleto.get_global_transform_interpolated()
	var anel := ANEL * mundo.basis.get_scale().x
	if _nos.is_empty() or _nos[0].distance_to(mundo.origin) > 3.0:
		_enrolar(mundo, anel)
	var andou := Vector2(mundo.origin.x - _nos[0].x, mundo.origin.z - _nos[0].z).length()
	_tempo += delta
	_fase += andou * RASTEJO
	_andando = move_toward(_andando, 1.0 if andou > delta * 0.5 else 0.0, delta * 3.0)
	_nos[0] = mundo.origin
	_montar_raio()
	var antes := -mundo.basis.z
	var rumos: PackedFloat32Array = []
	for k in _ossos.size():
		var rumo := _nos[k + 1] - _nos[k]
		rumo.y = 0.0
		var giro := clampf(antes.signed_angle_to(rumo, Vector3.UP), -DOBRA, DOBRA) if rumo.length() > 0.001 else 0.0
		antes = antes.rotated(Vector3.UP, giro).normalized()
		var livre := _desviar(_nos[k], atan2(-antes.x, -antes.z), anel)
		antes = Vector3(-sin(livre), 0.0, -cos(livre))
		_nos[k + 1] = _nos[k] + antes * anel
		rumos.append(atan2(-antes.x, -antes.z))
	var para_osso := mundo.affine_inverse()
	var ponto := mundo.origin
	var no_mundo := get_tree().get_first_node_in_group("mundo") != null
	for k in _ossos.size():
		# Curva serpentina: a onda está no rumo de cada anel, e o corpo nunca estica.
		var forca := agitacao * lerpf(0.34, 0.62, _andando) * minf((k + 1) / 4.0, 1.0)
		var rumo := rumos[k] + forca * sin(_fase - k * ONDA + 0.10 * sin(_tempo * 1.3 - k * 0.5)) + agitacao * 0.05 * sin(_tempo * 2.0 - k * 0.8)
		rumo = _desviar(ponto, rumo, anel)
		var passo := Vector3(-sin(rumo), 0.0, -cos(rumo)) * anel
		var fim := ponto + passo
		fim.y = Mundo.altura_em(fim.x, fim.z) if no_mundo else mundo.origin.y
		var direcao := (para_osso.basis * (fim - ponto)).normalized()
		var repouso := esqueleto.get_bone_global_rest(_ossos[k])
		var gordo := _gordura(k)
		var base := Basis.looking_at(direcao, Vector3.UP) * Basis(Vector3.BACK, tombo * 2.5 * smoothstep(1.0, 7.0, k))
		var meio := para_osso * ((ponto + fim) / 2.0) + Vector3.UP * repouso.origin.y * gordo
		esqueleto.set_bone_global_pose(_ossos[k], Transform3D(base * Basis.from_scale(Vector3(gordo, gordo, 1.0)) * repouso.basis, meio))
		ponto = fim
	if caroco > -8.0 and caroco < 1.0:
		_engrossar_pescoco(esqueleto)


## O raio não vê personagem. A lista dura um quadro: quem nasce ou morre entra na próxima.
func _montar_raio() -> void:
	var ignorados: Array[RID] = []
	for personagem: CollisionObject3D in get_tree().get_nodes_in_group("monstros") + get_tree().get_nodes_in_group("jogador"):
		ignorados.append(personagem.get_rid())
	_raio.collision_mask = 1
	_raio.exclude = ignorados
	_livre = _sem_obstaculo(ignorados)


## Uma consulta só para o corpo todo: em campo aberto, que é quase sempre, poupa dezenas de raios por quadro.
func _sem_obstaculo(ignorados: Array[RID]) -> bool:
	var caixa := AABB(_nos[0], Vector3.ZERO)
	for no in _nos:
		caixa = caixa.expand(no)
	caixa = caixa.grow(ANEL * 3.0 + FOLGA) # a onda abre o corpo para os lados
	if _volta.shape == null:
		_volta.shape = BoxShape3D.new()
	(_volta.shape as BoxShape3D).size = caixa.size
	_volta.transform = Transform3D(Basis(), caixa.get_center())
	_volta.collision_mask = 1
	_volta.exclude = ignorados
	var achados := get_skeleton().get_world_3d().direct_space_state.intersect_shape(_volta, 8)
	return achados.size() < 8 and achados.all(func(a: Dictionary) -> bool: return _chao(a["collider"]))


## O chão da arena, da cidade e cada pedaço do terreno têm este nome, no corpo ou em quem o segura.
func _chao(corpo: Node) -> bool:
	return corpo.name.begins_with("Chao") or corpo.get_parent().name.begins_with("Chao")


## O rumo mais perto do pedido em que o anel cabe sem entrar na parede.
func _desviar(de: Vector3, rumo: float, anel: float) -> float:
	if _livre or _cabe(de, rumo, anel):
		return rumo
	for desvio in DESVIOS:
		if _cabe(de, rumo + desvio, anel):
			return rumo + desvio
	return rumo


## Dois raios em V: um só, no meio, deixaria o flanco raspar por dentro da parede.
func _cabe(de: Vector3, rumo: float, anel: float) -> bool:
	_raio.from = de + Vector3.UP * ALTO_DO_RAIO
	var frente := Vector3(-sin(rumo), 0.0, -cos(rumo)) * (anel + FOLGA)
	var lado := Vector3(cos(rumo), 0.0, -sin(rumo)) * FOLGA
	for desvio: Vector3 in [lado, -lado]:
		_raio.to = _raio.from + frente + desvio
		var bateu := get_skeleton().get_world_3d().direct_space_state.intersect_ray(_raio)
		if not bateu.is_empty() and bateu["normal"].y < 0.6: # ladeira não é parede
			return false
	return true


## Engrossa o osso sem engrossar quem pende dele: a cabeça e o capelo ficam do tamanho que são.
func _engrossar_pescoco(esqueleto: Skeleton3D) -> void:
	var poses: Dictionary = {}
	for i in _pescoco:
		for filho in esqueleto.get_bone_children(i):
			poses[filho] = esqueleto.get_bone_global_pose(filho)
	for k in _pescoco.size():
		var gordo := _gordura(-k - 1)
		var i := _pescoco[k]
		var pose: Transform3D = poses.get(i, esqueleto.get_bone_global_pose(i))
		var repouso := esqueleto.get_bone_global_rest(i).basis
		pose.basis = pose.basis * repouso.inverse() * Basis.from_scale(Vector3(gordo, gordo, 1.0)) * repouso
		esqueleto.set_bone_global_pose(i, pose)
	for filho: int in poses:
		if not filho in _pescoco:
			esqueleto.set_bone_global_pose(filho, poses[filho])


func _gordura(anel: float) -> float:
	return 1.0 + 1.1 * exp(-pow((anel - caroco) / 1.25, 2.0))


## O ponto do corpo mais perto de `de`, com a ondulação desprezada.
func mais_perto(de: Vector3) -> Vector3:
	var melhor := get_skeleton().global_position
	for no in que_apanham():
		if de.distance_squared_to(no) < de.distance_squared_to(melhor):
			melhor = no
	return melhor


## A ponta da cauda é fina demais para valer golpe.
func que_apanham() -> PackedVector3Array:
	return _nos.slice(1, maxi(_nos.size() - 3, 1))
