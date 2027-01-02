class_name RespiracaoAgua
extends Habilidade

# Os três cortes têm tempos próprios em dados/combate.json: não mudam quando o combo leve muda.
var _jogador: Jogador
var _cortes_restantes: int = 0
var _indice_corte: int = 0
var _golpe_atual: Dictionary = {}
var _acertou_no_corte: bool = false
var _pos_anterior: float = 0.0

func _process(delta: float) -> void:
	super._process(delta)
	if _cortes_restantes <= 0:
		return
	if _jogador.estado != "usando":
		# O jogador saiu de "usando" por conta própria (ferido ou derrubado no meio da sequência —
		# code review ciclo 0, achado 3): interrompe sem tocar mais cortes nem no estado. Forçar
		# "livre" aqui ressuscitava quem tinha morrido no meio da Água.
		_cortes_restantes = 0
		_jogador.espada().parar_de_riscar()
		return
	# Lido direto do AnimationPlayer, não acumulado por delta aqui: um relógio próprio
	# dessincroniza para sempre da animação de verdade assim que tocar_animacao_de_golpe é
	# chamado fora do laço normal de _process (ver nota em Jogador.posicao_na_animacao — code
	# review ciclo 1, achado 2). janela_de/ate/livre do GOLPES já estão no tempo original da
	# animação, então comparam direto com a posição, sem precisar descontar "inicio".
	var pos: float = _jogador.posicao_na_animacao()
	var janela_de: float = _golpe_atual["janela_de"]
	var janela_ate: float = _golpe_atual["janela_ate"]
	var livre: float = _golpe_atual["livre"]
	# "pos dentro da janela" sozinho perde o acerto se um quadro mais lento avançar de uma vez só
	# de antes de janela_de para depois de janela_ate (confirmado na captura de tela do ciclo 2: o
	# 3º corte, com a janela mais estreita, 0,05 s, falhou assim numa das capturas) — o teste
	# certo é "a janela ficou entre o quadro anterior e este", não "a posição está nela agora".
	if not _acertou_no_corte and pos >= janela_de and _pos_anterior <= janela_ate:
		_acertar()
		_acertou_no_corte = true
	_pos_anterior = pos
	if pos >= livre:
		_cortes_restantes -= 1
		_jogador.espada().parar_de_riscar()
		if _cortes_restantes <= 0:
			# Só força "livre" se o jogador ainda estiver "usando" por conta da Água: devolver o
			# controle agora, e não 0,15 s antes do fim visual como no ciclo 1, é o que faz o
			# terceiro golpe aparecer por inteiro.
			if _jogador.estado == "usando":
				_jogador._liberar()
		else:
			_iniciar_corte()

func _executar(jogador: Jogador) -> void:
	_jogador = jogador
	_cortes_restantes = int(_definicao.get("golpes", 3))
	_indice_corte = 0
	jogador.estado = "usando"
	_iniciar_corte()

func _iniciar_corte() -> void:
	var cortes: Array = Jogador.COMBATE.cortes_agua
	_golpe_atual = cortes[_indice_corte % cortes.size()]
	_indice_corte += 1
	_acertou_no_corte = false
	# Reseta para o início desta animação (não o fim da anterior): senão, se a anterior tiver
	# terminado acima de janela_ate deste novo corte, o cruzamento já nasceria "ultrapassado" e
	# _acertar() nunca dispararia neste corte.
	_pos_anterior = _golpe_atual["inicio"]
	_jogador.tocar_animacao_de_golpe(_golpe_atual["anim"], _golpe_atual["inicio"])
	_jogador.espada().riscar(Espada.COR_AGUA)

func _acertar() -> void:
	var alcance: float = float(_definicao.get("alcance", 3.0))
	var arco := deg_to_rad(float(_definicao.get("arco_graus", 180.0)))
	var mult: float = float(_definicao.get("multiplicador", 1.2))
	for monstro in _jogador.get_tree().get_nodes_in_group("monstros"):
		if monstro.estado == "morto":
			continue
		var onde: Vector3 = monstro.ponto_perto(_jogador.global_position)
		if _jogador.global_position.distance_to(onde) > alcance:
			continue
		if not _jogador.no_arco_frontal(onde, arco):
			continue
		_jogador.ferir(monstro, _jogador.calcular_dano_de_habilidade(mult), false, Espada.COR_AGUA, 1.0, true)
