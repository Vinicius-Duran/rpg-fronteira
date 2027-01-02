class_name Panos
extends SkeletonModifier3D
## Saia e capa em cima do esqueleto já animado. Os ossos de pano nascem no quadril (trajes.py), um par na
## frente e outro atrás, com dobra no joelho: a perna só empurra o pano do lado para onde vai, e ele volta
## devagar. Com o peso direto nas pernas, a que fica para trás atravessava o que a outra puxava.

const VOLTA := 9.0 # por segundo: quanto da queda o pano faz
const SOBRA := 0.4 # o mais que o pano fica acima de onde a perna o deixaria
const LIMITE := 2.5
const SENTIDOS := {"PanoFrente": -1.0, "PanoAtras": 1.0} # a frente do modelo é -Z
const GROSSURA := {"PanoFrente": 0.1, "PanoAtras": 0.2} # do osso da coxa até a pele, com a folga do pano
const SOLA := 0.6 # em radianos, com a canela a meio caminho
const CALCANHAR := 0.27 # do tornozelo ao fim do sapato, com a folga do pano
const PUXA := 0.9 # quanto a mais o pé recolhido leva o pano do outro lado
const FOLGA := 0.08 # a barra é mais rodada que o osso
const LADOS := {"L": -1.0, "R": 1.0}
## Na malha de armadura que tem pano comprido: a peça de roupa que ela faz as vezes, "cima" ou "extra".
const VALE_POR := &"vale_por"

var _angulos: Dictionary = {} # "L_PanoAtras": coxa e canela, em radianos
## Quanto a peça já nasce aberta além da coxa. Sem descontar isso, o joelho alto jogava a saia rodada por cima
## do cinto, do avesso.
var aberta := {"PanoFrente": 0.0, "PanoAtras": 0.0}
var _barra := -1.0 # quanto a peça mais comprida desce do joelho


func _ready() -> void:
	get_skeleton().child_order_changed.connect(set.bind("_barra", -1.0)) # trocou de roupa: mede de novo


func _process_modification_with_delta(delta: float) -> void:
	var e := get_skeleton()
	if e.find_bone("J_Bip_L_PanoAtras") < 0:
		return
	if _barra < 0.0:
		_medir(e)
	var bacia := e.get_bone_global_pose(e.find_bone("J_Bip_C_Hips"))
	var quadril := bacia.affine_inverse()
	# De cabeça para baixo a saia não cai para o rosto: fecha nas pernas.
	var fecha := smoothstep(0.7, 0.0, bacia.basis.y.y)
	var abertura := {}
	var alvos := {}
	var cruza := {} # quanto o joelho e o pé passam para o lado da outra perna
	var coxas := {}
	for lado: String in LADOS:
		var pontos := ["UpperLeg", "LowerLeg", "Foot"].map(func(nome: String) -> Vector3:
			return quadril * e.get_bone_global_pose(e.find_bone("J_Bip_%s_%s" % [lado, nome])).origin)
		var coxa: Vector3 = pontos[1] - pontos[0]
		coxas[lado] = coxa.length()
		var junta := maxf(fecha, smoothstep(0.8, 1.6, absf(atan2(coxa.z, -coxa.y)))) # a roda da saia fecha em volta da coxa erguida
		abertura[lado] = clampf(maxf(atan2(coxa.x * LADOS[lado], Vector2(coxa.y, coxa.z).length()), 0.0) - aberta.PanoFrente * 0.6 * junta, -0.4, 0.9)
		abertura[lado] += 0.15 * smoothstep(0.0, 0.3, coxa.z / coxa.length()) # a perna de apoio, no chute, sairia pelo lado
		var largura := absf(pontos[0].x)
		cruza[lado] = Vector2(smoothstep(largura, 0.0, pontos[1].x * LADOS[lado]), smoothstep(largura, 0.0, pontos[2].x * LADOS[lado]))
		for parte: String in SENTIDOS:
			var s: float = SENTIDOS[parte]
			var cima := clampf(atan2(coxa.z * s, -coxa.y) - aberta[parte], -aberta[parte] * fecha * 0.3, LIMITE)
			if s > 0.0: # pé recolhido sob o corpo, no salto: acima da dobra, é a parte de cima do pano que ele empurra
				var pe: Vector3 = pontos[2] - pontos[0]
				var empurra: float = atan2(pe.z + CALCANHAR - GROSSURA[parte], maxf(-pe.y, 0.05)) - aberta[parte]
				var recolhe := clampf(empurra, 0.0, 1.2) * smoothstep(-0.15, 0.0, pe.y + coxa.length())
				cima = maxf(cima, recolhe)
				cruza[lado].x = maxf(cruza[lado].x, PUXA * recolhe)
			var dobra: Vector3 = pontos[0] + Vector3(coxa.x, -cos(cima) * coxa.length(), sin(cima) * s * coxa.length())
			# Só o quanto o pé sai para fora empurra a barra: recolhido, mais alto que a dobra, ele já está dentro do pano.
			var canela: Vector3 = pontos[2] - dobra
			var sai := asin(clampf(canela.z * s / canela.length(), 0.0, 1.0))
			if s > 0.0: # atrás, quem encosta é a sola, que passa do tornozelo; com a canela deitada ela aponta para cima
				sai += SOLA * sin(2.0 * sai)
			alvos["%s_%s" % [lado, parte]] = Vector2(cima, sai)
	for nome: String in alvos:
		var lado := nome[0]
		var vizinho := "R" if lado == "L" else "L"
		# O pano é um só: um lado puxa o outro pela metade, e por inteiro quando a perna cruza para lá.
		var alvo: Vector2 = alvos[nome].max(alvos[vizinho + nome.substr(1)] * (Vector2.ONE + cruza[vizinho]) * 0.5)
		alvo = alvo.max((_angulos.get(nome, alvo) as Vector2).lerp(alvo, 1.0 - exp(-VOLTA * delta)).min(alvo + Vector2.ONE * SOBRA))
		var s: float = SENTIDOS[nome.substr(2)]
		var raiz := e.get_bone_global_pose(e.find_bone("J_Bip_%s_UpperLeg" % lado)).origin
		var teto := maxf(alvo.x, PI / 2.0 - aberta[nome.substr(2)]) # o chão não levanta a saia além da altura do quadril
		alvo.x = minf(teto, _acima_do_chao(alvo.x, raiz.y, coxas[lado], bacia, abertura[lado] * LADOS[lado], s))
		var joelho: Vector3 = raiz + bacia.basis * _rumo(alvo.x, abertura[lado] * LADOS[lado], s) * coxas[lado]
		alvo.y = _acima_do_chao(alvo.y, maxf(joelho.y - FOLGA, 0.0), _barra, bacia, abertura[lado] * LADOS[lado], s)
		_angulos[nome] = alvo
		e.set_bone_pose_rotation(e.find_bone("J_Bip_" + nome), Quaternion(Vector3.RIGHT, -alvo.x * s) * Quaternion(Vector3.BACK, abertura[lado] * LADOS[lado]))
		# A dobra gira no eixo do quadril, não no do pano já aberto para o lado.
		var aberto := Quaternion(Vector3.BACK, abertura[lado] * LADOS[lado])
		var vinco := aberto.inverse() * Quaternion(Vector3.RIGHT, (alvo.x - alvo.y) * s) * aberto
		e.set_bone_pose_rotation(e.find_bone("J_Bip_%s2" % nome), vinco)
		# Para fora, dobra onde o pano está: com o eixo na perna, a barra rodada subia por cima da saia.
		var pano := Vector3(0, 0, s * fundo(nome.substr(2), coxas[lado])) * float(alvo.y > alvo.x)
		e.set_bone_pose_position(e.find_bone("J_Bip_%s2" % nome), e.get_bone_rest(e.find_bone("J_Bip_%s2" % nome)).origin + pano - vinco * pano)
	if e.find_bone("Cauda") >= 0: # a cauda sai por fora da capa e sobe com ela
		e.set_bone_pose_rotation(e.find_bone("Cauda"), Quaternion(Vector3.RIGHT, -0.9 * maxf(_angulos.L_PanoAtras.x, _angulos.R_PanoAtras.x)))


## A que distância do osso da perna o pano passa na altura do joelho.
func fundo(parte: String, coxa: float) -> float:
	return GROSSURA[parte] + tan(aberta[parte]) * coxa


func _medir(e: Skeleton3D) -> void:
	_barra = 0.05
	var coxa := e.get_bone_global_rest(e.find_bone("J_Bip_L_UpperLeg")).origin
	var joelho := e.get_bone_global_rest(e.find_bone("J_Bip_L_LowerLeg")).origin
	# Só a frente: atrás, a roda do meio das costas não vale para os lados, onde a perna sairia pelo pano.
	var medida := INF
	for m: MeshInstance3D in e.find_children("*", "MeshInstance3D", false, false):
		var peca: String = m.get_meta(VALE_POR, String(m.name).get_slice("_", 0))
		if m.mesh == null: # já descartada, sai no fim do quadro
			continue
		if not peca in ["cima", "extra"] and not String(m.name).begins_with("baixo_saia__cor"):
			continue
		var caixa := m.mesh.get_aabb()
		_barra = maxf(_barra, joelho.y - caixa.position.y)
		var desce := coxa.y - caixa.position.y
		if desce < 0.1: # não passa do quadril
			continue
		if peca != "extra": # a capa só tem costas
			medida = minf(medida, atan2(coxa.z - caixa.position.z - GROSSURA.PanoFrente, desce))
	aberta.PanoFrente = maxf(medida, 0.0) if medida < INF else 0.0


## Para onde aponta, no quadril, um pano caído que subiu `cima` e abriu `lado`.
static func _rumo(cima: float, lado: float, s: float) -> Vector3:
	return Vector3(sin(lado), -cos(lado) * cos(cima), cos(lado) * sin(cima) * s)


## O ângulo mais perto de `cima` que deixa a ponta do pano no chão (y = 0 do esqueleto), se ela passaria dele.
static func _acima_do_chao(cima: float, altura: float, comprimento: float, bacia: Transform3D, lado: float, s: float) -> float:
	var alto := bacia.basis.inverse() * Vector3.UP
	var giro := atan2(alto.y, alto.z * s)
	var falta := (-altura / comprimento - alto.x * sin(lado)) / (cos(lado) * Vector2(alto.y, alto.z).length())
	var volta := wrapf(cima - giro, -PI / 2.0, 1.5 * PI)
	if sin(volta) >= falta:
		return cima
	var certo := asin(clampf(falta, -1.0, 1.0))
	if volta < PI / 2.0:
		return clampf(cima - volta + certo, cima, LIMITE)
	# Passou do alto: ou ele desce (deitado, subir mais é entrar no chão) ou dá a volta. Vale o que ficar mais alto.
	var desce := maxf(cima - volta + PI - certo, 0.0)
	var sobe := clampf(cima - volta + TAU + certo, cima, LIMITE)
	return desce if sin(desce - giro) >= minf(sin(sobe - giro), falta) - 0.001 else sobe
