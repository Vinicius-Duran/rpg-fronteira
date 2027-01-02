class_name Arco
extends Espada
## O arco na mão esquerda: braços que vergam, corda que vai até os dedos e a flecha encaixada. A pose de
## quem atira é composta aqui por cima da animação das pernas, e por isso o herói atira andando.

const ALTURA := 0.72
const CORDA := 0.105 # distância da corda à empunhadura, em repouso
const VERGA := deg_to_rad(17.0)
## Arco no espaço do esqueleto (-Z é a frente do herói).
const PEITO := Vector3(-0.02, 1.37, 0.0)
const MAO_DA_CORDA := Vector3(0.055, 1.40, -0.05)
const ALTURA_DO_OMBRO := 1.4046 # do herói em que as duas medidas acima foram tiradas
const RITMO_MIRA := 9.0
const RODA := Vector2(0.3, 0.6) # quanto a saia abre, em radianos (`Panos.aberta`), de justa a rodada

## 0 solta, 1 puxada até o rosto.
var puxada: float = 0.0
## Ângulo do tiro, em radianos; positivo para cima.
var inclinacao: float = 0.0
var mirando: bool = false
## Para onde as pernas andam, em relação a para onde o arco aponta.
var rumo_das_pernas: float = 0.0

var _mira: float = 0.0
var postura := Postura.new()
## Saia rodada passa da mão em repouso: o braço se afasta e o arco pende mais deitado.
var afasta := Postura.new()
var _panos: Panos
var _esqueleto: Skeleton3D
var _bracos: Array[Node3D] = []
var _cordas: Array[MeshInstance3D] = []
var _flecha: Node3D
var _mao_direita: int
var _ombro: int
var _mao_esquerda: int

func _ready() -> void:
	super()
	_esqueleto = get_parent().get_parent()
	_ombro = _esqueleto.find_bone("J_Bip_R_UpperArm")
	_mao_direita = _esqueleto.find_bone("J_Bip_R_Hand")
	_mao_esquerda = _esqueleto.find_bone("J_Bip_L_Hand")
	postura.influence = 0.0
	afasta.giros = {"J_Bip_L_UpperArm": Vector3(0.0, 0.0, -22.0)}
	for p: Panos in _esqueleto.find_children("*", "Panos", false, false):
		_panos = p
	_esqueleto.skeleton_updated.connect(_segurar)

func montar(nivel: int) -> void:
	_bracos.clear()
	_cordas.clear()
	var cores: Dictionary = Forja.CORES[nivel - 1]
	var madeira: Color = [Color(0.45, 0.28, 0.16), Color(0.30, 0.17, 0.12), Color(0.14, 0.13, 0.20)][nivel - 1]
	var luz: Color = cores.luz if nivel == 3 else Color(0.92, 0.90, 0.82)
	var modelo := Node3D.new()
	Forja._tubo(modelo, [Vector3(0.0, -0.10, -0.012), Vector3(0.0, 0.0, 0.004), Vector3(0.0, 0.10, -0.012)], [0.019, 0.016, 0.019], madeira)
	for i in 5:
		Forja._aro(modelo, Vector3(0.0, -0.05 + 0.025 * i, 0.002), Vector2(0.020, 0.020), 0.016, Color(cores.couro).lightened(0.14 * (i % 2)), 0.0, Vector3.UP)
	for lado: float in [1.0, -1.0]:
		var braco := Node3D.new()
		braco.position = Vector3(0.0, 0.09 * lado, -0.012)
		modelo.add_child(braco)
		var curva := [Vector3(0.0, 0.0, 0.0), Vector3(0.0, 0.17 * lado, -0.035), Vector3(0.0, 0.36 * lado, 0.005), Vector3(0.0, 0.54 * lado, 0.095), Vector3(0.0, (ALTURA - 0.09) * lado, 0.117), Vector3(0.0, 0.70 * lado, 0.075)]
		var raios := [Vector2(0.020, 0.015), Vector2(0.027, 0.011), Vector2(0.025, 0.010), Vector2(0.018, 0.009), Vector2(0.011, 0.009), Vector2(0.002, 0.002)]
		Forja._peca(braco, Malhas.tubo(curva, raios, Vector3.RIGHT), madeira)
		Forja._tubo(braco, [curva[3] + Vector3(0.0, 0.0, -0.002), curva[4], curva[5] * Vector3(1.0, 1.02, 0.96)], [0.014, 0.013, 0.001], cores.enfeite) # ponteira
		Forja._aro(braco, curva[1] * 0.35, Vector2(0.026, 0.022), 0.022, cores.enfeite, 0.0, Vector3.UP)
		if nivel >= 2: # aletas de metal do lado de fora
			Forja._lasca(braco, curva[1] + Vector3(0.0, -0.03 * lado, 0.0), Vector3(0.0, 0.16 * lado, -0.040), 0.044, cores.fio, PI / 2.0)
		if nivel == 3:
			Forja._lasca(braco, curva[2] + Vector3(0.0, -0.03 * lado, 0.0), Vector3(0.0, 0.16 * lado, 0.0), 0.036, cores.enfeite, PI / 2.0)
			Forja._pedra(braco, curva[1] + Vector3(0.0, 0.03 * lado, 0.0), Vector3(0.031, 0.022, 0.012), luz, true)
		_bracos.append(braco)
		var fio := CylinderMesh.new()
		fio.top_radius = 0.0028
		fio.bottom_radius = 0.0028
		fio.height = 1.0
		fio.radial_segments = 5
		_cordas.append(Forja._peca(modelo, fio, luz, true))
	_flecha = Forja.flecha(nivel)
	modelo.add_child(_flecha)
	vestir_forjada(modelo, 0.3)
	_esticar(Vector3.ZERO)

## Lugar de onde a flecha sai, no mundo.
func boca() -> Vector3:
	return to_global(Vector3(0.0, 0.0, -0.1))

func riscar(_cor: Color) -> void:
	pass # quem risca o ar é a flecha

func _process(delta: float) -> void:
	super(delta)
	_mira = move_toward(_mira, 1.0 if mirando else 0.0, delta * (RITMO_MIRA if mirando else 4.0))
	postura.influence = smoothstep(0.0, 1.0, _mira)
	afasta.influence = _roda() * (1.0 - postura.influence)
	if _mira == 0.0:
		puxada = 0.0
		return
	var frente := Vector3(0.0, sin(inclinacao), -cos(inclinacao))
	# Cada corpo tem o ombro numa altura.
	var subida := Vector3.UP * (_esqueleto.get_bone_global_rest(_ombro).origin.y - ALTURA_DO_OMBRO)
	var peito := PEITO + subida
	var encaixe := peito + frente * (0.60 - CORDA)
	var mao := encaixe.lerp(MAO_DA_CORDA + subida + Vector3.UP * inclinacao * 0.1, puxada)
	# As pernas vão para onde o herói anda, a cintura desfaz a diferença e o tronco abre de lado para o alvo.
	var pernas := rad_to_deg(rumo_das_pernas)
	postura.giros = {
		"J_Bip_C_Hips": Vector3(0.0, pernas, 0.0),
		"J_Bip_C_Spine": Vector3(rad_to_deg(inclinacao) * 0.35, -pernas - 24.0, 0.0),
		"J_Bip_C_UpperChest": Vector3(rad_to_deg(inclinacao) * 0.35, -30.0, 0.0),
		"J_Bip_C_Neck": Vector3(0.0, 46.0, 0.0),
	}
	postura.alcancar = {
		"J_Bip_L_UpperArm": [peito + frente * 0.53, Vector3(-1.0, -0.5, 0.0)],
		"J_Bip_R_UpperArm": [mao + Vector3(0.05, 0.0, 0.055), Vector3(1.0, 0.15, 0.5)],
	}
	postura.mirar = {"J_Bip_L_Hand": frente + Vector3(0.0, 0.25, 0.0), "J_Bip_R_Hand": Vector3(-0.55, 0.05, -0.8)}

func _roda() -> float:
	return smoothstep(RODA.x, RODA.y, _panos.aberta.PanoFrente) if _panos else 0.0

## Depois da pose pronta: o arco fica de pé na mira e pende ao lado do corpo no resto do tempo.
func _segurar() -> void:
	if not is_inside_tree() or _flecha == null:
		return
	var esquerda := _esqueleto.get_bone_global_pose(_mao_esquerda)
	var t := smoothstep(0.0, 1.0, _mira)
	var frente := Vector3(0.0, sin(inclinacao), -cos(inclinacao))
	var de_pe := Basis.looking_at(frente, Vector3.UP) * Basis(Vector3.BACK, deg_to_rad(-12.0))
	# A ponta de baixo sai para o lado: para trás, ela atravessaria a saia e a capa.
	var pendente := Basis.looking_at(Vector3(-0.5, -0.5, -0.7), Vector3(0.45, 0.6, -0.66).lerp(Vector3(0.8, 0.35, -0.5), _roda()))
	var palma := esquerda * Vector3(-0.065, -0.012, 0.0)
	var aqui := Transform3D(pendente.slerp(de_pe, t), palma)
	transform = esquerda.affine_inverse() * aqui
	_esticar(aqui.affine_inverse() * (_esqueleto.get_bone_global_pose(_mao_direita) * Vector3(0.085, -0.01, -0.02)) if puxada > 0.05 else Vector3.ZERO)

## `dedos` é onde a corda está presa, em coordenadas do arco; zero: solta, esticada entre as pontas.
func _esticar(dedos: Vector3) -> void:
	var verga := VERGA * clampf((dedos.z - CORDA) / 0.5, 0.0, 1.0) if dedos != Vector3.ZERO else 0.0
	var meio := Vector3(0.0, 0.0, CORDA)
	if dedos != Vector3.ZERO:
		meio = Vector3(0.0, 0.0, maxf(dedos.z, CORDA)) if dedos.z > 0.0 else meio
	for i in 2:
		var lado := 1.0 if i == 0 else -1.0
		_bracos[i].rotation.x = verga * lado
		var ponta := _bracos[i].transform * Vector3(0.0, (ALTURA - 0.09) * lado, 0.117)
		var ate := meio - ponta
		_cordas[i].position = (ponta + meio) / 2.0
		_cordas[i].basis = Basis(Quaternion(Vector3.UP, ate.normalized())) * Basis.from_scale(Vector3(1.0, ate.length(), 1.0))
	_flecha.visible = puxada > 0.05
	_flecha.position = Vector3(0.022, 0.0, meio.z - 0.80)
