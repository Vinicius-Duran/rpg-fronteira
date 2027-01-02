class_name Tigre
extends Criatura
## Twinhead Tiger. A cabeça da esquerda morde primeiro; a da direita espera a esquiva e morde depois, de
## mira nova e com o próprio lampejo. Atordoar ou ferir entre as duas cala a segunda.

var _segunda_mordeu: bool = false


func _processar_preparando(delta: float) -> void:
	_segunda_mordeu = false
	osso_da_arma = "b_Head"
	super(delta)


func _processar_atacando(delta: float) -> void:
	if _segunda_mordeu:
		super(delta)
		return
	var mordida: Dictionary = _dados["segunda_mordida"]
	_tempo_estado += delta
	velocity.x = 0.0
	velocity.z = 0.0
	var falta := float(mordida["espera"]) - _tempo_estado
	if falta > ANTECEDENCIA_AVISO:
		if _jogador:
			_olhar_para(_jogador.global_position)
	elif falta + delta > ANTECEDENCIA_AVISO:
		osso_da_arma = "c_Head"
		_avisar_golpe()
	if falta <= CONTATO_DO_GOLPE:
		_tocar_animacao("Mordida2")
		if _jogador and global_position.distance_to(_jogador.global_position) > raio() + 0.9:
			var bote := global_basis.z * float(mordida["avanco"]) / CONTATO_DO_GOLPE
			velocity.x = bote.x
			velocity.z = bote.z
	if falta <= 0.0:
		_segunda_mordeu = true
		_tempo_estado = 0.0
		Som.tocar(id + "_ataque", global_position)
		if _jogador and global_position.distance_to(_jogador.global_position) <= float(_dados["alcance"]) and _no_cone(_jogador.global_position):
			_jogador.receber_golpe(int(mordida["dano"]), self)
