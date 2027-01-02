extends RefCounted
# Jeitos de lutar com as oito armas: segurar o botão, tiro de longe, explosão, mergulho e recuo (issue 54).

const TODAS := ["espada", "laminas", "espada_longa", "machado", "lanca", "arco", "cajado", "punhos"]
const PRESSA := 8 # passos da física continuam de 1/60 s, só que oito vezes mais por segundo real

var _arena: Node3D

func _arvore() -> SceneTree:
	return Engine.get_main_loop() as SceneTree

func _correr(pressa: int) -> void:
	Engine.physics_ticks_per_second = 60 * pressa
	Engine.max_physics_steps_per_frame = 8 * pressa
	Engine.time_scale = pressa

## Herói com `arma` e um monstro parado à frente.
func _preparar(arma: String, personagem: Dictionary = {}, pontos: Dictionary = {}, conjunto: String = "") -> Array:
	Jogo.nova(0)
	Jogo.partida.personagem = personagem.merged({"arma": arma})
	Jogo.partida.pontos = pontos
	for lugar in Armadura.LUGARES:
		Jogo.partida.armaduras[lugar] = "%s_%s" % [conjunto, lugar] if conjunto else ""
	Jogo.partida.progressao.nivel = 6 # no ar já ataca e mergulha
	_arena = load("res://mundo/arena.tscn").instantiate()
	_arvore().root.add_child(_arena)
	await _arvore().process_frame
	for monstro in _arvore().get_nodes_in_group("monstros"):
		monstro.free()
	_correr(PRESSA) # só agora, para o monstro da arena não bater antes; e a cada vez, porque o herói que sai devolve o tempo ao normal
	var jogador := _arvore().get_first_node_in_group("jogador") as Jogador
	jogador.teletransportar(Vector3(0.0, 0.05, 4.0))
	jogador._visual.basis = Basis()
	var monstro: Monstro = load("res://atores/monstro.tscn").instantiate()
	monstro.position = Vector3(0.0, 0.05, -3.0)
	_arena.add_child(monstro)
	monstro.vida = 100000
	monstro.paralisar(999.0)
	await _avancar(0.3)
	return [jogador, monstro]

func _destruir() -> void:
	Input.action_release("leve")
	_arena.queue_free()
	Jogo.nova(0)
	await _arvore().process_frame
	_correr(1)
	Engine.max_physics_steps_per_frame = 8

func _avancar(segundos: float) -> void:
	for i in ceili(segundos * 60.0):
		await _arvore().physics_frame

func _ate(condicao: Callable, limite: float = 4.0) -> bool:
	for i in ceili(limite * 60.0):
		if condicao.call():
			return true
		await _arvore().physics_frame
	return false

func _falhou(ok: bool, onde: String) -> bool:
	if not ok:
		print("  falhou: ", onde)
	return not ok

func _botao(apertado: bool) -> void:
	var evento := InputEventAction.new()
	evento.action = "leve"
	evento.pressed = apertado
	Input.parse_input_event(evento)
	Input.flush_buffered_events()

## Segurar o botão carrega com as oito armas: parado, em cada ponto da sequência, e emendando no meio
## do golpe anterior. Segurar nunca solta o leve antes, e clicar nunca vira carga.
func test_segurar_o_botao_carrega_com_cada_arma() -> bool:
	var ok := true
	for arma: String in TODAS:
		var cena := await _preparar(arma)
		var jogador: Jogador = cena[0]
		var monstro: Monstro = cena[1]
		monstro.global_position = Vector3(0.0, 0.05, -30.0)
		for n in jogador._finalizadores().size():
			for no_meio: bool in [false, true]:
				await _ate(func() -> bool: return jogador.estado == "livre" and jogador.is_on_floor())
				await _avancar(0.1)
				jogador.folego.atual = jogador.folego.maximo
				jogador._combo = n
				if no_meio: # o clique gasta o golpe n, e a carga vem no seguinte
					_botao(true)
					await _avancar(0.05)
					_botao(false)
					var certo_no_clique := await _ate(func() -> bool: return jogador._pos_golpe >= float(jogador._golpe_atual.get("janela_de", 0.0)), 1.0)
					ok = ok and not _falhou(certo_no_clique and jogador.estado == "atacando", "%s clique %d" % [arma, n])
				var do_clique := jogador._golpe_atual
				_botao(true)
				var soltou := [false]
				var carregou := await _ate(func() -> bool:
					soltou[0] = soltou[0] or (jogador.estado == "atacando" and jogador._golpe_atual != do_clique and jogador._pos_golpe >= float(jogador._golpe_atual.janela_de))
					return jogador.estado == "carregando", 0.35 if not no_meio else 2.0)
				_botao(false)
				ok = ok and not _falhou(carregou and not soltou[0], "%s golpe %d, no meio: %s" % [arma, n, no_meio])
		await _destruir()
	return ok

## Ferido de longe, o monstro parado vem atrás de quem atirou.
func test_monstro_ferido_de_longe_persegue() -> bool:
	var cena := await _preparar("arco")
	var jogador: Jogador = cena[0]
	(cena[1] as Monstro).free()
	jogador.teletransportar(Vector3(0.0, 0.05, 8.5))
	var monstro: Monstro = load("res://atores/monstro.tscn").instantiate()
	monstro.position = Vector3(0.0, 0.05, -8.5)
	_arena.add_child(monstro)
	await _avancar(0.5)
	monstro.vida = 1000
	var ok := not _falhou(monstro.estado == "parado", "devia começar parado")
	jogador.atacar("leve")
	ok = not _falhou(await _ate(func() -> bool: return monstro.vida < 1000), "a flecha não chegou") and ok
	await _avancar(1.0)
	ok = not _falhou(monstro.estado == "perseguindo" and monstro.global_position.distance_to(jogador.global_position) < 16.0, "não veio: " + monstro.estado) and ok
	await _destruir()
	return ok

## Um tiro em um membro do grupo que dormia traz o grupo todo, mesmo se ele cair na hora.
func test_grupo_ferido_de_longe_vem_inteiro() -> bool:
	var ok := true
	for cai: bool in [false, true]:
		var cena := await _preparar("arco")
		var jogador: Jogador = cena[0]
		(cena[1] as Monstro).free()
		jogador.teletransportar(Vector3(0.0, 0.05, 9.0))
		var grupo := Grupo.new()
		grupo.ids.assign(["goblin", "goblin", "bruto"])
		grupo.raio = 1.5
		grupo.position = Vector3(0.0, 0.05, -7.5)
		_arena.add_child(grupo)
		await _avancar(0.5)
		var membros := grupo._vivos.duplicate()
		ok = ok and not _falhou(membros.all(func(m: Monstro) -> bool: return m.estado == "parado"), "deviam começar parados")
		membros[0].vida = 1 if cai else 1000
		membros[0].receber_golpe(5, jogador, false)
		await _avancar(1.0)
		for monstro: Monstro in membros.slice(1 if cai else 0):
			ok = ok and not _falhou(monstro.estado != "parado" and monstro.global_position.distance_to(jogador.global_position) < 15.0, "ficou: %s, cai: %s" % [monstro.estado, cai])
		await _destruir()
	return ok

## A explosão fere quem está ao lado, e não quem está atrás da parede.
func test_explosao_nao_atravessa_parede() -> bool:
	var ok := true
	for com_parede: bool in [false, true]:
		var cena := await _preparar("cajado")
		var jogador: Jogador = cena[0]
		var monstro: Monstro = cena[1]
		monstro.global_position = Vector3(0.0, 0.05, -2.0)
		if com_parede:
			var parede := StaticBody3D.new()
			var colisao := CollisionShape3D.new()
			colisao.shape = BoxShape3D.new()
			colisao.shape.size = Vector3(8.0, 6.0, 0.2)
			parede.add_child(colisao)
			_arena.add_child(parede)
			parede.global_position = Vector3(0.0, 3.0, -1.0)
			await _avancar(0.1)
		var bola := Projetil.soltar(jogador, jogador._golpes.pesado, 0.0, Vector3(0.0, 1.0, 1.0), Vector3(0.0, 1.0, -6.0), 0.0, 1)
		var qual := bola.get_instance_id()
		await _ate(func() -> bool: return not is_instance_id_valid(qual), 2.0)
		ok = ok and not _falhou((monstro.vida < 100000) != com_parede, "com parede: %s" % com_parede)
		await _destruir()
	return ok

## Quem atira de cima também mergulha uma vez só por pulo, mesmo apertando de novo no meio e segurando.
func test_mergulho_de_longe_e_um_por_pulo() -> bool:
	var ok := true
	for arma: String in ["arco", "cajado"]:
		var cena := await _preparar(arma)
		var jogador: Jogador = cena[0]
		jogador.teletransportar(Vector3(0.0, 30.0, 4.0))
		await _avancar(0.05)
		var mergulhos := 0
		var antes := INF # o segundo mergulho emenda no primeiro: só o instante do golpe volta atrás
		jogador.atacar("pesado")
		for i in 400:
			if jogador.is_on_floor():
				break
			var agora: bool = jogador.estado == "atacando" and jogador._golpe_atual == jogador._golpes.mergulho
			mergulhos += int(agora and jogador._pos_golpe < antes)
			if jogador._clique_guardado == "": # aperta de novo e fica segurando
				_botao(false)
				_botao(true)
			antes = jogador._pos_golpe if agora else INF
			await _arvore().physics_frame
		_botao(false)
		ok = ok and not _falhou(mergulhos == 1, "%s: %d mergulhos" % [arma, mergulhos])
		await _destruir()
	return ok

## O arqueiro que recua atirando anda com a passada ao contrário.
func test_arqueiro_recua_com_a_passada_ao_contrario() -> bool:
	var cena := await _preparar("arco")
	var jogador: Jogador = cena[0]
	jogador.atacar("leve")
	var ok := true
	for tecla: String in ["tras", "frente"]:
		Input.action_press(tecla)
		await _ate(func() -> bool:
			if jogador.estado == "livre":
				jogador.atacar("leve")
			return false, 0.6)
		await _ate(func() -> bool: return jogador.estado == "livre")
		jogador.atacar("leve")
		await _avancar(0.1)
		var local := jogador._frente_golpe.inverse() * jogador.velocity
		ok = ok and not _falhou(absf(local.z) > 0.4 and signf(jogador._anim.speed_scale) == -signf(local.z), "%s: passada %.2f, rumo %.2f" % [tecla, jogador._anim.speed_scale, local.z])
		Input.action_release(tecla)
	await _destruir()
	return ok

## O que a ficha promete é o que a luta faz: vida, fôlego, energia, dano recebido e passo, com raça,
## classe, pontos e armadura juntos. O arqueiro anda também enquanto atira.
func test_ficha_e_jogo_dao_os_mesmos_numeros() -> bool:
	var ok := true
	for caso: Array in [
		["espada", {}, {}, ""],
		["espada_longa", {"nome": "Ana", "raca": "meio_gigante", "classe": "cavaleiro", "subclasse": "espada_longa", "origem": "gente_comum"}, {"vitalidade": 10, "vida": 5}, "placas"],
		["arco", {"nome": "Ana", "raca": "elfo", "classe": "arqueiro", "subclasse": "cacador", "origem": "filho_das_feras"}, {"agilidade": 12}, "couro"],
	]:
		var cena := await _preparar(caso[0], caso[1], caso[2], caso[3])
		var jogador: Jogador = cena[0]
		var v := Distribuidor.valores(Jogo.partida, Jogo.partida.pontos)
		var onde: String = caso[0]
		ok = ok and not _falhou(jogador.vida_maxima == int(v.vida) and jogador.vida == int(v.vida), "%s vida %d de %d, ficha %s" % [onde, jogador.vida, jogador.vida_maxima, v.vida])
		ok = ok and not _falhou(roundf(jogador.folego.maximo) == v.folego and roundf(jogador.energia.maximo) == v.energia, onde + " fôlego e energia")
		Input.action_press("tras")
		await _avancar(0.6)
		var passo := jogador._no_plano(jogador.velocity).length() / Jogador.VELOCIDADE_ANDAR * 100.0
		ok = ok and not _falhou(absf(passo - v.velocidade) < 0.1, "%s anda a %.1f, ficha %.1f" % [onde, passo, v.velocidade])
		if jogador._regras.has("anda"):
			jogador.atacar("leve")
			await _avancar(0.2)
			passo = jogador._no_plano(jogador.velocity).length() / Jogador.VELOCIDADE_ANDAR / float(jogador._regras.anda) * 100.0
			ok = ok and not _falhou(jogador.estado == "atacando" and absf(passo - v.velocidade) < 0.1, "%s atira andando a %.1f, ficha %.1f" % [onde, passo, v.velocidade])
		Input.action_release("tras")
		await _ate(func() -> bool: return jogador.estado == "livre")
		var antes := jogador.vida
		jogador.receber_golpe(100, cena[1])
		ok = ok and not _falhou(antes - jogador.vida == roundi(v.defesa), "%s perde %d, ficha %.1f" % [onde, antes - jogador.vida, v.defesa])
		await _destruir()
	return ok
