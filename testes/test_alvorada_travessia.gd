extends RefCounted
## De Firstia à Floresta da Alvorada pelo túnel, de volta por ele, e a pousada de Secondil para quem dormiu lá.
## As ferramentas são as de test_regioes.gd.

func test_tunel_leva_a_alvorada_e_traz_de_volta() -> bool:
	var t: RefCounted = load("res://testes/test_regioes.gd").new()
	var jogador: Jogador = await t._abrir()
	jogador.invulneravel = true
	var ida: Passagem = t._cena().get_node("Floresta/PassagemAlvorada")
	var foi: bool = await t._atravessar(jogador, ida.global_position, Vector3(-6, 0, 0))
	var alvorada: Regiao = t._cena()
	await t._avancar(0.3)
	var provas := {"foi": foi, "é a Alvorada": alvorada.id == "alvorada",
		"de pé na saída do túnel": jogador.is_on_floor() and Vector2(jogador.global_position.x, jogador.global_position.z).distance_to(Vector2(0, -108)) < 1.0,
		"de frente para a mata": jogador.direcao_frente().dot(Vector3.BACK) > 0.99,
		"descobriu a campina": "campina_alvorada" in Jogo.partida.descobertos}
	print("  troca: ", Travessia.ultima)
	if alvorada.id == "alvorada":
		var volta: Passagem = alvorada.get_node("VoltaParaFirstia")
		provas["voltou"] = await t._atravessar(jogador, volta.global_position, Vector3(0, 0, 8))
		await t._avancar(0.3)
		provas["é Firstia"] = t._cena().id == "firstia" and jogador.is_on_floor() and jogador.global_position.distance_to(Vector3(76, 1.05, 356)) < 1.0
	await t._fechar()
	return t._confere(provas)


func test_quem_dormiu_em_secondil_acorda_em_secondil() -> bool:
	var t: RefCounted = load("res://testes/test_regioes.gd").new()
	var jogador: Jogador = await t._abrir()
	Travessia.ir(t._cena(), "alvorada", "pousada_secondil")
	await t._ate(func() -> bool: return not Travessia.em_curso)
	# Aluga o quarto com o Torvald, como quem joga, e cai na outra ponta da mata.
	var p := Jogo.partida
	p.inventario.ouro = 500
	var torvald: Morador = t._cena().get_node("Moradores/torvald")
	torvald.interagir(jogador)
	await t._arvore().process_frame
	var tela := t._arvore().root.find_children("*", "Conversa", true, false)[0] as Conversa
	for i in 2:
		for botao: Button in tela.find_children("*", "Button", true, false):
			if not botao.is_queued_for_deletion() and not botao.disabled:
				botao.pressed.emit()
				break
		await t._avancar(0.2)
	await t._avancar(3.0)
	if is_instance_valid(tela):
		tela.fechar()
	var dormiu: Dictionary = p.dormiu.duplicate()
	jogador.teletransportar(Vector3(0, Mundo.altura_em(0, -100) + 0.2, -100))
	await t._avancar(0.2)
	t._cena().levar_para_pousada()
	await t._ate(func() -> bool: return not Travessia.em_curso)
	await t._avancar(0.5)
	var cama: Vector3 = t._cena().chegada("pousada_secondil").global_position
	var provas := {"dormiu em Secondil (%s)" % dormiu: dormiu == {"regiao": "alvorada", "cidade": "secondil"},
		"acordou na pousada (%s)" % jogador.global_position: t._cena().id == "alvorada" and jogador.global_position.distance_to(cama) < 1.5}
	await t._fechar()
	return t._confere(provas)
