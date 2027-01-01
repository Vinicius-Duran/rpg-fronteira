extends Habilidade
## Junta relâmpagos na mão esquerda, agachado, e atravessa o campo até cravá-la no primeiro inimigo.

const COR := Color(0.35, 0.7, 1.0)
const POSE_CARGA := 0.2
const POSE_INVESTIDA := 0.2
const PAUSA_NO_IMPACTO := 0.14
const DURACAO_FIM := 0.3
const DURACAO_TRILHA := 0.7

enum { PARADA, CARREGANDO, INVESTINDO, TERMINANDO }

var _etapa: int = PARADA
var _tempo: float = 0.0
var _andou: float = 0.0
var _jogador: Jogador
var _direcao: Vector3
var _mao: BoneAttachment3D
var _luz: OmniLight3D
var _bola: MeshInstance3D
var _raios: Raios
var _trilha: Array = [] # [ponto no chão, idade]
var _ate_vulto: float = 0.0

func _executar(jogador: Jogador) -> void:
	_jogador = jogador
	_etapa = CARREGANDO
	_tempo = 0.0
	_andou = 0.0
	_trilha.clear()
	jogador.estado = "usando"
	_mirar()
	jogador.tocar_animacao_de_golpe("Jump_Land", POSE_CARGA, 0.0)
	_montar()
	jogador._aproximar_camera(9.0, float(_definicao["carga"]) * 3.0)

func _mirar() -> void:
	_direcao = _jogador._direcao_movimento_atual()
	var alvo := _jogador.alvo if is_instance_valid(_jogador.alvo) and _jogador.alvo.estado != "morto" else _jogador._inimigo_a_frente(_direcao, float(_definicao["distancia"]) + 1.0)
	if alvo != null:
		_direcao = alvo.global_position - _jogador.global_position
		_direcao.y = 0.0
		_direcao = _direcao.normalized()
	_jogador._visual.basis = Basis.looking_at(_direcao, Vector3.UP)

func _montar() -> void:
	_mao = BoneAttachment3D.new()
	_mao.bone_name = "J_Bip_L_Hand"
	_jogador._esqueleto.add_child(_mao)
	_luz = OmniLight3D.new()
	_luz.light_color = COR
	_luz.omni_range = 7.0
	_luz.light_energy = 0.0
	_mao.add_child(_luz)
	_bola = EfeitosCombate._chapa(_mao, Vector3(-0.1, 0.0, 0.0), 1.0, EfeitosCombate._material(EfeitosCombate.SHADER_CLARAO, COR))
	_raios = Raios.new()
	add_child(_raios)

func _physics_process(delta: float) -> void:
	if _etapa == PARADA:
		return
	if _jogador.estado != "usando": # apanhou, caiu ou foi levado para a pousada
		_terminar()
		return
	_tempo += delta
	_jogador.velocity = Vector3.ZERO # no ar, a investida não cai
	match _etapa:
		CARREGANDO:
			var t := clampf(_tempo / float(_definicao["carga"]), 0.0, 1.0)
			_luz.light_energy = t * 4.0
			_jogador.tremer(t * 0.6)
			if t == 1.0:
				_partir()
		INVESTINDO:
			_avancar(delta)
		TERMINANDO:
			_luz.light_energy = maxf(4.0 * (1.0 - _tempo / DURACAO_FIM), 0.0)
			if _tempo >= DURACAO_FIM:
				_terminar()
	if _etapa != PARADA:
		_desenhar(delta)

func _partir() -> void:
	_etapa = INVESTINDO
	_mirar()
	_jogador.tocar_animacao_de_golpe("Shield_Dash_RM", POSE_INVESTIDA, 0.0)
	_ate_vulto = 0.0
	EfeitosCombate.onda(get_tree().root, _jogador.global_position, 2.2, COR, 0.35)
	EfeitosCombate.riscos(get_tree().root, _jogador.global_position + Vector3.UP * 0.4, -_direcao * 9.0, 24, Color(0.6, 0.85, 1.0, 0.9), 0.5, 0.3, true)

func _avancar(delta: float) -> void:
	var passo := minf(float(_definicao["velocidade"]) * delta, float(_definicao["distancia"]) - _andou)
	var de := _jogador.global_position
	var ate := _jogador.mover_ate(de + _direcao * passo)
	var andou := Vector2(ate.x - de.x, ate.z - de.z).length()
	_andou += andou
	_trilha.append([ate, 0.0])
	_ate_vulto -= delta
	if _ate_vulto <= 0.0:
		_ate_vulto = 0.06
		EfeitosCombate.vulto(get_tree().root, _jogador._visual, Color(COR, 0.35), 0.22)
	var alvo := _alvo_na_mao()
	if alvo != null:
		_cravar(alvo)
	elif andou < passo * 0.5 or _andou >= float(_definicao["distancia"]) - 0.01:
		_etapa = TERMINANDO
		_tempo = 0.0

func _alvo_na_mao() -> Monstro:
	for monstro: Monstro in get_tree().get_nodes_in_group("monstros"):
		var ate := monstro.ponto_perto(_jogador.global_position) - _jogador.global_position
		if monstro.estado != "morto" and ate.length() <= float(_definicao["raio"]) and (ate.dot(_direcao) > 0.0 or ate.length() <= monstro.raio()): # dentro de um corpo enorme, não há frente
			return monstro
	return null

func _cravar(alvo: Monstro) -> void:
	_etapa = TERMINANDO
	_tempo = 0.0
	var raiz := get_tree().root
	var ponto := alvo.ponto_perto(_jogador.global_position) + Vector3.UP * minf(1.1, alvo.altura() * 0.6) - _direcao * 0.3
	alvo.empurrar(_direcao * float(_definicao["empurrao"]))
	_jogador.ferir(alvo, _jogador.calcular_dano_de_habilidade(float(_definicao["multiplicador"])), true, COR, 1.6)
	alvo.congelar(PAUSA_NO_IMPACTO)
	_jogador.congelar(PAUSA_NO_IMPACTO)
	_jogador.tremer(3.0)
	EfeitosCombate.clarao(raiz, ponto, 3.4, COR, 0.4)
	EfeitosCombate.faiscas(raiz, ponto, _direcao + Vector3.UP * 0.4, 36, COR, 13.0)
	EfeitosCombate.onda(raiz, alvo.global_position, 2.8, COR, 0.4)

func _desenhar(delta: float) -> void:
	for ponto in _trilha:
		ponto[1] += delta
	while not _trilha.is_empty() and _trilha[0][1] > DURACAO_TRILHA:
		_trilha.pop_front()
	var mao := _mao.global_position
	var forca := clampf(_luz.light_energy / 4.0, 0.0, 1.0)
	_bola.scale = Vector3.ONE * (0.3 + 0.9 * forca) * randf_range(0.85, 1.15)
	var arcos := []
	for i in roundi(4 + 6 * forca):
		var para := Vector3(randfn(0.0, 1.0), randfn(0.0, 1.0), randfn(0.0, 1.0)).normalized() * randf_range(0.4, 1.0) * (0.4 + forca * 0.6)
		arcos.append([mao, mao + para, 0.2])
	if _jogador.is_on_floor():
		for i in 2:
			arcos.append([mao, _jogador.global_position + Vector3(randfn(0.0, 0.6), 0.03, randfn(0.0, 0.6)), 0.16])
	# Rente ao chão, por onde passou, os relâmpagos continuam correndo.
	for i in _trilha.size() - 1:
		var resta: float = 1.0 - _trilha[i][1] / DURACAO_TRILHA
		for k in 2:
			var de: Vector3 = _trilha[i][0] + Vector3(randfn(0.0, 0.2), 0.04, randfn(0.0, 0.2))
			var ate: Vector3 = _trilha[i + 1][0] + Vector3(randfn(0.0, 0.3), 0.04 + randf() * 0.35, randfn(0.0, 0.3))
			arcos.append([de, ate, 0.24 * resta])
	_raios.desenhar(arcos, delta)

func _terminar() -> void:
	_etapa = PARADA
	_mao.queue_free()
	_raios.queue_free()
	if _jogador.estado == "usando":
		_jogador._liberar()
