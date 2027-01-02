class_name DuasMaos
extends Postura
## Segura com as duas mãos a arma que a direita empunha, seja qual for a animação: fora do golpe o herói
## a leva em guarda à frente do corpo, e no golpe a arma é trazida até onde o outro braço chega sem
## atravessar o peito. O cajado só pede as duas mãos no golpe. Rolando, ferido ou caído, a mão se solta.

const SOLTA := ["esquivando", "ferido", "caido"]
const TAMANHO_DA_MAO := 0.075
## Do meio dos ombros, virando metade do que vira o tronco (-Z é a frente do herói), em comprimentos de braço, para
## servir em qualquer corpo: onde fica o punho direito, para onde vai a arma, e a outra mão no cabo.
const GUARDA := {
	"espada_longa": [Vector3(0.10, -0.47, -0.80), Vector3(-0.05, 0.75, -0.65), -0.16],
	"machado": [Vector3(0.14, -0.50, -0.74), Vector3(0.50, 0.75, -0.43), -0.22],
	"lanca": [Vector3(0.46, -0.60, -0.50), Vector3(-0.62, 0.14, -0.77), 0.30],
}
## Onde a outra mão pega durante o golpe, no eixo da arma.
const NO_GOLPE := {"espada_longa": -0.16, "machado": -0.24, "lanca": 0.30, "cajado": 0.26}
## Na lança a mão da frente corre pela haste: chega até aqui perto da outra para acompanhar a estocada.
const MAOS_JUNTAS := 0.12
const FRENTE_DO_PEITO := 0.55 # a mão esquerda nunca fica mais perto do meio dos ombros que isto
const PARA_O_OUTRO_LADO := 0.25 # nem mais para a direita: esticado, o braço entraria no peito
const OMBREIRA := 0.36 # do ombro direito até onde a haste da lança passa por fora dele, com armadura
const SAIA_NO_JOELHO := Vector3(0.0, 0.2, -0.08)
const ROLO_DO_BRACO := deg_to_rad(45.0) # sem ele a pele do ombro fura a roupa
const ESTICADO := 0.97

var _arma: Espada
var _qual: String
var _heroi: Jogador = null
var _guarda: float

func _init(arma: Espada, qual: String) -> void:
	_arma = arma
	_qual = qual
	_guarda = 1.0 if GUARDA.has(qual) else 0.0

func _ready() -> void:
	_heroi = _arma._corpo as Jogador

func _process(delta: float) -> void:
	var livre: bool = _heroi == null or _heroi.estado in ["livre", "assistindo"]
	var segura: bool = _arma.is_visible_in_tree() and (GUARDA.has(_qual) or not livre) and not (_heroi and (_heroi.estado in SOLTA or _heroi._anim.assigned_animation == "Death01")) # deitado, também ao nascer
	var passo := delta * 8.0 if _heroi else 1.0 # sem herói é só imagem: já nasce na pose
	influence = move_toward(influence, 1.0 if segura else 0.0, passo)
	_guarda = move_toward(_guarda, 1.0 if livre and GUARDA.has(_qual) else 0.0, passo)

func _process_modification_with_delta(_delta: float) -> void:
	var esqueleto := get_skeleton()
	if esqueleto == null or influence == 0.0:
		return
	# Do ombro ao pulso, neste corpo.
	var braco := esqueleto.get_bone_rest(esqueleto.find_bone("J_Bip_L_LowerArm")).origin.length() + esqueleto.get_bone_rest(esqueleto.find_bone("J_Bip_L_Hand")).origin.length()
	var direita := esqueleto.find_bone("J_Bip_R_Hand")
	var mao := esqueleto.get_bone_global_pose(direita)
	var ombro := esqueleto.get_bone_global_pose(esqueleto.find_bone("J_Bip_L_UpperArm")).origin
	var outro_ombro := esqueleto.get_bone_global_pose(esqueleto.find_bone("J_Bip_R_UpperArm")).origin
	var peito := esqueleto.find_bone("J_Bip_C_UpperChest")
	var tronco := Transform3D(esqueleto.get_bone_global_pose(peito).basis * esqueleto.get_bone_global_rest(peito).basis.inverse(), (ombro + outro_ombro) / 2.0).orthonormalized()
	var pega: float = NO_GOLPE[_qual]
	if _guarda > 0.0:
		var guarda: Array = GUARDA[_qual]
		var em_pe := Basis.looking_at((Vector3.FORWARD - tronco.basis.z).slide(Vector3.UP), Vector3.UP) # quem corre curvado não abaixa a arma nem a joga de um lado para o outro
		var eixo_agora := (mao.basis * _arma.basis.y).normalized()
		var em_guarda := Transform3D(Basis(Quaternion(eixo_agora, em_pe * guarda[1].normalized())) * mao.basis, tronco.origin + em_pe * (guarda[0] * braco))
		mao = mao.interpolate_with(em_guarda, _guarda)
		pega = lerpf(pega, guarda[2], _guarda)
	if _qual == "lanca":
		var eixo := (mao.basis * _arma.basis.y).normalized()
		pega = clampf((ombro + tronco.basis * Vector3(0.0, -0.4, -0.7) * braco - mao * _arma.position).dot(eixo), MAOS_JUNTAS, pega)
	# A arma inteira vem junto quando o cabo está onde o braço esquerdo só chegaria por dentro do corpo.
	var cabo := mao * _arma.transform * (Vector3.UP * pega)
	var livre := tronco.affine_inverse() * cabo
	livre.x = minf(livre.x, PARA_O_OUTRO_LADO * braco)
	livre.z = minf(livre.z, -FRENTE_DO_PEITO * braco)
	livre = tronco * livre
	livre = ombro + (livre - ombro).limit_length(braco * ESTICADO + TAMANHO_DA_MAO)
	mao.origin = outro_ombro + (mao.origin + livre - cabo - outro_ombro).limit_length(braco * ESTICADO)
	if _qual == "lanca":
		mao.basis = _desviar_do_ombro(mao, outro_ombro, tronco.basis.x, OMBREIRA * braco) * mao.basis
	elif _qual == "cajado": # os golpes dele são magia: a haste mais alta não muda quem é atingido
		mao.basis = _passar_dos_joelhos(esqueleto, mao) * mao.basis
	_alcancar(esqueleto, esqueleto.find_bone("J_Bip_R_UpperArm"), mao.origin, tronco.basis * Vector3(1.0, -0.8, 0.0))
	_rolar(esqueleto, esqueleto.find_bone("J_Bip_R_UpperArm"), ROLO_DO_BRACO)
	esqueleto.set_bone_global_pose(direita, Transform3D(mao.basis, esqueleto.get_bone_global_pose(direita).origin))
	cabo = mao * _arma.transform * (Vector3.UP * pega)
	var dedos := ombro.direction_to(cabo).slide((mao.basis * _arma.basis.y).normalized()).normalized()
	_alcancar(esqueleto, esqueleto.find_bone("J_Bip_L_UpperArm"), cabo - dedos * TAMANHO_DA_MAO, tronco.basis * Vector3(-1.0, -0.2, -0.6))
	_rolar(esqueleto, esqueleto.find_bone("J_Bip_L_UpperArm"), ROLO_DO_BRACO)
	_apontar(esqueleto, esqueleto.find_bone("J_Bip_L_Hand"), dedos)

## Giro da mão que tira do ombro a haste comprida que sobra para trás, abrindo-a para fora.
func _desviar_do_ombro(mao: Transform3D, ombro: Vector3, para_fora: Vector3, folga: float) -> Basis:
	var ate_o_ombro := ombro - mao * _arma.position
	var para_tras := -(mao.basis * _arma.basis.y).normalized()
	var minimo := asin(clampf(folga / ate_o_ombro.length(), 0.0, 1.0))
	var falta := minimo - para_tras.angle_to(ate_o_ombro)
	if falta <= 0.0:
		return Basis()
	var fora := (para_tras.slide(ate_o_ombro.normalized()) + para_fora.slide(ate_o_ombro.normalized()) * 0.5).normalized()
	return Basis(Quaternion(para_tras, ate_o_ombro.normalized() * cos(minimo) + fora * sin(minimo)))

## Giro da mão que levanta por cima dos joelhos a ponta do cristal: no golpe agachado ela entraria na saia.
func _passar_dos_joelhos(esqueleto: Skeleton3D, mao: Transform3D) -> Basis:
	var haste := (mao.basis * _arma.basis.y).normalized()
	var rumo := (haste.slide(Vector3.UP) + Vector3.FORWARD * 0.3).normalized()
	var falta := 0.0
	for lado: String in ["L", "R"]:
		var joelho := esqueleto.get_bone_global_pose(esqueleto.find_bone("J_Bip_%s_LowerLeg" % lado)).origin + SAIA_NO_JOELHO - mao * _arma.position
		var longe := joelho.dot(rumo)
		var ao_lado := (joelho.slide(Vector3.UP) - rumo * longe).length()
		var subida := atan2(joelho.y, longe) - asin(clampf(haste.y, -1.0, 1.0))
		falta = maxf(falta, subida * smoothstep(0.0, 0.15, longe) * smoothstep(0.5, 0.3, ao_lado))
	return Basis(rumo.cross(Vector3.UP), minf(falta, PI / 2.0))

## Gira o osso em torno de si mesmo sem levar junto o que vem depois dele.
func _rolar(esqueleto: Skeleton3D, i: int, angulo: float) -> void:
	var filho := esqueleto.get_bone_children(i)[0]
	var depois := esqueleto.get_bone_global_pose(filho)
	var pose := esqueleto.get_bone_global_pose(i)
	pose.basis = Basis(pose.origin.direction_to(depois.origin), angulo) * pose.basis
	esqueleto.set_bone_global_pose(i, pose)
	esqueleto.set_bone_global_pose(filho, depois)
