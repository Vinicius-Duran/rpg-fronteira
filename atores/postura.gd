class_name Postura
extends SkeletonModifier3D
## Ajusta a pose depois da animação: curva a coluna do goblin, arma o bote do lobo ou junta as mãos
## do herói sem precisar de animação nova. `influence` mistura com a pose original.

## Osso -> giro em graus, nos eixos do esqueleto. Pais antes dos filhos.
var giros: Dictionary = {}
## Osso de cima do braço ou da perna -> [ponto que a mão alcança, para que lado o cotovelo dobra].
var alcancar: Dictionary = {}
## Osso -> direção (no espaço do esqueleto) para onde ele aponta. Vem por último.
var mirar: Dictionary = {}
## Osso -> deslocamento no espaço do esqueleto.
var mover: Dictionary = {}

func _process_modification_with_delta(_delta: float) -> void:
	var esqueleto := get_skeleton()
	if esqueleto == null:
		return
	for osso in mover:
		var i := esqueleto.find_bone(osso)
		var pose := esqueleto.get_bone_global_pose(i)
		pose.origin += mover[osso]
		esqueleto.set_bone_global_pose(i, pose)
	for osso in giros:
		var i := esqueleto.find_bone(osso)
		var pose := esqueleto.get_bone_global_pose(i)
		pose.basis = Basis.from_euler(giros[osso] * (PI / 180.0)) * pose.basis
		esqueleto.set_bone_global_pose(i, pose)
	for osso in alcancar:
		_alcancar(esqueleto, esqueleto.find_bone(osso), alcancar[osso][0], alcancar[osso][1])
	for osso in mirar:
		_apontar(esqueleto, esqueleto.find_bone(osso), mirar[osso])

func _apontar(esqueleto: Skeleton3D, i: int, direcao: Vector3) -> void:
	var filhos := esqueleto.get_bone_children(i)
	if filhos.is_empty():
		return
	var pose := esqueleto.get_bone_global_pose(i)
	var atual := (esqueleto.get_bone_global_pose(filhos[0]).origin - pose.origin).normalized()
	pose.basis = Basis(Quaternion(atual, direcao.normalized())) * pose.basis
	esqueleto.set_bone_global_pose(i, pose)

## Dois ossos em triângulo: ombro e alvo fixos, o cotovelo cai do lado pedido.
func _alcancar(esqueleto: Skeleton3D, cima: int, alvo: Vector3, lado: Vector3) -> void:
	var baixo := esqueleto.get_bone_children(cima)[0]
	var ombro := esqueleto.get_bone_global_pose(cima).origin
	var cotovelo := esqueleto.get_bone_global_pose(baixo).origin
	var mao := esqueleto.get_bone_global_pose(esqueleto.get_bone_children(baixo)[0]).origin
	var a := ombro.distance_to(cotovelo)
	var b := cotovelo.distance_to(mao)
	var direcao := ombro.direction_to(alvo)
	var c := clampf(ombro.distance_to(alvo), absf(a - b) + 0.001, a + b - 0.001)
	var ao_longo := (a * a + c * c - b * b) / (2.0 * c)
	var fora := lado.slide(direcao).normalized() * sqrt(maxf(a * a - ao_longo * ao_longo, 0.0))
	_apontar(esqueleto, cima, direcao * ao_longo + fora)
	_apontar(esqueleto, baixo, ombro + direcao * c - esqueleto.get_bone_global_pose(baixo).origin)
