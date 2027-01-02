class_name Mantis
extends Criatura
## Mimic Mantis. Parada, é uma flor: corpo enterrado, olhos apagados, sem reagir a quem passa longe. Chegar
## perto ou bater nela a desperta: sai da terra com as foices já armadas. Se desistir, volta a ser flor.

const CLIPE_DESPERTA := 0.6


func _ready() -> void:
	super()
	_acender(0.0, 0.0)


func _processar_parado() -> void:
	if _jogador == null or global_position.distance_to(_jogador.global_position) > DISTANCIA_SONO:
		if _anim.current_animation == "Planta" and _anim.current_animation_position < TEMPO_ATE_DORMIR:
			return
		super()
		return
	velocity.x = 0.0
	velocity.z = 0.0
	_animar(true)
	_acender(0.0, 0.0)
	_tocar_animacao("Idle", true)
	if global_position.distance_to(_jogador.global_position) <= float(_dados["disfarce"]["perto"]):
		_despertar()


func _tocar_animacao(nome: StringName, loop: bool = false) -> void:
	super(&"Planta" if nome == &"Idle" and estado == "parado" else nome, loop)


func _despertar() -> void:
	estado = "despertando"
	_tempo_estado = 0.0
	_acender(1.0, 1.0)
	_tocar_animacao("Desperta")
	Som.tocar("mantis_desperta", global_position)
	EfeitosCombate.poeira(get_parent(), global_position, 1.1)


func _processar_outro(delta: float) -> void:
	if estado != "despertando":
		return
	velocity.x = 0.0
	velocity.z = 0.0
	_tempo_estado += delta
	if _jogador:
		_olhar_para(_jogador.global_position)
	if _tempo_estado >= CLIPE_DESPERTA:
		estado = "perseguindo"
		_tempo_estado = 0.0


func disfarcada() -> bool:
	return estado == "parado"


## Com a feat/armas-2 (PR #74), Monstro chama isto quando apanha parado ou quando o grupo apanha.
func acordar() -> void:
	if disfarcada():
		_despertar()


func receber_golpe(dano: int, origem: Node3D, interrompe: bool) -> void:
	super(dano, origem, interrompe)
	acordar()
