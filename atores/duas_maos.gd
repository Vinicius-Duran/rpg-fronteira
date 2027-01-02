class_name DuasMaos
extends Postura
## Leva a mão esquerda ao cabo da arma que a direita segura, seja qual for a animação. Correndo e
## rolando a mão se solta, para o braço poder balançar; o cajado só pede as duas mãos no golpe.

const SOLTA := ["esquivando", "ferido", "caido"]
const TAMANHO_DA_MAO := 0.075

var _arma: Espada
var _pega: Vector3 # no eixo da arma
var _heroi: Jogador = null
var _sempre: bool

func _init(arma: Espada, qual: String) -> void:
	_arma = arma
	_sempre = qual != "cajado"
	_pega = Vector3.UP * float({"espada_longa": -0.16, "machado": -0.24, "lanca": -0.34}.get(qual, 0.26))

func _ready() -> void:
	_heroi = _arma._corpo as Jogador

func _process(delta: float) -> void:
	if _heroi == null: # só imagem, sem jogo
		influence = 1.0 if _sempre and _arma.is_visible_in_tree() else 0.0
		return
	var segura: bool = not _heroi.estado in SOLTA and not (_heroi.estado == "livre" and (not _sempre or _heroi._no_ar or _heroi.andando()))
	influence = move_toward(influence, 1.0 if segura and _arma.is_visible_in_tree() else 0.0, delta * 8.0)

func _process_modification_with_delta(delta: float) -> void:
	var esqueleto := get_skeleton()
	if esqueleto == null or influence == 0.0:
		return
	var mao := esqueleto.get_bone_global_pose(esqueleto.find_bone("J_Bip_R_Hand"))
	var cabo := mao * _arma.transform * _pega
	var ombro := esqueleto.get_bone_global_pose(esqueleto.find_bone("J_Bip_L_UpperArm")).origin
	var eixo := (mao.basis * _arma.basis.y).normalized()
	var dedos := ombro.direction_to(cabo).slide(eixo).normalized()
	alcancar = {"J_Bip_L_UpperArm": [cabo - dedos * TAMANHO_DA_MAO, Vector3(-1.0, -0.8, 0.3)]}
	mirar = {"J_Bip_L_Hand": dedos}
	super(delta)
