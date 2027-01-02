extends RefCounted

const CAVALEIRO := {"nome": "Ana", "raca": "humano", "classe": "cavaleiro", "subclasse": "guardiao", "origem": "gente_comum"}


func _partida(personagem: Dictionary = CAVALEIRO, nivel: int = 1) -> Partida:
	Jogo.nova(0)
	Jogo.partida.personagem = personagem
	Jogo.partida.progressao.nivel = nivel
	return Jogo.partida


func _distribuidor(partida: Partida, refaz: bool = false) -> Distribuidor:
	var arvore: SceneTree = Engine.get_main_loop()
	await arvore.process_frame
	var d := Distribuidor.new()
	arvore.root.add_child(d)
	d.montar(partida, refaz)
	return d


func test_nada_se_gasta_sem_confirmar() -> bool:
	var p := _partida()
	var d := await _distribuidor(p)
	var avisos := []
	d.mudou.connect(func(pontos: Dictionary) -> void: avisos.append(pontos.duplicate()))
	d.definir("forca", 4)
	var intacto: bool = p.pontos.is_empty() and p.pontos_atributo_livres() == 15 and d.livres() == 11 and avisos == [{"forca": 4}]
	d.desfazer()
	intacto = intacto and d.livres() == 15 and not d.confirmar()
	d.definir("forca", 4)
	var ok: bool = intacto and d.confirmar() and p.pontos == {"forca": 4} and p.pontos_atributo_livres() == 11 and not d.tem_mudanca()
	d.free()
	return ok


func test_para_no_maximo_e_nos_pontos_que_tem() -> bool:
	var d := await _distribuidor(_partida())
	d.definir("sorte", 99)
	var acabou: bool = d._gastos("sorte") == 15 and d.livres() == 0 and not d.definir("forca", 1)
	d.montar(_partida(CAVALEIRO, 10))
	d.definir("sorte", 99)
	var ok: bool = acabou and d._gastos("sorte") == 30 and d.livres() == 30
	d.free()
	return ok


func test_so_a_criacao_tira_o_que_ja_foi_confirmado() -> bool:
	var p := _partida()
	p.gastar_ponto("vida", 5)
	var d := await _distribuidor(p)
	var preso := not d.definir("vida", 2)
	d.montar(p, true)
	var ok: bool = preso and d.definir("vida", 2) and d.livres() == 13 and d.confirmar() and p.pontos == {"vida": 2}
	d.free()
	return ok


func test_previa_mostra_agora_novo_e_diferenca() -> bool:
	var p := _partida({}, 3)
	var d := await _distribuidor(p)
	var linha: Array = d._valores["vida"]
	var parado: bool = linha[1].text == "130" and linha[2].text == "" and linha[3].text == ""
	d.definir("vida", 10)
	var ok: bool = parado and linha[1].text == "130" and linha[2].text == "140" and linha[3].text == "+10"
	d.confirmar()
	ok = ok and linha[1].text == "140" and linha[3].text == ""
	d.free()
	return ok


func test_teclado_e_mouse_mudam_a_linha() -> bool:
	var d := await _distribuidor(_partida())
	await (Engine.get_main_loop() as SceneTree).process_frame
	var linha: Distribuidor.Linha = d._linhas["agilidade"]
	var tecla := InputEventAction.new()
	tecla.pressed = true
	for acao: String in ["ui_right", "ui_right", "ui_left"]:
		tecla.action = acao
		linha._gui_input(tecla)
	var ok: bool = d._gastos("agilidade") == 1
	var clique := InputEventMouseButton.new()
	clique.button_index = MOUSE_BUTTON_LEFT
	clique.pressed = true
	clique.position = linha._caixa(1).get_center()
	linha._gui_input(clique)
	ok = ok and d._gastos("agilidade") == 2 and linha.has_focus()
	clique.position = Vector2(lerpf(linha.INICIO_BARRA, linha.size.x - linha.FIM_BARRA, 0.25), 20.0)
	linha._gui_input(clique)
	ok = ok and d._gastos("agilidade") == 8
	d.free()
	return ok


func test_todo_valor_tem_nome() -> bool:
	return Conversa.TEXTOS.ficha.valores.has_all(Personagem.DADOS.atributos) and Distribuidor.valores(_partida(), {}).has_all(Personagem.DADOS.atributos)


func _ficha() -> TelaFicha:
	await (Engine.get_main_loop() as SceneTree).process_frame
	return Tela.abrir_cena("res://interface/ficha.tscn")


func _textos_de(no: Node) -> String:
	return "\n".join(no.find_children("*", "Label", true, false).map(func(r: Label) -> String: return r.text))


func test_ficha_da_partida_antiga_abre_e_gasta_os_pontos_dos_niveis() -> bool:
	var p := _partida({}, 4)
	var tela := await _ficha()
	var ok: bool = Conversa.TEXTOS.ficha.sem_classe in _textos_de(tela) and tela._distribuidor.livres() == 15 and tela._confirmar.disabled
	tela._distribuidor.definir("vida", 15)
	ok = ok and not tela._confirmar.disabled and p.pontos.is_empty()
	tela._confirmar.pressed.emit()
	ok = ok and p.pontos == {"vida": 15} and tela._confirmar.disabled
	tela.fechar()
	return ok


func test_ficha_diz_quem_e_o_heroi() -> bool:
	_partida()
	var tela := await _ficha()
	var tudo := _textos_de(tela)
	tela.fechar()
	return ["Ana", "Cavaleiro", "Guardião", "Humano", "Gente Comum"].all(func(t: String) -> bool: return t in tudo)


func test_ficha_mostra_o_heroi_que_foi_criado() -> bool:
	_partida(CAVALEIRO.merged({"aparencia": {"altura": 1.06}}))
	var f := await _ficha()
	var ok: bool = is_equal_approx((f._heroi.find_child("Skeleton3D", true, false) as Node3D).scale.y, 1.06)
	f.fechar()
	return ok


func test_sair_com_pontos_por_confirmar_avisa_uma_vez() -> bool:
	var p := _partida()
	var tela := await _ficha()
	tela._distribuidor.definir("sorte", 3)
	var ok: bool = not tela._pode_sair() and tela._aviso.visible and tela._pode_sair()
	tela._distribuidor.definir("sorte", 4) # mexeu de novo: o aviso volta a valer
	ok = ok and not tela._pode_sair() and p.pontos.is_empty()
	tela.fechar()
	return ok


func test_hud_lembra_dos_pontos_livres() -> bool:
	var p := _partida({}, 1)
	var arvore: SceneTree = Engine.get_main_loop()
	await arvore.process_frame
	var jogador: Jogador = load("res://atores/jogador.tscn").instantiate()
	arvore.root.add_child(jogador)
	var hud: HUD = load("res://interface/hud.tscn").instantiate()
	arvore.root.add_child(hud)
	hud.vincular(jogador)
	hud._process(0.0)
	var ok: bool = not hud._pontos_livres.visible
	p.progressao.nivel = 2
	hud._process(0.0)
	ok = ok and hud._pontos_livres.visible and "5" in _textos_de(hud._pontos_livres) and "5" in hud._aviso_texto.text
	p.gastar_ponto("vida", 5)
	hud._process(0.0)
	ok = ok and not hud._pontos_livres.visible
	hud.free()
	jogador.free()
	return ok


func test_pousada_devolve_so_os_de_atributo() -> bool:
	var p := _partida({}, 2)
	p.inventario.ouro = 100
	var nada := Pousada.devolver_pontos() == "sem_pontos"
	p.gastar_ponto("vida", 5)
	return nada and Pousada.devolver_pontos() == "" and p.pontos.is_empty() and p.pontos_atributo_livres() == 5 and p.inventario.ouro == 0
