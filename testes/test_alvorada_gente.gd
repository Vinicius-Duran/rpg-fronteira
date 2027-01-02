extends RefCounted
## Quem mora em Secondil e na mata, o que cada um faz, e as quatro missões da região do pedido ao pagamento.

const MISSOES := ["javalis", "barretes", "batedor", "tigre"]


func _arvore() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _abrir() -> Regiao:
	Jogo.partida = null # o herói cria a partida ao entrar
	var regiao: Regiao = load("res://mundo/regioes/alvorada.tscn").instantiate()
	_arvore().root.add_child(regiao)
	for i in 5:
		await _arvore().physics_frame
	Jogo.partida.personagem = {"nome": "Ayla"}
	return regiao


func _fechar(no: Node) -> void:
	no.queue_free()
	await _arvore().process_frame
	await _arvore().physics_frame


func _botao(tela: Conversa, comeco := "") -> bool:
	for botao: Button in tela.find_children("*", "Button", true, false):
		if not botao.is_queued_for_deletion() and botao.text.begins_with(comeco):
			botao.pressed.emit()
			await _arvore().process_frame
			return true
	return false


func test_cada_posto_tem_o_seu_morador_e_ele_conversa() -> bool:
	var regiao := await _abrir()
	var jogador: Jogador = regiao.get_node("%Jogador")
	var ok := true
	var quantos := 0
	for postos: String in ["Secondil/Postos", "Floresta/PostosGuarda", "Secondil/Rotas"]:
		for marca: Node3D in regiao.get_node(postos).get_children():
			quantos += 1
			var morador := regiao.get_node_or_null("Moradores/" + String(marca.name)) as Morador
			if morador == null or (not marca is Path3D and morador.global_position.distance_to(marca.global_position) > 0.01):
				print("  sem morador no lugar: ", marca.name)
				ok = false
				continue
			if morador.falas_de_agora(Jogo.partida).is_empty():
				print("  ", marca.name, " não tem o que dizer")
				ok = false
			morador.interagir(jogador)
			await _arvore().process_frame
			var tela := _arvore().root.get_child(-1) as Conversa
			if tela == null:
				print("  ", marca.name, " não conversa")
				ok = false
				continue
			tela.fechar()
			await _arvore().process_frame
	await _fechar(regiao)
	return ok and quantos == 21


func test_servicos_que_a_vila_promete() -> bool:
	var regiao := await _abrir()
	var faltam := ["missoes", "pousada", "pocoes", "forja", "espadas"]
	for morador: Node in regiao.get_node("Moradores").get_children():
		if morador is Morador:
			faltam.erase(morador.dados.get("servico", ""))
	await _fechar(regiao)
	return faltam.is_empty()


## Aceita com a Ulla, faz na mata como no jogo e recebe da Ulla, uma missão depois da outra.
func test_missoes_da_regiao_do_pedido_ao_pagamento() -> bool:
	var regiao := await _abrir()
	var p := Jogo.partida
	var jogador: Jogador = regiao.get_node("%Jogador")
	jogador.invulneravel = true
	QuadroMissoes.combinar("falou", "guilda")
	p.missoes.indice = 3
	var ulla: Morador = regiao.get_node("Moradores/ulla")
	var tudo := true
	for id: String in MISSOES:
		var passos := [p.missoes.atual().get("id"), p.etapa_da_missao()]
		ulla.interagir(jogador)
		await _arvore().process_frame
		var tela := _arvore().root.get_child(-1) as Conversa
		await _botao(tela)
		await _botao(tela)
		if is_instance_valid(tela):
			tela.fechar()
		passos.append(p.etapa_da_missao())
		await _fazer(regiao, jogador, id)
		passos.append(p.etapa_da_missao())
		var ouro := p.inventario.ouro
		var premio: Dictionary = p.missoes.atual().duplicate()
		ulla.interagir(jogador)
		await _arvore().process_frame
		tela = _arvore().root.get_child(-1) as Conversa
		await _botao(tela)
		await _botao(tela)
		if is_instance_valid(tela):
			tela.fechar()
		var pagou := p.inventario.ouro - ouro
		if passos != [id, "aceitar", "andamento", "pronta"] or pagou != int(premio.ouro):
			print("  %s: %s, pagou %d de %s" % [id, passos, pagou, premio.get("ouro")])
			tudo = false
			break
	tudo = tudo and p.missoes.atual().is_empty()
	await _fechar(regiao)
	return tudo


func _fazer(regiao: Regiao, jogador: Jogador, id: String) -> void:
	var floresta := regiao.get_node("Floresta")
	match id:
		"javalis":
			for nome: String in ["GrupoJavalisDoBosque", "GrupoJavalisDaTrilha"]:
				_derrubar(jogador, floresta.get_node(nome))
		"barretes":
			_derrubar(jogador, floresta.get_node("GrupoBarretes"))
		"tigre":
			_derrubar(jogador, floresta.get_node("GrupoTigreDaToca"))
		"batedor":
			var bjarn: Node3D = regiao.get_node("Moradores/bjarn")
			jogador.teletransportar(bjarn.global_position - bjarn.global_basis.z * 2.0 + Vector3.UP * 0.3)
	for i in 30:
		await _arvore().physics_frame


func _derrubar(jogador: Jogador, grupo: Grupo) -> void:
	for monstro: Monstro in grupo._vivos.duplicate():
		jogador.ferir(monstro, 100000, true)


func test_cada_missao_aponta_para_onde_ela_acontece() -> bool:
	var regiao := await _abrir()
	var mapa: Dictionary = TelaMapa.DADOS.mapas.alvorada
	var ok := true
	var onde := {"barretes": "Floresta/GrupoBarretes", "tigre": "Floresta/GrupoTigreDaToca", "batedor": "Floresta/Batedor", "javalis": "Floresta/GrupoJavalisDoBosque"}
	for id: String in MISSOES:
		var alvo: Vector3 = (regiao.get_node(onde[id]) as Node3D).global_position
		var marca: Array = mapa.missoes[id]
		if Vector2(alvo.x, alvo.z).distance_to(Vector2(marca[0], marca[1])) > float(marca[2]):
			print("  ", id, " acontece em ", alvo, ", fora do círculo ", marca)
			ok = false
	await _fechar(regiao)
	return ok
