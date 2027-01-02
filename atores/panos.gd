class_name Panos
extends SkeletonModifier3D
## Saia e capa em cima do esqueleto já animado. Os ossos de pano nascem no quadril (trajes.py), um par na
## frente e outro atrás, com dobra no joelho: a perna só empurra o pano do lado para onde vai, e ele volta
## devagar. Com o peso direto nas pernas, a que fica para trás atravessava o que a outra puxava.

const VOLTA := 9.0 # por segundo: quanto da queda o pano faz
const LIMITE := 1.9
const SENTIDOS := {"PanoFrente": -1.0, "PanoAtras": 1.0} # a frente do modelo é -Z
## A saia já nasce aberta à frente da coxa: sem descontar isso, o joelho alto jogava o pano por cima do cinto.
const ABERTA := {"PanoFrente": 0.25, "PanoAtras": 0.0}
const LADOS := {"L": -1.0, "R": 1.0}

var _angulos: Dictionary = {} # "L_PanoAtras": coxa e canela, em radianos


func _process_modification_with_delta(delta: float) -> void:
	var e := get_skeleton()
	if e.find_bone("J_Bip_L_PanoAtras") < 0:
		return
	var quadril := e.get_bone_global_pose(e.find_bone("J_Bip_C_Hips")).affine_inverse()
	var abertura := {}
	var alvos := {}
	for lado: String in LADOS:
		var pontos := ["UpperLeg", "LowerLeg", "Foot"].map(func(nome: String) -> Vector3:
			return quadril * e.get_bone_global_pose(e.find_bone("J_Bip_%s_%s" % [lado, nome])).origin)
		var coxa: Vector3 = pontos[1] - pontos[0]
		abertura[lado] = clampf(atan2(coxa.x * LADOS[lado], Vector2(coxa.y, coxa.z).length()), 0.0, 0.9)
		for parte: String in SENTIDOS:
			var s: float = SENTIDOS[parte]
			var cima := clampf(atan2(coxa.z * s, -coxa.y) - ABERTA[parte], 0.0, LIMITE)
			var dobra: Vector3 = pontos[0] + Vector3(coxa.x, -cos(cima) * coxa.length(), sin(cima) * s * coxa.length())
			var canela: Vector3 = pontos[2] - dobra
			alvos["%s_%s" % [lado, parte]] = Vector2(cima, clampf(atan2(canela.z * s, -canela.y), 0.0, LIMITE))
	for nome: String in alvos:
		var outro: Vector2 = alvos[("R" if nome[0] == "L" else "L") + nome.substr(1)]
		var alvo: Vector2 = alvos[nome].max(outro * 0.5) # o pano é um só: um lado puxa o outro
		alvo = alvo.max((_angulos.get(nome, alvo) as Vector2).lerp(alvo, 1.0 - exp(-VOLTA * delta)))
		_angulos[nome] = alvo
		var s: float = SENTIDOS[nome.substr(2)]
		e.set_bone_pose_rotation(e.find_bone("J_Bip_" + nome), Quaternion(Vector3.BACK, abertura[nome[0]] * LADOS[nome[0]]) * Quaternion(Vector3.RIGHT, -alvo.x * s))
		e.set_bone_pose_rotation(e.find_bone("J_Bip_%s2" % nome), Quaternion(Vector3.RIGHT, (alvo.x - alvo.y) * s))
	if e.find_bone("Cauda") >= 0: # a cauda sai por fora da capa e sobe com ela
		e.set_bone_pose_rotation(e.find_bone("Cauda"), Quaternion(Vector3.RIGHT, -0.9 * maxf(_angulos.L_PanoAtras.x, _angulos.R_PanoAtras.x)))
