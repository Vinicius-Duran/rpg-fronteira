class_name CajadoNoChao
extends Postura
## Parado, o mago apoia o cajado de pé ao lado do corpo.

const PUNHO := Vector3(0.40, 0.99, -0.20) # no espaço do esqueleto: -Z é a frente do herói

var _arma: Espada

func _init(arma: Espada) -> void:
	_arma = arma
	alcancar = {"J_Bip_R_UpperArm": [PUNHO, Vector3(1.0, -0.4, 0.8)]}

func _process(delta: float) -> void:
	var heroi := _arma._corpo as Jogador
	var apoia: bool = _arma.is_visible_in_tree() and (heroi == null or (heroi.estado == "livre" and not heroi._no_ar and not heroi.andando()))
	influence = move_toward(influence, 1.0 if apoia else 0.0, delta * 6.0)

func _process_modification_with_delta(delta: float) -> void:
	if influence == 0.0:
		return
	super(delta)
	var esqueleto := get_skeleton()
	var i := esqueleto.find_bone("J_Bip_R_Hand")
	var mao := esqueleto.get_bone_global_pose(i)
	mao.basis = Basis(Quaternion((mao.basis * _arma.basis.y).normalized(), Vector3.UP)) * mao.basis
	esqueleto.set_bone_global_pose(i, mao)
