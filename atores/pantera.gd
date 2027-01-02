class_name Pantera
extends Criatura
## Executor Panther. De perto, patada com a lâmina do antebraço. De longe, some na sombra, dá a volta até as
## costas do herói e salta: antes do salto os olhos se acendem no escuro, e é a hora de sair ou aparar.
## Apanhar escondida a revela. Números em "emboscada", em dados/monstros.json.

const SOMBRAS := ["sumindo", "sombra", "espreita"]
const CONTATO_DO_SALTO := 0.5 # no clipe "Salto", quando as mãos tocam o chão
const PARTIDA_DO_SALTO := 0.08

var _descanso_emboscada: float = 1.5
var _destino := Vector3.ZERO
var _acertou: bool = false


func _processar_perseguindo(delta: float) -> void:
	_descanso_emboscada -= delta
	super(delta)
	if estado != "perseguindo" or _jogador == null or _descanso_emboscada > 0.0:
		return
	var distancia := global_position.distance_to(_jogador.global_position)
	if distancia >= float(_dados["emboscada"]["de_perto"]) and distancia <= PERCEPCAO:
		estado = "sumindo"
		_tempo_estado = 0.0
		Som.tocar("pantera_sumir", global_position)
		EfeitosCombate.vulto(get_parent(), _visual, Color(0.05, 0.03, 0.09, 0.7), 0.5)


func _processar_outro(delta: float) -> void:
	var emboscada: Dictionary = _dados["emboscada"]
	_tempo_estado += delta
	if _jogador == null:
		_aparecer()
		estado = "parado"
		return
	match estado:
		"sumindo":
			velocity.x = 0.0
			velocity.z = 0.0
			var some := clampf(_tempo_estado / float(emboscada["sumir"]), 0.0, 1.0)
			_presenca(1.0 - some)
			_acender(1.0 - some, 1.0 - some)
			if some >= 1.0:
				estado = "sombra"
				_tempo_estado = 0.0
		"sombra":
			var centro := _jogador.global_position
			var atras := -(_jogador as Jogador).direcao_frente() * float(emboscada["distancia"])
			var costas := centro + atras
			# Em arco, e não por dentro do herói.
			var daqui := global_position - centro
			var angulo := rotate_toward(atan2(daqui.x, daqui.z), atan2(atras.x, atras.z), 0.8)
			var passo := centro + Vector3(sin(angulo), 0.0, cos(angulo)) * atras.length()
			_olhar_para(passo)
			_mover_para(passo)
			velocity.x *= float(emboscada["pressa"])
			velocity.z *= float(emboscada["pressa"])
			var chegou := Vector2(costas.x - global_position.x, costas.z - global_position.z).length() < 1.2
			if chegou or _tempo_estado >= float(emboscada["volta"]):
				if global_position.distance_to(_jogador.global_position) > float(emboscada["alcance"]):
					_desistir()
					return
				estado = "espreita"
				_tempo_estado = 0.0
				Som.tocar("pantera_aviso", global_position)
				EfeitosCombate.clarao(self, to_local(_ponto_da_arma()), 1.1, cor_olhos, 0.4)
		"espreita":
			_espreitar(emboscada)
		"saltando":
			_saltar(emboscada)


func _espreitar(emboscada: Dictionary) -> void:
	velocity.x = 0.0
	velocity.z = 0.0
	_tocar_animacao("Block", true)
	var aviso := float(emboscada["aviso"])
	var falta := aviso - _tempo_estado
	_presenca(clampf(_tempo_estado / aviso, 0.0, 1.0) * 0.35)
	_acender(1.0 + 1.6 * clampf(_tempo_estado / 0.2, 0.0, 1.0), 0.0)
	if falta > CONTATO_DO_SALTO * 0.3:
		_olhar_para(_jogador.global_position)
		_destino = _mirar_salto(float(emboscada["alcance"]), 0.9)
	if falta <= 0.0:
		estado = "saltando"
		_tempo_estado = 0.0
		_acertou = false
		_aparecer()
		_avisar_golpe()
		_tocar_animacao("Salto")
		velocity.y = _gravidade * (CONTATO_DO_SALTO - PARTIDA_DO_SALTO) * 0.5
		Som.tocar("pantera_ataque", global_position)


func _saltar(emboscada: Dictionary) -> void:
	if _tempo_estado < CONTATO_DO_SALTO:
		_voar_para(_destino, CONTATO_DO_SALTO - _tempo_estado)
	else:
		velocity.x = 0.0
		velocity.z = 0.0
	if not _acertou and _tempo_estado >= CONTATO_DO_SALTO - 0.08:
		_acertou = true
		EfeitosCombate.poeira(get_parent(), global_position, 0.7)
		if global_position.distance_to(_jogador.global_position) <= float(emboscada["raio"]) and _no_cone(_jogador.global_position):
			_jogador.receber_golpe(int(emboscada["dano"]), self)
	if estado == "saltando" and _tempo_estado >= 0.9:
		_desistir()
		estado = "atacando" # cansada: a hora de revidar
		_tempo_estado = 0.0
		_tocar_animacao("Idle", true)


func _desistir() -> void:
	_descanso_emboscada = float(_dados["emboscada"]["descanso"])
	_aparecer()
	estado = "perseguindo"
	_tempo_estado = 0.0


func _aparecer() -> void:
	_presenca(1.0)
	_acender(1.0, 1.0)


func _presenca(quanto: float) -> void:
	for malha in _malhas_visuais:
		malha.set_instance_shader_parameter("presenca", quanto)
		malha.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if quanto > 0.3 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func escondida() -> bool:
	return estado in SOMBRAS


func receber_golpe(dano: int, origem: Node3D, interrompe: bool) -> void:
	if escondida():
		_desistir()
		estado = "preparando" # o golpe a interrompe como interromperia a patada
	super(dano, origem, interrompe)
	if estado == "morto":
		_aparecer()
		_acender(0.0, 0.0)


func _largar_ataque() -> void:
	super()
	if escondida() or estado == "saltando":
		_desistir()
