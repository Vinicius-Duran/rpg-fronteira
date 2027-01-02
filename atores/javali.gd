class_name Javali
extends Criatura
## De perto, chifra. De longe, raspa o chão mirando o herói e investe em linha reta: não faz curva, não
## para com golpe e, se der de cara com árvore, pedra ou parede, fica tonto. Ver "investida" nos dados.

const PASSO_DA_POEIRA := 0.12

var _descanso_investida: float = 1.0
var _rumo := Vector3.ZERO
var _partida := Vector3.ZERO
var _acertou: bool = false
var _poeira: float = 0.0


func _processar_perseguindo(delta: float) -> void:
	_descanso_investida -= delta
	super(delta)
	if estado != "perseguindo" or _jogador == null or _descanso_investida > 0.0 or not _vaga_de_ataque_livre():
		return
	var investida: Dictionary = _dados["investida"]
	var distancia := global_position.distance_to(_jogador.global_position)
	if distancia < float(investida["de_perto"]) or distancia > float(investida["de_longe"]):
		return
	var olhos := Vector3.UP * 0.6
	if raio_no_cenario(self, global_position + olhos, _jogador.global_position + olhos).is_empty():
		estado = "raspando"
		_tempo_estado = 0.0


func _processar_outro(delta: float) -> void:
	var investida: Dictionary = _dados["investida"]
	_tempo_estado += delta
	if estado == "raspando":
		velocity.x = 0.0
		velocity.z = 0.0
		_tocar_animacao("Block", true)
		var falta := float(investida["preparacao"]) - _tempo_estado
		if falta > ANTECEDENCIA_AVISO:
			if _jogador:
				_olhar_para(_jogador.global_position)
		elif falta + delta > ANTECEDENCIA_AVISO:
			_avisar_golpe()
		if falta <= 0.0:
			estado = "investindo"
			_tempo_estado = 0.0
			_acertou = false
			_partida = global_position
			_rumo = Vector3(global_basis.z.x, 0.0, global_basis.z.z).normalized()
			Som.tocar(id + "_ataque", global_position)
		return
	# "investindo": as batidas lidas aqui são as do último move_and_slide.
	if _tempo_estado > delta and _bateu():
		return
	var pressa := clampf(_tempo_estado / 0.25, 0.35, 1.0) * float(investida["velocidade"]) * fator_velocidade
	velocity.x = _rumo.x * pressa
	velocity.z = _rumo.z * pressa
	_tocar_animacao("Running_A", true)
	_poeira -= delta
	if _poeira <= 0.0:
		_poeira = PASSO_DA_POEIRA
		EfeitosCombate.poeira(get_parent(), global_position - _rumo * 0.6, 0.35)
	if not _acertou and _jogador:
		var ate := _jogador.global_position - global_position
		if absf(ate.y) < altura() and Vector2(ate.x, ate.z).length() <= raio() + 0.95 and ate.dot(_rumo) > 0.0:
			_acertou = true
			_jogador.receber_golpe(int(investida["dano"]), self)
			if estado != "investindo": # aparado
				return
			_parar_investida()
			return
	if global_position.distance_to(_partida) >= float(investida["distancia"]):
		_parar_investida()


func _bateu() -> bool:
	for i in get_slide_collision_count():
		var batida := get_slide_collision(i)
		if batida.get_normal().dot(_rumo) > -0.6:
			continue
		_parar_investida()
		if not batida.get_collider() is CharacterBody3D:
			EfeitosCombate.poeira(get_parent(), batida.get_position(), 1.0)
			Som.tocar("javali_batida", global_position)
			empurrar(-_rumo * 3.0)
			atordoar(float(_dados["investida"]["tonto"]))
		return true
	return false


func _parar_investida() -> void:
	_descanso_investida = float(_dados["investida"]["descanso"])
	estado = "atacando"
	_tempo_estado = float(_dados["intervalo"]) * 0.5
	_tocar_animacao("Idle", true)


func _largar_ataque() -> void:
	super()
	if estado in ["raspando", "investindo"]:
		estado = "perseguindo"
		_tempo_estado = 0.0
		_descanso_investida = float(_dados["investida"]["descanso"])
